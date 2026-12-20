import 'dart:convert';
import 'dart:io';

import 'compare/workload.dart';

const _library = 'build/qr';
const _repository = 'https://github.com/paulmillr/qr.git';
const _data = 'build/benchmark';
const _program = 'benchmark/compare/pure_qr_program.dart';
const _rounds = 3;

/// Compares pure_qr with the latest commit of the `qr` library of Paul Miller, and writes a Markdown table to stdout.
///
/// It needs git and Node.js 22.18 or later. The optional argument is the length of each measurement in milliseconds.
void main(List<String> arguments) {
  final window = arguments.firstOrNull ?? '2000';
  final commit = _getLibrary();
  Directory(_data).createSync(recursive: true);
  final workloads = createWorkloads();
  writeWorkloads(workloads, folder: _data);

  // Windows does not start a program from a relative path with forward slashes.
  final compiled = File('$_data/pure_qr.exe').absolute.path;
  _run(Platform.resolvedExecutable, ['compile', 'exe', '-o', compiled, _program]);

  final programs = [
    () => _run(Platform.resolvedExecutable, [_program, _data, window]),
    () => _run(compiled, [_data, window]),
    () => _run('node', ['benchmark/compare/qr_js_program.mjs', _library, _data, window]),
  ];
  // Each round runs every program, so that a slow moment of the computer does not change only one of them.
  final rounds = [
    for (var i = 0; i < _rounds; i++) [for (final program in programs) _timesOf(program())],
  ];

  stdout.writeln('Dart ${Platform.version.split(' ').first}, Node ${_run('node', ['--version'])}, qr $commit\n');
  _writeTable(workloads, rounds);
}

/// Gets the latest commit of the library, and returns its description.
String _getLibrary() {
  if (Directory(_library).existsSync()) {
    _run('git', ['-C', _library, 'pull', '--quiet', '--ff-only']);
  } else {
    _run('git', ['clone', '--quiet', _repository, _library]);
  }
  return _run('git', ['-C', _library, 'describe', '--tags', '--always']);
}

String _run(String executable, List<String> arguments) {
  final result = Process.runSync(executable, arguments, stdoutEncoding: utf8, stderrEncoding: utf8);
  if (result.exitCode != 0) {
    throw ProcessException(executable, arguments, '${result.stdout}${result.stderr}', result.exitCode);
  }
  return (result.stdout as String).trim();
}

List<double> _timesOf(String json) => [
  for (final time in jsonDecode(json) as List<Object?>) (time! as num).toDouble(),
];

void _writeTable(List<Workload> workloads, List<List<List<double>>> rounds) {
  stdout
    ..writeln('| Workload | pure_qr, JIT | pure_qr, AOT | qr (JavaScript) |')
    ..writeln('|---|---:|---:|---:|');
  for (final (index, workload) in workloads.indexed) {
    final times = [
      for (var program = 0; program < 3; program++) _median([for (final round in rounds) round[program][index]]),
    ];
    stdout.writeln('| ${workload.name} | ${times.map(_format).join(' | ')} |');
  }
}

double _median(List<double> values) => (values.toList()..sort())[values.length ~/ 2];

String _format(double microseconds) => '${(microseconds / 1000).toStringAsFixed(3)} ms';
