import 'dart:async';
import 'dart:isolate';

import 'package:pure_qr/src/decoder.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/worker_messages.dart';

/// The message that stops the isolate.
const kShutdown = 'shutdown';

/// Runs in the isolate of a `QrWorker`.
///
/// First, it sends its own port to [replyTo]. Then it sends one response for each request.
void runWorker(SendPort replyTo) => unawaited(_serve(replyTo));

Future<void> _serve(SendPort replyTo) async {
  final requests = ReceivePort();
  final state = QrDecoderState();
  replyTo.send(requests.sendPort);
  // The end of the loop also closes the port.
  await for (final message in requests) {
    if (message == kShutdown) break;
    if (message is Message) replyTo.send(_respond(state, message));
  }
}

Message _respond(QrDecoderState state, Message request) {
  try {
    return {'results': _decode(state, request)};
    // The isolate must continue after an error, because the next request can be correct.
    // ignore: avoid_catches_without_on_clauses
  } catch (error) {
    return {'error': '$error'};
  }
}

List<Message> _decode(QrDecoderState state, Message request) {
  final image = readImage(request['image']! as Message);
  final options = readOptions(request['options']! as Message);
  final results = request['multi']! as bool
      ? QrDecoder.decodeMulti(image, state: state, options: options)
      : [QrDecoder.decode(image, state: state, options: options)];
  return [for (final result in results) writeResult(result)];
}
