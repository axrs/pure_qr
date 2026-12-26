import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'create_page.dart';
import 'dom.dart';
import 'scan_page.dart';

/// Starts the two pages and shows the one that the address names.
void main() {
  CreatePage().init();
  final scan = ScanPage()..init();
  void show() {
    final isScan = web.window.location.hash == '#scan';
    for (final (name, isOn) in [('create', !isScan), ('scan', isScan)]) {
      byId<web.HTMLElement>(name).hidden = (!isOn).toJS;
      final tab = byId<web.HTMLElement>('tab-$name');
      isOn ? tab.setAttribute('aria-current', 'page') : tab.removeAttribute('aria-current');
    }
    if (!isScan) scan.stop();
    web.window.scrollTo(0.toJS, 0);
  }

  on(web.window, 'hashchange', (_) => show());
  show();
}
