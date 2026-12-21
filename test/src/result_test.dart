import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

void main() {
  group('QrSuccess', () {
    test('valueOrNull is the value', () {
      expect(const QrSuccess(3).valueOrNull, 3);
    });

    test('map changes the value', () {
      expect(const QrSuccess(3).map((value) => '$value'), const QrSuccess('3'));
    });

    test('two successes with the same value are equal', () {
      expect(const QrSuccess('a'), const QrSuccess('a'));
      expect(const QrSuccess('a').hashCode, const QrSuccess('a').hashCode);
      expect(const QrSuccess('a'), isNot(const QrSuccess('b')));
    });

    test('toString shows the value', () {
      expect(const QrSuccess(7).toString(), 'QrSuccess(7)');
    });
  });

  group('QrFailure', () {
    test('valueOrNull is null', () {
      expect(const QrFailure<int>(.unreadableCode).valueOrNull, isNull);
    });

    test('map keeps the cause', () {
      final QrResult<String> result = const QrFailure<int>(.textTooLong, 'too long').map((value) => '$value');

      expect(result, const QrFailure<String>(.textTooLong, 'too long'));
    });

    test('a failure is equal to a failure with the same cause and message', () {
      expect(const QrFailure<int>(.unreadableCode, 'x'), const QrFailure<String>(.unreadableCode, 'x'));
      expect(const QrFailure<int>(.unreadableCode).hashCode, const QrFailure<int>(.unreadableCode).hashCode);
      expect(const QrFailure<int>(.unreadableCode), isNot(const QrFailure<int>(.imageTooSmall)));
    });

    test('toString shows the cause and the message', () {
      expect(const QrFailure<int>(.unreadableCode).toString(), 'QrFailure(unreadableCode)');
      expect(const QrFailure<int>(.invalidImage, 'short').toString(), 'QrFailure(invalidImage: short)');
    });
  });

  test('a switch reads each case', () {
    String describe(QrResult<int> result) => switch (result) {
      QrSuccess(:final value) => 'value $value',
      QrFailure(:final reason) => 'failed: ${reason.name}',
    };

    expect(describe(const QrSuccess(1)), 'value 1');
    expect(describe(const QrFailure(.workerDisposed)), 'failed: workerDisposed');
  });
}
