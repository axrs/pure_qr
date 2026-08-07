import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/src/decoder.dart';

/// A worker that handles QR decoding in a background isolate.
///
/// Use [spawn] to create a new worker.
class QrWorker {
  QrWorker._({
    required SendPort sendPort,
    required Stream<Object?> responses,
  }) : _sendPort = sendPort,
       _responses = responses {
    _subscription = _responses.listen(_handleResponse);
  }

  final SendPort _sendPort;
  final Stream<Object?> _responses;
  late final StreamSubscription<Object?> _subscription;

  int _nextId = 0;
  final Map<int, Completer<Object?>> _pending = {};

  // For backpressure "latest wins"
  _DecodeRequest? _nextRequest;
  bool _isProcessing = false;

  /// Spawns a new [QrWorker] and waits for it to be ready.
  static Future<QrWorker> spawn() async {
    final receivePort = ReceivePort();
    await Isolate.spawn(_workerEntry, receivePort.sendPort);

    final responses = receivePort.asBroadcastStream();
    final sendPort = await responses.first as SendPort;

    return QrWorker._(
      sendPort: sendPort,
      responses: responses,
    );
  }

  /// Decodes a single QR code from [image].
  ///
  /// If another decode request is already in progress, this request will be
  /// queued as the "next" request. If another request is already queued, it
  /// will be replaced by this one (latest wins).
  Future<QrDecodeResult> decode(QrImage image) {
    return _enqueue(image, multi: false).then((value) => value as QrDecodeResult);
  }

  /// Decodes all QR codes from [image].
  ///
  /// Supports "latest wins" backpressure like [decode].
  Future<List<QrDecodeResult>> decodeMulti(QrImage image) {
    return _enqueue(image, multi: true).then((value) => (value as List).cast<QrDecodeResult>());
  }

  Future<Object?> _enqueue(QrImage image, {required bool multi}) {
    final completer = Completer<Object?>();
    final id = _nextId++;
    _pending[id] = completer;

    final request = _DecodeRequest(
      id: id,
      image: image,
      multi: multi,
    );

    if (!_isProcessing) {
      _sendRequest(request);
    } else {
      // Latest wins: replace the next request if one exists.
      if (_nextRequest != null) {
        final oldCompleter = _pending.remove(_nextRequest!.id);
        oldCompleter?.completeError(Exception('Superseded by a newer frame'));
      }
      _nextRequest = request;
    }

    return completer.future;
  }

  void _sendRequest(_DecodeRequest request) {
    _isProcessing = true;

    // Convert to transferable if data is large enough?
    // QrImage.data is a Uint8List.
    // We'll wrap it in TransferableTypedData for zero-copy.
    final transferable = TransferableTypedData.fromList([request.image.data]);

    _sendPort.send(<String, Object?>{
      'id': request.id,
      'multi': request.multi,
      'width': request.image.width,
      'height': request.image.height,
      'data': transferable,
      'format': request.image.format.index,
      'bytesPerRow': request.image.bytesPerRow,
      'pixelStride': request.image.pixelStride,
    });
  }

  void _handleResponse(Object? message) {
    if (message is! Map<String, Object?>) return;

    final id = message['id'] as int;
    final error = message['error'] as String?;
    final completer = _pending.remove(id);

    if (completer != null) {
      if (error != null) {
        completer.completeError(Exception(error));
      } else {
        completer.complete(message['result']);
      }
    }

    _isProcessing = false;
    if (_nextRequest != null) {
      final request = _nextRequest!;
      _nextRequest = null;
      _sendRequest(request);
    }
  }

  /// Shuts down the worker isolate.
  Future<void> dispose() async {
    _sendPort.send('shutdown');
    await _subscription.cancel();
    for (final completer in _pending.values) {
      completer.completeError(Exception('Worker disposed'));
    }
    _pending.clear();
  }

  static void _workerEntry(SendPort mainSendPort) {
    final receivePort = ReceivePort();
    mainSendPort.send(receivePort.sendPort);

    final state = QrDecoderState();

    late final StreamSubscription<Object?> subscription;
    subscription = receivePort.listen((message) {
      if (message == 'shutdown') {
        subscription.cancel();
        receivePort.close();
        return;
      }

      if (message is Map<String, Object?>) {
        final id = message['id'] as int;
        final multi = message['multi'] as bool;
        final width = message['width'] as int;
        final height = message['height'] as int;
        final transferable = message['data'] as TransferableTypedData;
        final formatIndex = message['format'] as int;
        final bytesPerRow = message['bytesPerRow'] as int;
        final pixelStride = message['pixelStride'] as int;

        final data = transferable.materialize().asUint8List();
        final format = ImageFormat.values[formatIndex];

        final image = QrImage(
          width: width,
          height: height,
          data: data,
          format: format,
          bytesPerRow: bytesPerRow,
          pixelStride: pixelStride,
        );

        try {
          final Object result;
          if (multi) {
            result = QrDecoder.decodeMulti(image, state: state);
          } else {
            result = QrDecoder.decode(image, state: state);
          }
          mainSendPort.send(<String, Object?>{
            'id': id,
            'result': result,
          });
        } catch (e) {
          mainSendPort.send(<String, Object?>{
            'id': id,
            'error': e.toString(),
          });
        }
      }
    });
  }
}

class _DecodeRequest {
  _DecodeRequest({
    required this.id,
    required this.image,
    required this.multi,
  });

  final int id;
  final QrImage image;
  final bool multi;
}
