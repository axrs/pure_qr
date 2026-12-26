import 'dart:js_interop';

import 'package:pure_qr_site/src/app_info.dart';
import 'package:web/web.dart' as web;

import 'dom.dart';

/// Shows the download of the Android app, if the page has one next to it.
Future<void> showAppDownload() async {
  final AppInfo? info;
  try {
    final response = await web.window.fetch('app.json'.toJS, web.RequestInit(cache: 'no-cache')).toDart;
    if (!response.ok) return;
    info = AppInfo.parse((await response.text().toDart).toDart);
  } on Object {
    // Without a connection, the page has no download.
    return;
  }
  if (info == null) return;
  byId<web.HTMLAnchorElement>('app-link')
    ..href = info.file
    ..download = info.file;
  byId<web.HTMLElement>('app-facts').textContent = 'Version ${info.version} · ${info.size} · for 64-bit Android phones';
  final list = byId<web.HTMLElement>('app-digests');
  for (final (name, digest) in [
    ('SHA-256 of the file', info.sha256),
    ('SHA-512 of the file', info.sha512),
    ('SHA-256 of the signing certificate', info.certificate),
  ]) {
    list
      ..append(element('dt', text: name))
      ..append(element('dd', text: digest));
  }
  byId<web.HTMLElement>('app-command').textContent = 'sha256sum ${info.file}';
  byId<web.HTMLElement>('app-command-windows').textContent = 'Get-FileHash ${info.file}';
  byId<web.HTMLElement>('app').toggleAttribute('hidden', false);
}
