import 'package:pure_qr/pure_qr.dart';

/// Returns the letter of [ecc]: L, M, Q or H.
String eccLetter(ErrorCorrection ecc) => switch (ecc) {
  ErrorCorrection.low => 'L',
  ErrorCorrection.medium => 'M',
  ErrorCorrection.quartile => 'Q',
  ErrorCorrection.high => 'H',
};

/// Returns [ms] milliseconds as a short text, for example "36 ms", or "–" if [ms] is `null`.
String formatMs(double? ms) {
  if (ms == null) return '–';
  return ms < 10 ? '${ms.toStringAsFixed(1)} ms' : '${ms.round()} ms';
}

/// Returns the time from [then] to [now] as a short text, for example "now", "12 s ago" or "3 min ago".
String ageOf(DateTime then, DateTime now) {
  final age = now.difference(then);
  if (age.inSeconds < 2) return 'now';
  if (age.inMinutes < 1) return '${age.inSeconds} s ago';
  if (age.inHours < 1) return '${age.inMinutes} min ago';
  return '${age.inHours} h ago';
}

/// Returns the time of day of [time], for example "08:14:02".
String clockOf(DateTime time) =>
    [time.hour, time.minute, time.second].map((part) => part.toString().padLeft(2, '0')).join(':');
