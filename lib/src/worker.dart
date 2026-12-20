import 'dart:async';
import 'dart:isolate';

import 'package:pure_qr/src/bounds.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/info.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/result_image.dart';

/// A worker that handles QR decoding in a background isolate.
///
/// Use [spawn] to create a new worker.
class QrWorker {
  QrWorker._({
    required this._receivePort,
    required this._sendPort,
    required this._responses,
  }) {
    _subscription = _responses.listen(_handleResponse);
  }

  final ReceivePort _receivePort;
  final SendPort _sendPort;
  final Stream<Object?> _responses;
  late final StreamSubscription<Object?> _subscription;

  int _nextId = 0;
  final Map<int, Completer<Object?>> _pending = {};

  // For backpressure "latest wins"
  _DecodeRequest? _nextRequest;
  bool _isProcessing = false;

  /// Completes when [dispose] starts.
  final Completer<void> _disposed = Completer<void>();

  /// Spawns a new [QrWorker] and waits for it to be ready.
  static Future<QrWorker> spawn() async {
    final receivePort = ReceivePort();
    await Isolate.spawn(_workerEntry, receivePort.sendPort);

    final responses = receivePort.asBroadcastStream();
    final sendPort = await responses.first as SendPort;

    return QrWorker._(
      receivePort: receivePort,
      sendPort: sendPort,
      responses: responses,
    );
  }

  /// Decodes a single QR code from [image].
  ///
  /// If another decode request is already in progress, this request will be
  /// queued as the "next" request. If another request is already queued, it
  /// will be replaced by this one (latest wins).
  ///
  /// Extraction of result image data can be configured via [options].
  Future<QrDecodeResult> decode(
    QrImage image, {
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    return _enqueue(image, multi: false, options: options).then((value) => value as QrDecodeResult);
  }

  /// Decodes all QR codes from [image].
  ///
  /// Supports "latest wins" backpressure like [decode].
  ///
  /// Extraction of result image data can be configured via [options].
  Future<List<QrDecodeResult>> decodeMulti(
    QrImage image, {
    QrDecodeOptions options = const QrDecodeOptions(),
  }) {
    return _enqueue(image, multi: true, options: options).then((value) => (value as List).cast<QrDecodeResult>());
  }

  Future<Object?> _enqueue(QrImage image, {required bool multi, required QrDecodeOptions options}) {
    if (_disposed.isCompleted) return Future.error(Exception('Worker disposed'));

    final completer = Completer<Object?>();
    final id = _nextId++;
    _pending[id] = completer;

    final request = _DecodeRequest(
      id: id,
      image: image,
      multi: multi,
      options: options,
    );

    if (!_isProcessing) {
      _sendRequest(request);
    } else {
      _replaceNextRequest(request);
    }

    return completer.future;
  }

  /// Makes [request] the next request. The request that it replaces completes with an [Exception].
  void _replaceNextRequest(_DecodeRequest request) {
    final oldCompleter = _pending.remove(_nextRequest?.id);
    oldCompleter?.completeError(Exception('Superseded by a newer frame'));
    _nextRequest = request;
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
      'options': {
        'mode': request.options.resultImage.mode.index,
        'format': request.options.resultImage.format.index,
        'padding': request.options.resultImage.padding,
        'maxDimension': request.options.resultImage.maxDimension,
      },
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
        final resultData = message['result'];
        if (resultData is List) {
          completer.complete(resultData.map((r) => _deserializeResult(r as Map<String, Object?>)).toList());
        } else {
          completer.complete(_deserializeResult(resultData as Map<String, Object?>));
        }
      }
    }

