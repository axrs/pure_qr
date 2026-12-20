import 'package:pure_qr/pure_qr.dart';

/// A code that the app read one or more times.
class CapturedCode {
  /// Creates a captured code.
  const CapturedCode({
    required this.latest,
    required this.reads,
    required this.firstSeen,
    required this.lastSeen,
    required this.decodeMs,
  });

  /// The last result for the text of this code.
  final QrDecodeResult latest;

  /// The number of frames in which the app read the code.
  final int reads;

  /// The time of the first read.
  final DateTime firstSeen;

  /// The time of the last read.
  final DateTime lastSeen;

  /// The time of the decode of the last frame with the code, in milliseconds.
  final double decodeMs;

  /// The text of the code.
  String get text => latest.text;

  /// The kind of text.
  CodeKind get kind => kindOf(text);
}

/// The kinds of text that the list can show alone.
enum CodeKind {
  /// A web address.
  link,

  /// The settings of a Wi-Fi network.
  wifi,

  /// Any other text.
  text,
}

/// Returns the kind of [text].
CodeKind kindOf(String text) {
  final lower = text.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) return CodeKind.link;
  if (text.startsWith('WIFI:')) return CodeKind.wifi;
  return CodeKind.text;
}

/// The codes that the app read, one for each text.
class CaptureStore {
  final Map<String, CapturedCode> _codes = {};

  /// The codes, the last read first.
  List<CapturedCode> get codes => _codes.values.toList()..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));

  /// The number of codes.
  int get length => _codes.length;

  /// Returns the code with [text], or `null`.
  CapturedCode? operator [](String text) => _codes[text];

  /// Adds the [results] of one frame, which the app read at the time [at].
  void addAll(List<QrDecodeResult> results, {required DateTime at, required double decodeMs}) {
    for (final text in {for (final result in results) result.text}) {
      final result = results.lastWhere((result) => result.text == text);
      final old = _codes[text];
      _codes[text] = CapturedCode(
        latest: result,
        reads: (old?.reads ?? 0) + 1,
        firstSeen: old?.firstSeen ?? at,
        lastSeen: at,
        decodeMs: decodeMs,
      );
    }
  }

  /// Removes all the codes.
  void clear() => _codes.clear();
}
