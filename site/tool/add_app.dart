import 'dart:io';

import 'package:pure_qr_site/src/app_info.dart';

/// The name of the APK file on the page.
const _name = 'pure-qr-example.apk';

/// Copies a signed APK to the build of the page, with a JSON file of its digests.
///
/// Usage: `dart run tool/add_app.dart <path of the APK> <path of apksigner.jar>`
Future<void> main(List<String> arguments) async {
  final [apk, signer] = arguments;
  final certificates = await _run('java', ['-jar', signer, 'verify', '--print-certs', apk]);
  final certificate = certificateOf(certificates);
  if (certificate == null) _fail('The APK has no signature.');
  if (signerOf(certificates)?.contains('Android Debug') ?? true) {
    _fail('The debug key signed this APK. Build it with the release key: see example/README.md.');
  }
  final version = RegExp(
    r'^version: ([\d.]+)',
    multiLine: true,
  ).firstMatch(File('../example/pubspec.yaml').readAsStringSync())?.group(1);
  final sha256 = digestOf(await _run('sha256sum', [apk]));
  final sha512 = digestOf(await _run('sha512sum', [apk]));
  if (version == null || sha256 == null || sha512 == null) _fail('The version or a digest is not known.');
  final info = AppInfo(
    file: _name,
    version: version,
    bytes: File(apk).lengthSync(),
    sha256: sha256,
    sha512: sha512,
    certificate: certificate,
  );
  Directory('build').createSync();
  File(apk).copySync('build/$_name');
  File('build/app.json').writeAsStringSync(info.toJson());
  stdout.writeln(info.toJson());
}

Future<String> _run(String program, List<String> arguments) async {
  final result = await Process.run(program, arguments, runInShell: true);
  if (result.exitCode != 0) _fail('$program failed: ${result.stdout}${result.stderr}');
  return '${result.stdout}';
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
