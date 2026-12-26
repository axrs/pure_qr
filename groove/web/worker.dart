import 'dart:js_interop';
import 'dart:typed_data';

import 'package:groove/groove.dart';
import 'package:web/web.dart' as web;

import 'scan_message.dart';

@JS('self')
external web.DedicatedWorkerGlobalScope get _self;

/// Reads the pictures of the page, so that the page itself does not stop.
void main() => _self.addEventListener(
  'message',
  (web.MessageEvent event) {
    final picture = event.data as PictureMessage;
    final pixels = Uint8List.view(picture.pixels.toDart);
    final reading = readGroove(GrayImage.fromRgba(picture.width, picture.height, pixels));
    _self.postMessage(ReadingMessage.of(reading));
  }.toJS,
);
