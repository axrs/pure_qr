import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Runs `no_asserts_main.dart` with assertions off, as in a release build, and gives its output.
Future<List<String>> _runWithoutAsserts() async {
  final process = await Process.start(Platform.resolvedExecutable, [
    '--no-enable-asserts',
    'test/src/no_asserts_main.dart',
  ]);
  // The program can stay in a loop if the error correction is wrong.
  addTearDown(() => process.kill(.sigkill));
  final lines = await process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .timeout(const Duration(seconds: 20), onTimeout: (sink) => sink.close())
      .toList();
  if (lines.isEmpty) {
    process.kill(.sigkill);
    fail('The program gave no output: ${await process.stderr.transform(utf8.decoder).join()}');
  }
  return lines;
}

void main() {
  test('the error correction operates with assertions off, as in a release build', () async {
    expect(await _runWithoutAsserts(), ['asserts: false', 'encode: true', 'correct: true']);
  });
}
