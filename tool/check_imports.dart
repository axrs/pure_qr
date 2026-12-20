/// Checks that `lib` agrees with the import rules in `src/import_rules.dart`.
///
/// Give the root of the repository as the first argument. The default is the current directory.
/// The exit code is 1 if a rule is broken, and 0 if all imports agree with the rules.
library;

import 'dart:io';

import 'src/import_rules.dart';

void main(List<String> args) {
  final violations = checkRepository(Directory(args.firstOrNull ?? '.'));
  violations.forEach(stderr.writeln);
  if (violations.isEmpty) {
    stdout.writeln('All imports agree with the rules.');
  } else {
    stdout.writeln('Broken import rules: ${violations.length}.');
  }
  exitCode = violations.isEmpty ? 0 : 1;
}
