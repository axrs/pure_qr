import 'dart:io';

import 'package:test/test.dart';

import '../../tool/src/import_rules.dart';

void main() {
  List<String> broken(String file, String source) => [for (final each in checkFile(file, source)) '$each'];

  group('checkFile', () {
    test('a file can import the allowed libraries, this package and relative files', () {
      const source = '''
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_qr/src/bitmap.dart';
import 'gf.dart';
''';
      expect(broken('lib/src/a.dart', source), isEmpty);
    });

    test('another package or a platform library is a violation', () {
      const source = '''
import 'dart:io';
import 'package:meta/meta.dart';
export 'dart:ui';
''';
      expect(broken('lib/src/a.dart', source), [
        'lib/src/a.dart:1: must not import dart:io',
        'lib/src/a.dart:2: must not import package:meta/meta.dart',
        'lib/src/a.dart:3: must not import dart:ui',
      ]);
    });

    test('only the worker can import dart:isolate', () {
      const source = "import 'dart:isolate';\n";
      expect(broken('lib/src/worker.dart', source), isEmpty);
      expect(broken('lib/src/decoder.dart', source), ['lib/src/decoder.dart:1: must not import dart:isolate']);
    });

    test('a conditional import on more than one line is read in full', () {
      const source = "import 'stub.dart'\n    if (dart.library.io) 'dart:io';\n";
      expect(broken('lib/src/a.dart', source), ['lib/src/a.dart:1: must not import dart:io']);
    });
  });

  test('a package can import only itself', () {
    const source = "import 'package:pure_qr/pure_qr.dart';\nimport 'package:pure_codes/pure_codes.dart';\n";

    expect(
      [for (final each in checkFile('lib/a.dart', source, package: 'pure_codes')) '$each'],
      ['lib/a.dart:1: must not import package:pure_qr/pure_qr.dart'],
    );
  });

  test('checkPubspec refuses a runtime dependency and allows a dev dependency', () {
    const source = 'name: pure_qr\ndependencies:\n  meta: ^1.0.0\ndev_dependencies:\n  test: ^1.0.0\n';
    expect(
      [for (final each in checkPubspec(source)) '$each'],
      ['pubspec.yaml:3: pure_qr must not depend on meta at runtime'],
    );
  });

  test('the repository agrees with the rules', () {
    expect(checkRepository(Directory('.')), isEmpty);
    expect(checkRepository(Directory('pure_codes')), isEmpty);
  });
}
