import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  test('each emblem is in the layers of the drawing, in its square, and the decoder reads the code', () {
    for (final emblem in QrEmblem.values) {
      final style = QrStyle(logo: QrLogo.emblem(emblem));
      final symbol = successOf(style.encode(text: 'https://example.com'));
      final drawing = successOf(style.draw(symbol));
      final area = style.logo!.areaIn(symbol);

      expect(drawing.logo, isNull, reason: emblem.name);
      expect(drawing.layers.length, greaterThan(5), reason: emblem.name);
      for (final layer in drawing.layers.skip(3)) {
        void inside(double x, double y) {
          for (final value in [x - area.x - 4, y - area.y - 4]) {
            expect(value, inInclusiveRange(0, area.side), reason: emblem.name);
          }
        }

        layer.path.visit(moveTo: inside, lineTo: inside, cubicTo: (_, _, _, _, x, y) => inside(x, y), close: () {});
      }
      expect(QrStyleCheck.of(symbol, style), isEmpty, reason: emblem.name);
    }
  });

  test('each emblem is the logo of one themed style', () {
    final logos = [for (final style in QrStylePresets.themed.values) style.logo?.emblem];

    expect(logos.toSet(), QrEmblem.values.toSet());
    expect(logos, hasLength(QrEmblem.values.length));
  });

  test('encode of a style raises the error correction for its logo, and keeps the options with no logo', () {
    const opts = QrOpts(ecc: .low);
    const style = QrStyle(logo: QrLogo.emblem(.christmasTree));

    expect(successOf(style.encode(text: 'HELLO', opts: opts)).ecc, isNot(ErrorCorrection.low));
    expect(successOf(const QrStyle().encode(text: 'HELLO', opts: opts)).ecc, ErrorCorrection.low);
  });

  test('a code that cannot hold the emblem gives a failure', () {
    final symbol = successOf(
      encodeQR(
        text: 'https://example.com',
        opts: const QrOpts(ecc: .low),
      ),
    );

    expect(
      QrChristmasStyles.presents.draw(symbol),
      isA<QrFailure<QrDrawing>>().having((f) => f.reason, 'reason', QrFailureReason.logoTooLarge),
    );
  });
}
