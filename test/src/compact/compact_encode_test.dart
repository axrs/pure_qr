import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import '../test_utils.dart';
import 'compact_vectors.dart';

const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String _rowsOf(CompactQrSymbol code) => [
  for (var y = 0; y < code.height; y++)
    [for (var x = 0; x < code.width; x++) code.isDark(x: x, y: y) ? '1' : '0'].join(),
].join('\n');

Matcher _failsWith(QrFailureReason reason) =>
    isA<QrFailure<CompactQrSymbol>>().having((failure) => failure.reason, 'reason', reason);

void main() {
  group('encodeMicroQr', () {
    test('makes the same codes as another generator', () {
      expect(_rowsOf(successOf(encodeMicroQr(text: '12345'))), kMicro1);
      expect(_rowsOf(successOf(encodeMicroQr(text: '01234567', ecc: .low))), kMicro2);
      expect(_rowsOf(successOf(encodeMicroQr(text: '12345678901234567890123'))), kMicro3);
      expect(_rowsOf(successOf(encodeMicroQr(text: '12345678901234567890123456789012345'))), kMicro4);
    });

    test('selects the smallest size, and then the highest level', () {
      final one = successOf(encodeMicroQr(text: '123'));
      expect((one.name, one.ecc, one.width, one.height, one.format), ('M1', null, 11, 11, CompactQrFormat.micro));
      final two = successOf(encodeMicroQr(text: 'AB'));
      expect((two.name, two.ecc), ('M2', ErrorCorrection.medium));
      final four = successOf(encodeMicroQr(text: 'a' * 15));
      expect((four.name, four.ecc), ('M4', ErrorCorrection.low));
    });

    test('keeps the version, the level and the mask of the caller', () {
      final code = successOf(encodeMicroQr(text: '1', version: 4, ecc: .quartile, mask: 2));
      expect((code.name, code.ecc), ('M4', ErrorCorrection.quartile));
      expect(_rowsOf(code), isNot(_rowsOf(successOf(encodeMicroQr(text: '1', version: 4, ecc: .quartile, mask: 1)))));
    });

    test('refuses a text that is too long', () {
      for (final (text, limit) in [('9', 35), ('A', 21), ('a', 15)]) {
        expect(encodeMicroQr(text: text * limit), isA<QrSuccess<CompactQrSymbol>>());
        expect(encodeMicroQr(text: text * (limit + 1)), _failsWith(.textTooLong));
      }
      expect(encodeMicroQr(text: 'a', version: 2), _failsWith(.textTooLong));
    });

    test('refuses incorrect options', () {
      expect(encodeMicroQr(text: '1', version: 0), _failsWith(.invalidOptions));
      expect(encodeMicroQr(text: '1', version: 5), _failsWith(.invalidOptions));
      expect(encodeMicroQr(text: '1', mask: 4), _failsWith(.invalidOptions));
      expect(encodeMicroQr(text: '1', ecc: .high), _failsWith(.invalidOptions));
      expect(encodeMicroQr(text: '1', version: 1, ecc: .low), _failsWith(.invalidOptions));
    });
  });

  group('encodeRmqr', () {
    test('makes the same codes as another generator', () {
      final controls = String.fromCharCodes([for (var i = 1; i < 28; i++) i]);
      expect(_rowsOf(successOf(encodeRmqr(text: controls, ecc: .high, height: 13, width: 77))), kR13x77);
      final long = '${_letters * 3}${_letters.substring(0, 20)}';
      expect(_rowsOf(successOf(encodeRmqr(text: long, ecc: .high, height: 15, width: 139))), kR15x139);
      final longest = '${_letters * 4}ABCD';
      expect(_rowsOf(successOf(encodeRmqr(text: longest, ecc: .medium, height: 17, width: 139))), kR17x139);
    });

    test('selects the size with the smallest area', () {
      final small = successOf(encodeRmqr(text: '1'));
      expect((small.name, small.width, small.height), ('R11x27', 27, 11));
      expect(successOf(encodeRmqr(text: '1', height: 7)).name, 'R7x43');
      expect(successOf(encodeRmqr(text: '1', width: 59)).name, 'R7x59');
    });

    test('refuses a text that is too long', () {
      for (final (text, limit) in [('9', 361), ('A', 219), ('a', 150)]) {
        expect(successOf(encodeRmqr(text: text * limit)).name, 'R17x139');
        expect(encodeRmqr(text: text * (limit + 1)), _failsWith(.textTooLong));
      }
    });

    test('refuses incorrect options', () {
      expect(encodeRmqr(text: '1', height: 7, width: 27), _failsWith(.invalidOptions));
      expect(encodeRmqr(text: '1', height: 8), _failsWith(.invalidOptions));
      expect(encodeRmqr(text: '1', ecc: .low), _failsWith(.invalidOptions));
    });
  });

  test('CompactQrSymbol draws the code', () {
    final code = successOf(encodeMicroQr(text: '1'));
    expect(code.toBitmap().width, 15);
    expect(code.toBitmap(border: -1, scale: 3).height, 33);
    expect(code.isDark(x: -1, y: 0), isFalse);
    expect(code.toSvg(), startsWith('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 15 15"'));
    expect(code.toSvg(border: 0), contains('M0 0h1v1h-1z'));
  });
}
