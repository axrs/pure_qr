/// The strength of the error correction. A higher level repairs more damage, but the code has space for less text.
///
/// Each kind of code gives its own meaning to the levels.
enum ErrorCorrection {
  /// The least repair, for clean conditions.
  low,

  /// The level for most uses.
  medium,

  /// More repair than [medium].
  quartile,

  /// The most repair, for codes that get much damage.
  high,
}
