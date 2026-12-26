import 'dart:async';
import 'dart:isolate';

import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/worker_isolate.dart';
import 'package:pure_qr/src/worker_messages.dart';

/// Decodes QR codes in a background isolate.
///
/// Use [spawn] to create a worker, and [dispose] to stop it.
///
/// The worker decodes one image at a time. If it is busy, the next image waits. A newer image then replaces the image
/// that waits, and the request for the older image completes with a [QrFailure] with [QrFailureReason.superseded].
///
/// A request never completes with an error.
class QrWorker {
  QrWorker._({required this._receivePort, required this._sendPort, required Stream<Object?> responses}) {
    _subscription = responses.listen(_handleResponse);
  }

  final ReceivePort _receivePort;
  final SendPort _sendPort;
  late final StreamSubscription<Object?> _subscription;

  /// The request that the isolate decodes now, and then the request that waits.
  final List<_Request> _requests = [];

  /// Completes when [dispose] starts.
  final Completer<void> _disposed = Completer<void>();

  /// Starts the isolate of a new worker and waits until it is ready.
  static Future<QrWorker> spawn() async {
    final receivePort = ReceivePort();
    await Isolate.spawn(runWorker, receivePort.sendPort);
    final responses = receivePort.asBroadcastStream();
    final sendPort = await responses.first as SendPort;
    return ._(receivePort: receivePort, sendPort: sendPort, responses: responses);
  }

  /// Decodes the QR codes in [image] in the isolate. The result is the result of `QrDecoder.decode`.
  ///
  /// The result is also a [QrFailure] if a newer request replaces this request, if the worker stops, or if the isolate
  /// has an unexpected problem.
  Future<QrResult<List<QrDecodeResult>>> decode(QrImage image, {QrDecodeOptions options = const QrDecodeOptions()}) =>
      _add(_Request(image: image, options: options, isFrame: false));

  /// Decodes the QR codes in the next [frame] of a video in the isolate. The result is the result of
  /// `QrVideoDecoder.decode`. Use one worker for one video.
  ///
  /// The result can also be one of the failures of [decode].
  Future<QrResult<List<QrDecodeResult>>> decodeFrame(
    QrImage frame, {
    QrDecodeOptions options = const QrDecodeOptions(),
  }) => _add(_Request(image: frame, options: options, isFrame: true));

  Future<QrResult<List<QrDecodeResult>>> _add(_Request request) {
    if (_disposed.isCompleted) return Future.value(_disposedFailure);
    if (_requests.length > 1) {
      _requests.removeLast().result.complete(const QrFailure(.superseded, 'a newer image replaced this image'));
    }
    _requests.add(request);
    if (_requests.length == 1) _send(request);
    return request.result.future;
  }

  void _send(_Request request) {
    _sendPort.send(<String, Object?>{
      'image': writeImage(request.image),
      'options': writeOptions(request.options),
      'isFrame': request.isFrame,
    });
  }

  void _handleResponse(Object? message) {
    if (message is! Message) return;
    final request = _requests.removeAt(0);
    if (_requests.firstOrNull case final next?) _send(next);
    _complete(request, message);
  }

  static void _complete(_Request request, Message response) => request.result.complete(readResponse(response));

  /// Stops the isolate.
  ///
  /// The requests that are not complete, and each later request, complete with a [QrFailure] with
  /// [QrFailureReason.workerDisposed].
  Future<void> dispose() async {
    if (_disposed.isCompleted) return;
    _disposed.complete();
    _sendPort.send(kShutdown);
    await _subscription.cancel();
    // An open port keeps the isolate of the caller alive.
    _receivePort.close();
    for (final request in _requests) {
      request.result.complete(_disposedFailure);
    }
  }
}

const _disposedFailure = QrFailure<List<QrDecodeResult>>(.workerDisposed, 'the worker is disposed');

/// A decode that an app asked for.
final class _Request {
  _Request({required this.image, required this.options, required this.isFrame});

  final QrImage image;
  final QrDecodeOptions options;

  /// `true` if the image is the next frame of a video.
  final bool isFrame;

  final Completer<QrResult<List<QrDecodeResult>>> result = Completer();
}
