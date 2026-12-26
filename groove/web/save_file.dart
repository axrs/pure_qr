import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

@JS('claude')
extension type _Host._(JSObject _) implements JSObject {
  external JSPromise<_Downloads?> use(String name);
}

extension type _Downloads._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> save(JSObject request);
}

/// Whether another page shows this page in a frame. Such a page cannot print.
bool get isInFrame => web.window.self != web.window.top;

/// Offers a file to the user. Returns `false` if the page cannot save files here.
Future<bool> saveFile(String name, Uint8List bytes) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf'));
  if (globalContext.has('claude')) {
    final downloads = await (globalContext['claude']! as _Host).use('downloads').toDart;
    if (downloads == null) return false;
    await downloads
        .save(
          JSObject()
            ..['filename'] = name.toJS
            ..['data'] = blob,
        )
        .toDart;
    return true;
  }
  final address = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = address
    ..download = name
    ..click();
  web.URL.revokeObjectURL(address);
  return true;
}
