import 'package:pure_codes/pure_codes.dart';
import 'package:test/test.dart';

void main() {
  const CodeResult<int> success = CodeSuccess(2);
  const CodeResult<int> failure = CodeFailure(.textTooLong, 'too long');

  test('valueOrNull gives the value of a success only', () {
    expect((success.valueOrNull, failure.valueOrNull), (2, null));
  });

  test('map changes the value of a success, and keeps a failure', () {
    expect(success.map((value) => '$value'), const CodeSuccess('2'));
    expect(failure.map((value) => '$value'), const CodeFailure<String>(.textTooLong, 'too long'));
  });

  test('toString gives the value or the reason', () {
    expect('$success, $failure', 'CodeSuccess(2), CodeFailure(textTooLong: too long)');
  });
}