    _isProcessing = false;
    if (_nextRequest != null) {
      final request = _nextRequest!;
      _nextRequest = null;
      _sendRequest(request);
    }
  }

  static QrDecodeResult _deserializeResult(Map<String, Object?> data) {
    final riData = data['resultImage'] as Map<String, Object?>?;
    QrResultImage? resultImage;
    if (riData != null) {
      final transferable = riData['data'] as TransferableTypedData;
      final sourceRectData = riData['sourceRect'] as Map<String, Object?>;
      resultImage = QrResultImage(
        width: riData['width'] as int,
        height: riData['height'] as int,
        data: transferable.materialize().asUint8List(),
        format: QrResultImageFormat.values[riData['format'] as int],
        mode: QrResultImageMode.values[riData['mode'] as int],
        sourceRect: QrRect(
          left: sourceRectData['left'] as int,
          top: sourceRectData['top'] as int,
          width: sourceRectData['width'] as int,
          height: sourceRectData['height'] as int,
        ),
        bytesPerRow: riData['bytesPerRow'] as int,
        pixelStride: riData['pixelStride'] as int,
      );
    }

    final boundsData = data['bounds'] as Map<String, Object?>;
    final pointsData = data['points'] as List;

    return QrDecodeResult(
      text: data['text'] as String,
      bounds: QrBounds(
        minX: boundsData['minX'] as double,
        minY: boundsData['minY'] as double,
        maxX: boundsData['maxX'] as double,
        maxY: boundsData['maxY'] as double,
      ),
      points: pointsData
          .map(
            (p) => Pattern(
              x: (p as Map)['x'] as double,
              y: p['y'] as double,
              moduleSize: p['moduleSize'] as double,
              count: p['count'] as int,
            ),
          )
          .toList(),
      version: data['version'] as int,
      size: data['size'] as int,
      ecc: ErrorCorrection.values[data['ecc'] as int],
      mask: data['mask'] as int,
      moduleSize: data['moduleSize'] as double,
      resultImage: resultImage,
    );
  }

  /// Shuts down the worker isolate.
  ///
  /// The requests that are not complete, and each later request, complete with an [Exception].
  Future<void> dispose() async {
    if (_disposed.isCompleted) return;
    _disposed.complete();
    _sendPort.send('shutdown');
    await _subscription.cancel();
    // An open port keeps the isolate of the caller alive.
    _receivePort.close();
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
        final optionsMap = message['options'] as Map<String, Object?>;

        final data = transferable.materialize().asUint8List();
        final format = ImageFormat.values[formatIndex];

        final options = QrDecodeOptions(
          resultImage: QrResultImageOptions(
            mode: QrResultImageMode.values[optionsMap['mode'] as int],
            format: QrResultImageFormat.values[optionsMap['format'] as int],
            padding: optionsMap['padding'] as int,
            maxDimension: optionsMap['maxDimension'] as int?,
          ),
        );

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
            result = QrDecoder.decodeMulti(image, state: state, options: options);
          } else {
            result = QrDecoder.decode(image, state: state, options: options);
          }

          // Serialize result to handle zero-copy for resultImage data
          Object serializedResult;
          if (multi) {
            serializedResult = (result as List<QrDecodeResult>).map(_serializeResult).toList();
          } else {
            serializedResult = _serializeResult(result as QrDecodeResult);
          }

          mainSendPort.send(<String, Object?>{
            'id': id,
            'result': serializedResult,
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

  static Map<String, Object?> _serializeResult(QrDecodeResult result) {
    Map<String, Object?>? serializedImage;
    final ri = result.resultImage;
    if (ri != null) {
      serializedImage = {
        'width': ri.width,
        'height': ri.height,
        'format': ri.format.index,
        'mode': ri.mode.index,
        'bytesPerRow': ri.bytesPerRow,
        'pixelStride': ri.pixelStride,
        'sourceRect': {
          'left': ri.sourceRect.left,
          'top': ri.sourceRect.top,
          'width': ri.sourceRect.width,
          'height': ri.sourceRect.height,
        },
        'data': TransferableTypedData.fromList([ri.data]),
      };
    }

    return {
      'text': result.text,
      'bounds': {
        'minX': result.bounds.minX,
        'minY': result.bounds.minY,
        'maxX': result.bounds.maxX,
        'maxY': result.bounds.maxY,
      },
      'points': result.points
          .map(
            (p) => {
              'x': p.x,
              'y': p.y,
              'moduleSize': p.moduleSize,
              'count': p.count,
            },
          )
          .toList(),
      'version': result.version,
      'size': result.size,
      'ecc': result.ecc.index,
      'mask': result.mask,
      'moduleSize': result.moduleSize,
      'resultImage': serializedImage,
    };
  }
}

class _DecodeRequest {
  _DecodeRequest({
    required this.id,
    required this.image,
    required this.multi,
    required this.options,
  });

  final int id;
  final QrImage image;
  final bool multi;
  final QrDecodeOptions options;
}
