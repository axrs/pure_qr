import 'dart:js_interop';
import 'dart:typed_data';

import 'package:pure_qr_site/src/scan.dart';
import 'package:web/web.dart' as web;

import 'frame_message.dart';

@JS('self')
external web.DedicatedWorkerGlobalScope get _self;

/// Decodes the frames of the page, so that the page itself does not stop during a decode.
void main() {
  _self.addEventListener(
    'message',
    (web.MessageEvent event) {
      final frame = event.data as FrameMessage;
      final hits = scanFrame(
        Uint8List.view(frame.pixels.toDart),
        width: frame.width,
        height: frame.height,
        groups: {
          for (final name in frame.groups.split(','))
            if (name.isNotEmpty) ScanGroup.values.byName(name),
        },
      );
      _self.postMessage(encodeHits(hits).toJS);
    }.toJS,
  );
}
