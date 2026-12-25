/// The cause of a [CodeFailure].
enum CodeFailureReason {
  /// The image is too small to have a code.
  imageTooSmall,

  /// The pixel data of a `CodeImage` does not agree with its size, its format or its row length.
  invalidImage,

  /// An option has a value that is not permitted.
  invalidOptions,

  /// The text does not fit in a code with the selected size and error correction.
  textTooLong,

  /// The text has a character, a length or a check digit that the format does not permit.
  unsupportedText,
}

/// The result of an operation that can fail: a [CodeSuccess] or a [CodeFailure].
///
/// The package does not throw. Use a `switch` to read a result. The analyzer then makes sure that you examine the two
/// cases.
///
/// ```dart
/// switch (RingDecoder.decode(image, stopAtFirst: true)) {
///   case CodeSuccess(:final value):
///     print(value.firstOrNull?.text);
///   case CodeFailure(:final reason):
///     print('Failure: $reason');
/// }
/// ```
sealed class CodeResult<T> {
  const CodeResult();

  /// The value of a [CodeSuccess], or `null` for a [CodeFailure].
  T? get valueOrNull => switch (this) {
    CodeSuccess(:final value) => value,
    CodeFailure() => null,
  };

  /// Returns the result of [transform] for the value of a [CodeSuccess]. Returns a [CodeFailure] with the same cause.
  CodeResult<R> map<R>(R Function(T value) transform) => switch (this) {
    CodeSuccess(:final value) => CodeSuccess(transform(value)),
    final CodeFailure<T> failure => failure.retyped(),
  };
}

/// A result with a value.
final class CodeSuccess<T> extends CodeResult<T> {
  /// Creates a result with [value].
  const CodeSuccess(this.value);

  /// The value of the operation.
  final T value;

  @override
  bool operator ==(Object other) => other is CodeSuccess<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'CodeSuccess($value)';
}

/// A result with no value, and the cause of the failure.
final class CodeFailure<T> extends CodeResult<T> {
  /// Creates a failure because of [reason]. The [message] gives more detail.
  const CodeFailure(this.reason, [this.message = '']);

  /// The cause of the failure.
  final CodeFailureReason reason;

  /// A description of the failure for a person, for example for a log. It can be empty.
  final String message;

  /// Returns the same failure as a result of a different type.
  CodeFailure<R> retyped<R>() => .new(reason, message);

  @override
  bool operator ==(Object other) => other is CodeFailure && other.reason == reason && other.message == message;

  @override
  int get hashCode => Object.hash(reason, message);

  @override
  String toString() => message.isEmpty ? 'CodeFailure(${reason.name})' : 'CodeFailure(${reason.name}: $message)';
}
