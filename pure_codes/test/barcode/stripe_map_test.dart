import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/barcode/scan_line.dart';
import 'package:pure_codes/src/barcode/stripe_map.dart';
import 'package:pure_codes/src/core/gray_view.dart';
import 'package:test/test.dart';

const _side = 160;

CodeImage _draw(bool Function(int x, int y) isDark) => CodeImage(
  width: _side,
  height: _side,
  data: .fromList([
    for (var y = 0; y < _side; y++)
      for (var x = 0; x < _side; x++) isDark(x, y) ? 20 : 230,
  ]),
  format: .grayscale,
);

const _across = ScanLine((x: 0, y: 80), dx: 1, dy: 0, length: _side);
const _down = ScanLine((x: 80, y: 0), dx: 0, dy: 1, length: _side);

List<ScanLine> _partsOf(CodeImage image, ScanLine line) =>
    StripeMap.of(image).stripesOn(line, .find(line.read(GrayView(image)), contrast: 0.3));

void main() {
  test('a line has stripes only if it goes across the bars', () {
    // A sharp edge is between two rows or columns of pixels. The map must find it at each position.
    for (var offset = 0; offset < 4; offset++) {
      final bars = StripeMap.of(_draw((x, _) => (x + offset) % 4 < 2));
      final rows = StripeMap.of(_draw((_, y) => (y + offset) % 4 < 2));
      expect((bars.canHaveStripes(_across), bars.canHaveStripes(_down)), (true, false), reason: '$offset');
      expect((rows.canHaveStripes(_across), rows.canHaveStripes(_down)), (false, true), reason: '$offset');
    }
  });

  test('a flat image and a pattern of squares have no stripes', () {
    for (final isDark in [(int _, int _) => false, (int x, int y) => (x ~/ 3 + y ~/ 3).isOdd]) {
      final image = _draw(isDark);
      expect(StripeMap.of(image).canHaveStripes(_across), isFalse);
      expect(_partsOf(image, _across), isEmpty);
    }
  });

  test('stripesOn returns each group of bars with a margin', () {
    final image = _draw((x, y) => x < 40 || x >= 120 ? x % 4 < 2 : (x ~/ 3 + y ~/ 3).isOdd);
    final parts = _partsOf(image, _across);

    expect(parts, hasLength(2));
    expect(parts.first.start.x, 0);
    expect(parts.first.length, inInclusiveRange(50, 80));
    expect(parts.last.start.x, inInclusiveRange(80, 110));
    expect(parts.last.start.x + parts.last.length, _side);
  });
}
