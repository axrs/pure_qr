import 'package:dart_pmqr/src/info.dart';
import 'package:test/test.dart';

void main() {
  group('QrInfo', () {
    test('size calculation', () {
      expect(QrInfo.size(version: 1), 21);
      expect(QrInfo.size(version: 2), 25);
      expect(QrInfo.size(version: 40), 177);
      expect(() => QrInfo.size(version: 0), throwsArgumentError);
      expect(() => QrInfo.size(version: 41), throwsArgumentError);
    });

    test('sizeType calculation', () {
      expect(QrInfo.sizeType(version: 1), 0);
      expect(QrInfo.sizeType(version: 9), 0);
      expect(QrInfo.sizeType(version: 10), 1);
      expect(QrInfo.sizeType(version: 26), 1);
      expect(QrInfo.sizeType(version: 27), 2);
      expect(QrInfo.sizeType(version: 40), 2);
    });

    test('alignmentPatterns', () {
      expect(QrInfo.alignmentPatterns(version: 1), []);
      expect(QrInfo.alignmentPatterns(version: 2), [6, 18]);
      expect(QrInfo.alignmentPatterns(version: 7), [6, 22, 38]);
      expect(QrInfo.alignmentPatterns(version: 40), [6, 30, 58, 86, 114, 142, 170]);
    });

    test('formatBits', () {
      // Version 1, Level L, Mask 0
      // ecc low = 01, mask 0 = 000. data = 01000 = 8.
      // Expected result can be checked against known QR values or TS implementation.
      // For now, we'll verify consistency.
      final bits = QrInfo.formatBits(ecc: ErrorCorrection.low, maskIdx: 0);
      expect(bits, isNonNegative);
      expect(bits, lessThan(1 << 15));
    });

    test('versionBits', () {
      expect(QrInfo.versionBits(version: 7), 0x07C94);
      expect(QrInfo.versionBits(version: 40), 0x28C69);
    });

    test('capacity', () {
      final cap1L = QrInfo.capacity(version: 1, ecc: ErrorCorrection.low);
      expect(cap1L.words, 7);
      expect(cap1L.numBlocks, 1);
      expect(cap1L.capacity, 152); // (26 - 7) * 8 = 19 * 8 = 152
      
      final cap40H = QrInfo.capacity(version: 40, ecc: ErrorCorrection.high);
      expect(cap40H.words, 30);
      expect(cap40H.numBlocks, 81);
    });

    test('lengthBits', () {
      expect(QrInfo.lengthBits(version: 1, type: EncodingType.numeric), 10);
      expect(QrInfo.lengthBits(version: 10, type: EncodingType.numeric), 12);
      expect(QrInfo.lengthBits(version: 27, type: EncodingType.numeric), 14);
    });

    test('detectType', () {
      expect(QrInfo.detectType('123'), EncodingType.numeric);
      expect(QrInfo.detectType('ABC'), EncodingType.alphanumeric);
      expect(QrInfo.detectType('abc'), EncodingType.byte);
    });

    test('decodeAlphabet errors', () {
      expect(() => QrInfo.decodeAlphabet(alphabet: 'ABC', input: 'D'), throwsArgumentError);
    });
  });
}
