/// The cause of a [QrFailure].
enum QrFailureReason {
  /// The decoder found a code, but the code has too many errors, or its format is not valid.
  unreadableCode,

  /// The image is too small to have a code.
  imageTooSmall,

  /// The pixel data of a `QrImage` does not agree with its size, its format or its row length.
  invalidImage,

  /// A `Bitmap` does not have the size or the content that the operation needs.
  invalidBitmap,

  /// An option has a value that is not permitted, for example a version outside 1 to 40.
  invalidOptions,

  /// The text does not fit in a code with the selected version and error correction.
  textTooLong,

  /// The text has a character that the selected encoding cannot hold.
  unsupportedText,

  /// The logo of a style covers too much of the code for its error correction to repair.
  logoTooLarge,

  /// A newer image for the `QrWorker` replaced the image of the request before the worker started it.
  superseded,

  /// The `QrWorker` was disposed before it completed the request.
  workerDisposed,

  /// The background isolate of a `QrWorker` stopped because of an unexpected problem.
  workerFailed,
}

/// The result of an operation that can fail: a [QrSuccess] or a [QrFailure].
///
/// The package does not throw. Use a `switch` to read a result. The analyzer then makes sure that you examine the two
/// cases.
///
/// ```dart
/// switch (QrDecoder.decode(image)) {
///   case QrSuccess(:final value):
///     print(value.text);
///   case QrFailure(:final reason):
///     print('No text: $reason');
/// }
/// ```
sealed class QrResult<T> {
  const QrResult();

  /// The value of a [QrSuccess], or `null` for a [QrFailure].
  T? get valueOrNull => switch (this) {
    QrSuccess(:final value) => value,
    QrFailure() => null,
  };

  /// Returns the result of [transform] for the value of a [QrSuccess]. Returns a [QrFailure] with the same cause.
  QrResult<R> map<R>(R Function(T value) transform) => switch (this) {
    QrSuccess(:final value) => QrSuccess(transform(value)),
    final QrFailure<T> failure => failure.retyped(),
  };
}

/// A result with a value.
final class QrSuccess<T> extends QrResult<T> {
  /// Creates a result with [value].
  const QrSuccess(this.value);

  /// The value of the operation.
  final T value;

  @override
  bool operator ==(Object other) => other is QrSuccess<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'QrSuccess($value)';
}

/// A result with no value, and the cause of the failure.
final class QrFailure<T> extends QrResult<T> {
  /// Creates a failure because of [reason]. The [message] gives more detail.
  const QrFailure(this.reason, [this.message = '']);

  /// The cause of the failure.
  final QrFailureReason reason;

  /// A description of the failure for a person, for example for a log. It can be empty.
  final String message;

  /// Returns the same failure as a result of a different type.
  QrFailure<R> retyped<R>() => .new(reason, message);

  @override
  bool operator ==(Object other) => other is QrFailure && other.reason == reason && other.message == message;

  @override
  int get hashCode => Object.hash(reason, message);

  @override
  String toString() => message.isEmpty ? 'QrFailure(${reason.name})' : 'QrFailure(${reason.name}: $message)';
}
