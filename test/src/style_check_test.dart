import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

final _symbol = successOf(
  encodeQR(
    text: 'https://example.com/check',
    opts: const QrOpts(ecc: .quartile),
  ),
);

Set<QrStyleIssue> _issuesOf(QrStyle style, {bool decode = false}) =>
    QrStyleCheck.of(_symbol, style, decode: decode).map((warning) => warning.issue).toSet();

void main() {
  test('the default style and a style of round shapes have no problem, and decode', () {
    expect(_issuesOf(const QrStyle(), decode: true), isEmpty);
    expect(
      _issuesOf(
        const QrStyle(
          modules: QrModuleStyle(shape: .dot, size: 0.8, fill: .solid(0xFF1A237E)),
          finders: QrFinderStyle(ring: .circle, center: .circle),
        ),
        decode: true,
      ),
      isEmpty,
    );
  });

  test('yellow modules on white have a low contrast', () {
    expect(_issuesOf(const QrStyle(modules: QrModuleStyle(fill: .solid(0xFFFFD600)))), {QrStyleIssue.lowContrast});
  });

  test('the light end of a gradient counts in the contrast', () {
    const gradient = QrFill.linear(
      from: (x: 0, y: 0),
      to: (x: 1, y: 1),
      stops: [(offset: 0, color: 0xFF000000), (offset: 1, color: 0xFFE0E0E0)],
    );

    expect(_issuesOf(const QrStyle(modules: QrModuleStyle(fill: gradient))), {QrStyleIssue.lowContrast});
  });

  test('white modules on black are inverted', () {
    const style = QrStyle(
      modules: QrModuleStyle(fill: .solid(0xFFFFFFFF)),
      background: .solid(0xFF000000),
    );

    expect(_issuesOf(style), {QrStyleIssue.inverted});
  });

  test('a transparent background, small modules and a small quiet zone are problems', () {
    const style = QrStyle(background: null, modules: QrModuleStyle(shape: .dot, size: 0.4), quietZone: 1);

    expect(_issuesOf(style), {
      QrStyleIssue.transparentBackground,
      QrStyleIssue.smallModules,
      QrStyleIssue.smallQuietZone,
    });
  });

  test('a style that is not valid has only that problem', () {
    expect(_issuesOf(const QrStyle(modules: QrModuleStyle(size: 2)), decode: true), {QrStyleIssue.invalidStyle});
  });

  test('a code that the decoder cannot read is a problem for each size and blur', () {
    const style = QrStyle(modules: QrModuleStyle(fill: .solid(0xFFFFFFFF)));
    final warnings = QrStyleCheck.of(_symbol, style).where((warning) => warning.issue == .notDecoded);

    expect(warnings, hasLength(6));
    expect(warnings.first.message, 'the decoder did not read the code with 6 pixels for each module');
    expect(warnings.last.message, 'the decoder did not read the code with 8.6 pixels for each module');
  });
}
