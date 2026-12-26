import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Returns the element of the page with the name [id].
T byId<T extends JSObject>(String id) => web.document.getElementById(id)! as T;

/// Calls [handler] for each event of the [type].
void on(web.EventTarget target, String type, void Function(web.Event event) handler) =>
    target.addEventListener(type, handler.toJS);

/// Creates an element.
web.HTMLElement element(String tag, {String? className, String? text}) {
  final element = web.document.createElement(tag) as web.HTMLElement;
  if (className != null) element.className = className;
  if (text != null) element.textContent = text;
  return element;
}
