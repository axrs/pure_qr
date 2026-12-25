/// The rules that keep the package free of runtime dependencies and of platform libraries, and a checker for them.
library;

import 'dart:io';

/// The name of the package.
const packageName = 'pure_qr';

/// The Dart libraries that each file of `lib` can import.
const allowedLibraries = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:core',
  'dart:developer',
  'dart:math',
  'dart:typed_data',
};

/// The other Dart libraries that some files of `lib` can import. Only the worker starts an isolate.
const allowedInFile = {
  'lib/src/worker.dart': {'dart:isolate'},
  'lib/src/worker_isolate.dart': {'dart:isolate'},
  'lib/src/worker_messages.dart': {'dart:isolate'},
};

/// A broken import rule.
final class Violation {
  /// Makes a violation at [line] in [file].
  const Violation(this.file, this.line, this.message);

  /// The path of the file, from the root of the repository.
  final String file;

  /// The line of the import or export directive, or of the dependency. The first line is 1.
  final int line;

  /// A description of the problem.
  final String message;

  @override
  String toString() => '$file:$line: $message';
}

final _directive = RegExp(r'^(import|export)\b');
final _quoted = RegExp('''['"]([^'"]+)['"]''');
final _section = RegExp(r'^(\S[^:]*):');
final _entry = RegExp(r'^  (\w+):');

/// Whether the [file] can import [uri]: an allowed Dart library, this package, or a relative path.
bool isAllowed(String file, String uri, {String package = packageName}) {
  if (uri.startsWith('dart:')) return allowedLibraries.contains(uri) || (allowedInFile[file]?.contains(uri) ?? false);
  return !uri.startsWith('package:') || uri.startsWith('package:$package/');
}

/// Checks the import and export directives in the [source] of the [file].
List<Violation> checkFile(String file, String source, {String package = packageName}) {
  final lines = source.split('\n');
  final violations = <Violation>[];
  for (var i = 0; i < lines.length; i++) {
    if (!_directive.hasMatch(lines[i])) continue;
    final start = i;
    // A directive can continue on the next lines, for example a conditional import. It stops at `;`.
    final directive = StringBuffer(lines[i]);
    while (!lines[i].contains(';') && i + 1 < lines.length) {
      directive.writeln(lines[++i]);
    }
    for (final match in _quoted.allMatches('$directive')) {
      final uri = match.group(1) ?? '';
      if (!isAllowed(file, uri, package: package)) violations.add(Violation(file, start + 1, 'must not import $uri'));
    }
  }
  return violations;
}

/// Returns the name of the package in the [source] of `pubspec.yaml`.
String packageNameIn(String source) =>
    RegExp(r'^name: *(\w+)', multiLine: true).firstMatch(source)?.group(1) ?? packageName;

/// Checks that the [source] of `pubspec.yaml` has no runtime dependencies. A dev dependency is allowed.
List<Violation> checkPubspec(String source) {
  final package = packageNameIn(source);
  final lines = source.split('\n');
  final violations = <Violation>[];
  String? section;
  for (var i = 0; i < lines.length; i++) {
    section = _section.firstMatch(lines[i])?.group(1) ?? section;
    final name = _entry.firstMatch(lines[i])?.group(1);
    if (section == 'dependencies' && name != null) {
      violations.add(Violation('pubspec.yaml', i + 1, '$package must not depend on $name at runtime'));
    }
  }
  return violations;
}

/// Checks `pubspec.yaml` and the Dart files in `lib` of the repository [root].
List<Violation> checkRepository(Directory root) {
  final rootPath = root.absolute.path.replaceAll(r'\', '/');
  String relative(File file) => file.absolute.path.replaceAll(r'\', '/').substring(rootPath.length + 1);
  final files = [
    for (final file in Directory('${root.path}/lib').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file,
  ]..sort((a, b) => a.path.compareTo(b.path));
  final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
  return [
    ...checkPubspec(pubspec),
    for (final file in files) ...checkFile(relative(file), file.readAsStringSync(), package: packageNameIn(pubspec)),
  ];
}
