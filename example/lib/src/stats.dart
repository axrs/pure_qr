import 'dart:math' as math;

/// The measurements of one decoded frame.
typedef FrameStat = ({DateTime at, double copyMs, double decodeMs, int codes});

/// The result of a run with some settings, which the user saved to compare it with other settings.
typedef SavedRun = ({String label, double medianMs, double codesPerFrame});

/// The number of frames that the statistics keep.
const _maxFrames = 120;

/// The time in which the statistics count the frames for each second.
const _rateWindow = Duration(seconds: 2);

/// The measurements of the last decoded frames.
class ScanStats {
  final List<FrameStat> _frames = [];
  final List<SavedRun> _saved = [];

  /// The last frames, the oldest first.
  List<FrameStat> get frames => List.unmodifiable(_frames);

  /// The runs that the user saved, the oldest first.
  List<SavedRun> get saved => List.unmodifiable(_saved);

  /// The time of the decode of each of the last [count] frames, in milliseconds.
  List<double> recentDecodeMs([int count = 60]) => [
    for (final frame in _frames.skip(math.max(0, _frames.length - count))) frame.decodeMs,
  ];

  /// The median time of a decode, or `null` if there is no frame.
  double? get medianMs => percentileOf(_decodeTimes, 50);

  /// The 95th percentile of the time of a decode, or `null` if there is no frame.
  double? get p95Ms => percentileOf(_decodeTimes, 95);

  /// The average time of the copy of a frame, or `null` if there is no frame.
  double? get copyMs => _averageOf([for (final frame in _frames) frame.copyMs]);

  /// The average time of a decode, or `null` if there is no frame.
  double? get decodeMs => _averageOf(_decodeTimes);

  /// The average number of codes in a frame, or `null` if there is no frame.
  double? get codesPerFrame => _averageOf([for (final frame in _frames) frame.codes.toDouble()]);

  /// The number of decoded frames in one second, at the time [now].
  double framesPerSecond(DateTime now) {
    final start = now.subtract(_rateWindow);
    final count = _frames.where((frame) => frame.at.isAfter(start)).length;
    return count * Duration.millisecondsPerSecond / _rateWindow.inMilliseconds;
  }

  List<double> get _decodeTimes => [for (final frame in _frames) frame.decodeMs];

  /// Adds the measurements of one frame. The oldest frame goes when there are too many.
  void add(FrameStat frame) {
    _frames.add(frame);
    if (_frames.length > _maxFrames) _frames.removeAt(0);
  }

  /// Removes the frames. The saved runs stay.
  void reset() => _frames.clear();

  /// Saves the median time and the codes per frame of the frames now, with the name [label].
  void saveRun(String label) {
    final (median, codes) = (medianMs, codesPerFrame);
    if (median == null || codes == null) return;
    _saved.add((label: label, medianMs: median, codesPerFrame: codes));
  }
}

/// Returns the [percent] percentile of [values], or `null` if [values] is empty.
double? percentileOf(List<double> values, int percent) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final rank = (percent / 100 * (sorted.length - 1)).round();
  return sorted[rank];
}

double? _averageOf(List<double> values) => values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
