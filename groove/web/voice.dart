import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:groove/groove.dart';
import 'package:web/web.dart' as web;

@JS('AudioEncoder')
extension type _Encoder._(JSObject _) implements JSObject {
  external factory _Encoder(JSObject callbacks);
  external void configure(JSObject settings);
  external void encode(JSObject data);
  external JSPromise<JSAny?> flush();
  external void close();
}

@JS('AudioDecoder')
extension type _Decoder._(JSObject _) implements JSObject {
  external factory _Decoder(JSObject callbacks);
  external void configure(JSObject settings);
  external void decode(_Chunk chunk);
  external JSPromise<JSAny?> flush();
  external void close();
}

@JS('EncodedAudioChunk')
extension type _Chunk._(JSObject _) implements JSObject {
  external factory _Chunk(JSObject settings);
  external int get byteLength;
  external void copyTo(JSUint8Array target);
}

@JS('AudioData')
extension type _Sound._(JSObject _) implements JSObject {
  external factory _Sound(JSObject settings);
  external int get numberOfFrames;
  external double get sampleRate;
  external void copyTo(JSFloat32Array target, JSObject options);
  external void close();
}

const _rate = 48000;

JSObject _object(Map<String, Object> values) => values.jsify()! as JSObject;

/// Whether the browser can make and play the very small sound of a disc.
bool get canUseVoice => globalContext.has('AudioEncoder') && globalContext.has('AudioDecoder');

/// Records the microphone.
final class VoiceRecorder {
  web.MediaRecorder? _recorder;
  web.MediaStream? _stream;
  final _parts = <web.Blob>[];

  /// Whether the microphone is on.
  bool get isOn => _recorder != null;

  /// Starts the microphone. The browser asks the user for permission.
  Future<void> start() async {
    final stream = await web.window.navigator.mediaDevices
        .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
        .toDart;
    _stream = stream;
    _parts.clear();
    _recorder = web.MediaRecorder(stream)
      ..addEventListener('dataavailable', ((web.BlobEvent event) => _parts.add(event.data)).toJS)
      ..start();
  }

  /// Stops the microphone and gives the recording in the small format.
  Future<VoiceMessage> stop() async {
    final recorder = _recorder!;
    _recorder = null;
    final done = Completer<void>();
    recorder
      ..addEventListener('stop', ((web.Event _) => done.complete()).toJS)
      ..stop();
    await done.future;
    for (final track in _stream!.getTracks().toDart) {
      track.stop();
    }
    final file = await web.Blob([for (final part in _parts) part].toJS).arrayBuffer().toDart;
    final context = web.AudioContext(web.AudioContextOptions(sampleRate: _rate));
    final sound = await context.decodeAudioData(file).toDart;
    unawaited(context.close().toDart);
    return compressVoice(sound.getChannelData(0).toDart);
  }
}

/// Makes Opus packets from [samples] at 48 kHz, with the lowest quality that is still clear.
///
/// It keeps the packets that fit on a disc.
Future<VoiceMessage> compressVoice(Float32List samples) async {
  final packets = <Uint8List>[];
  Object? failure;
  final encoder = _Encoder(
    JSObject()
      ..['output'] = ((_Chunk chunk, JSAny? _) {
        final bytes = Uint8List(chunk.byteLength).toJS;
        chunk.copyTo(bytes);
        packets.add(bytes.toDart);
      }).toJS
      ..['error'] = ((JSObject error) => failure = error).toJS,
  )..configure(_encoderSettings);
  encoder.encode(
    _Sound(
      _object({
        'format': 'f32',
        'sampleRate': _rate,
        'numberOfFrames': samples.length,
        'numberOfChannels': 1,
        'timestamp': 0,
      })..['data'] = _loud(samples).toJS,
    ),
  );
  await encoder.flush().toDart;
  encoder.close();
  if (failure != null) throw StateError('$failure');
  var length = 0;
  final capacity = GrooveSize.extraFine.capacity;
  return VoiceMessage([
    for (final packet in packets)
      if (packet.length < 256 && (length += packet.length + 1) <= capacity) packet,
  ]);
}

JSObject get _encoderSettings => _object({
  'codec': 'opus',
  'sampleRate': _rate,
  'numberOfChannels': 1,
  'bitrate': 6000,
  'opus': {'application': 'voip', 'signal': 'voice', 'complexity': 10, 'frameDuration': 60000},
});

/// Makes a quiet recording loud.
Float32List _loud(Float32List samples) {
  final top = samples.fold(0.0, (top, sample) => sample.abs() > top ? sample.abs() : top);
  final factor = top < 0.01 ? 1.0 : 0.9 / top;
  return Float32List.fromList([for (final sample in samples) sample * factor]);
}

/// Gives the sound of a [voice] at 48 kHz.
Future<List<Float32List>> expandVoice(VoiceMessage voice) async {
  final parts = <Float32List>[];
  final decoder = _Decoder(
    JSObject()
      ..['output'] = ((_Sound sound) {
        final samples = Float32List(sound.numberOfFrames).toJS;
        sound
          ..copyTo(samples, _object({'planeIndex': 0, 'format': 'f32-planar'}))
          ..close();
        parts.add(samples.toDart);
      }).toJS
      ..['error'] = ((JSObject error) => web.console.error(error)).toJS,
  )..configure(_object({'codec': 'opus', 'sampleRate': _rate, 'numberOfChannels': 1}));
  for (var i = 0; i < voice.packets.length; i++) {
    final time = VoiceMessage.packetTime.inMicroseconds * i;
    decoder.decode(_Chunk(_object({'type': 'key', 'timestamp': time})..['data'] = voice.packets[i].toJS));
  }
  await decoder.flush().toDart;
  decoder.close();
  return parts;
}

/// Plays a [voice]. Call it only from a click.
Future<void> playVoice(VoiceMessage voice) async {
  final context = web.AudioContext();
  final parts = await expandVoice(voice);
  final length = parts.fold(0, (sum, part) => sum + part.length);
  if (length == 0) return;
  final buffer = context.createBuffer(1, length, _rate);
  var at = 0;
  for (final part in parts) {
    buffer.copyToChannel(part.toJS, 0, at);
    at += part.length;
  }
  context.createBufferSource()
    ..buffer = buffer
    ..connect(context.destination)
    ..addEventListener('ended', ((web.Event _) => context.close()).toJS)
    ..start();
}

/// Whether the browser can read a text out loud.
bool get canSpeak => globalContext.has('speechSynthesis');

/// Reads the text of [message] out loud, or stops if it already speaks.
void speak(TextMessage message) {
  final speech = web.window.speechSynthesis;
  final isBusy = speech.speaking;
  speech.cancel();
  if (isBusy) return;
  speech.speak(web.SpeechSynthesisUtterance(message.text)..lang = message.language);
}
