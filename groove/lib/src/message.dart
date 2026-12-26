import 'dart:convert';
import 'dart:typed_data';

import 'groove_size.dart';
import 'xor_shift.dart';

/// What a disc holds.
sealed class GrooveMessage {
  const GrooveMessage();

  /// The number that tells the reader the type of the message.
  int get type;

  /// The content as bytes.
  Uint8List toBytes();

  /// Reads the message from the bytes of a disc. Returns `null` if the type is not known.
  static GrooveMessage? fromBytes(int type, Uint8List bytes) => switch (type) {
    0 => TextMessage._fromBytes(bytes),
    1 => VoiceMessage._fromBytes(bytes),
    _ => null,
  };

  /// The size with the widest line that can hold the message. Returns `null` if it is too long for each size.
  GrooveSize? get bestSize {
    final length = toBytes().length;
    for (final size in GrooveSize.values) {
      if (length <= size.capacity) return size;
    }
    return null;
  }
}

/// A text, with the language in which a device can read it out loud.
final class TextMessage extends GrooveMessage {
  /// Creates a message with [text].
  const TextMessage(this.text, {this.language = ''});

  /// The text.
  final String text;

  /// The tag of the language, for example `en` or `pt-BR`. It is empty if it is not known.
  final String language;

  @override
  int get type => 0;

  @override
  Uint8List toBytes() {
    final tag = utf8.encode(language);
    return Uint8List.fromList([tag.length, ...tag, ...utf8.encode(text)]);
  }

  static TextMessage? _fromBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes[0] >= bytes.length) return null;
    final start = bytes[0] + 1;
    String read(int from, int to) => utf8.decode(Uint8List.sublistView(bytes, from, to), allowMalformed: true);
    return TextMessage(read(start, bytes.length), language: read(1, start));
  }
}

/// A recorded voice: packets of the audio format Opus, of 60 ms each.
final class VoiceMessage extends GrooveMessage {
  /// Creates a message with the [packets].
  const VoiceMessage(this.packets);

  /// The Opus packets, in the order of the time.
  final List<Uint8List> packets;

  /// The length of one packet.
  static const packetTime = Duration(milliseconds: 60);

  /// The length of the recording.
  Duration get duration => packetTime * packets.length;

  @override
  int get type => 1;

  @override
  Uint8List toBytes() => Uint8List.fromList([
    for (final packet in packets) ...[packet.length, ...packet],
  ]);

  static VoiceMessage _fromBytes(Uint8List bytes) {
    final packets = <Uint8List>[];
    for (var i = 0; i < bytes.length && i + 1 + bytes[i] <= bytes.length; i += bytes[i] + 1) {
      packets.add(Uint8List.sublistView(bytes, i + 1, i + 1 + bytes[i]));
    }
    return VoiceMessage(packets);
  }
}

/// Puts a [message] in the data bits of a [layout]. Returns `null` if it is too long.
Uint8List? packMessage(GrooveMessage message, GrooveLayout layout) {
  final content = message.toBytes();
  if (content.length > layout.size.capacity) return null;
  final bytes = Uint8List(layout.infoBits ~/ 8);
  bytes[0] = message.type;
  bytes[1] = content.length & 255;
  bytes[2] = content.length >> 8;
  bytes.setAll(3, content);
  final sum = checkSum(bytes, bytes.length - 4);
  for (var i = 0; i < 4; i++) {
    bytes[bytes.length - 4 + i] = (sum >> (8 * i)) & 255;
  }
  _scramble(bytes);
  return Uint8List.fromList([for (var i = 0; i < layout.infoBits; i++) (bytes[i >> 3] >> (i & 7)) & 1]);
}

/// Reads a message from the data [bits]. Returns `null` if the check sum is not correct.
GrooveMessage? unpackMessage(Uint8List bits, int infoBits) {
  final bytes = Uint8List(infoBits ~/ 8);
  for (var i = 0; i < infoBits; i++) {
    bytes[i >> 3] |= bits[i] << (i & 7);
  }
  _scramble(bytes);
  final sum = checkSum(bytes, bytes.length - 4);
  for (var i = 0; i < 4; i++) {
    if (bytes[bytes.length - 4 + i] != (sum >> (8 * i)) & 255) return null;
  }
  final length = bytes[1] | bytes[2] << 8;
  if (length > bytes.length - 7) return null;
  return GrooveMessage.fromBytes(bytes[0], Uint8List.sublistView(bytes, 3, 3 + length));
}

/// Gives the CRC-32 of the first [length] bytes.
int checkSum(Uint8List bytes, int length) {
  var sum = 0xFFFFFFFF;
  for (var i = 0; i < length; i++) {
    sum ^= bytes[i];
    for (var bit = 0; bit < 8; bit++) {
      sum = sum & 1 == 1 ? (sum >> 1) ^ 0xEDB88320 : sum >> 1;
    }
  }
  return sum ^ 0xFFFFFFFF;
}

/// Mixes the bytes with random bytes, so that a short message also fills the disc. The second call undoes the first.
void _scramble(Uint8List bytes) {
  final random = XorShift(0x2545f491);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] ^= random.next(256);
  }
}
