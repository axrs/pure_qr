import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_site/src/content.dart';
import 'package:pure_qr_site/src/design.dart';
import 'package:test/test.dart';

/// A logo of 40 x 40 pixels in one color.
final _logo = QrImage(
  width: 40,
  height: 40,
  data: Uint8List.fromList([
    for (var i = 0; i < 40 * 40; i++) ...[255, 92, 138, 255],
  ]),
  format: ImageFormat.rgba,
);

void main() {
  group('contentOf', () {
    test('each kind of content gives a text from the example fields', () {
      for (final kind in ContentKind.values) {
        expect(contentOf(kind, exampleFields), isA<QrSuccess<String>>(), reason: kind.name);
      }
    });

    test('each kind gives the text of its helper', () {
      expect(contentOf(ContentKind.url, exampleFields).valueOrNull, 'https://qr.axrs.dev');
      expect(
        contentOf(ContentKind.wifi, const {
          'ssid': 'Home',
          'password': 'pw',
          'security': 'wpa3',
          'hidden': 'true',
        }).valueOrNull,
        'WIFI:T:SAE;S:Home;P:pw;H:true;;',
      );
      expect(contentOf(ContentKind.location, const {'latitude': '1.5', 'longitude': '-2'}).valueOrNull, 'geo:1.5,-2');
      expect(contentOf(ContentKind.event, exampleFields).valueOrNull, contains('SUMMARY:Launch party'));
      expect(contentOf(ContentKind.contact, exampleFields).valueOrNull, contains('ORG:Example Studio'));
    });

    test('a field that is not valid gives a failure', () {
      expect(contentOf(ContentKind.url, const {'url': '  '}), isA<QrFailure<String>>());
      expect(contentOf(ContentKind.location, const {'latitude': 'north', 'longitude': '1'}), isA<QrFailure<String>>());
      expect(contentOf(ContentKind.event, const {'summary': 'A'}), isA<QrFailure<String>>());
    });
  });

  group('Design', () {
    test('with no changes, the style is the preset', () {
      const design = Design(preset: 'ocean');

      expect(design.style.modules.fill, same(QrStylePresets.ocean.modules.fill));
      expect(design.style.finders.ring, QrStylePresets.ocean.finders.ring);
      expect(design.moduleColors.mode, FillMode.linear);
    });

    test('a change replaces only its value of the preset', () {
      final design = const Design(preset: 'ocean').copyWith(shape: QrModuleShape.heart, finderColor: 0xFF123456);

      expect(design.style.modules.shape, QrModuleShape.heart);
      expect(design.style.modules.fill, same(QrStylePresets.ocean.modules.fill));
      expect(design.style.finders.ringFill, isA<QrSolidFill>().having((f) => f.color, 'color', 0xFF123456));
    });

    test('a new preset removes the changes but keeps the content and the logo', () {
      final design = const Design(fields: {'url': 'x'})
          .copyWith(shape: QrModuleShape.dot, logo: _logo)
          .withPreset('dev');

      expect(design.shape, isNull);
      expect(design.moduleShape, QrStylePresets.dev.modules.shape);
      expect(design.fields, {'url': 'x'});
      expect(design.logo, same(_logo));
    });

    test('the colors of the modules give a solid fill or a gradient', () {
      const solid = (mode: FillMode.solid, first: 0xFF112233, last: 0xFF445566);
      const radial = (mode: FillMode.radial, first: 0xFF112233, last: 0xFF445566);

      expect(fillOf(solid), isA<QrSolidFill>());
      expect(colorsOf(fillOf(radial)), radial);
    });

    test('a design with no background has no background in its style', () {
      expect(const Design(transparent: true).style.background, isNull);
      expect(const Design().copyWith(background: 0xFFEEEEEE).backgroundColor, 0xFFEEEEEE);
    });

    test('a logo raises the error correction level until it fits', () {
      final design = const Design(ecc: ErrorCorrection.low).copyWith(logo: _logo);
      final symbol = design.symbol().valueOrNull!;

      expect(symbol.ecc, isNot(ErrorCorrection.low));
      expect(design.qrLogo!.whyNotIn(symbol), isNull);
      expect(design.withoutLogo().logo, isNull);
    });
  });

  group('a style with its own picture', () {
    test('has the picture, and a logo of the user or a cleared box replaces it', () {
      const design = Design(preset: 'christmasPresents');

      expect(design.qrLogo, same(QrChristmasStyles.presents.logo));
      expect(design.copyWith(emblem: false).qrLogo, isNull);
      expect(design.copyWith(logo: _logo).qrLogo?.image, same(_logo));
      expect(design.copyWith(emblem: false).withPreset('ocean').emblem, isTrue);
    });

    test('renders with no warning, with each content', () {
      for (final name in QrStylePresets.themed.keys) {
        for (final kind in ContentKind.values) {
          expect(
            render(Design(preset: name, kind: kind)).problem,
            isNull,
            reason: '$name ${kind.name}',
          );
        }
        expect(checkDesign(Design(preset: name)), isEmpty, reason: name);
      }
    });

    test('a color of the user replaces the second color too', () {
      final design = const Design(preset: 'christmasPresents').copyWith(finderColor: 0xFF123456);

      expect(design.style.finders.ringAccentFill, isNull);
      expect(design.style.modules.accentFill, same(QrChristmasStyles.presents.modules.accentFill));
    });
  });

  group('render', () {
    test('gives the SVG text, the text and the facts of the code', () {
      final rendered = render(const Design());

      expect(rendered.svg, startsWith('<svg'));
      expect(rendered.text, 'https://qr.axrs.dev');
      expect(rendered.facts, 'Version 2 · 25 × 25 modules · error correction M (15%)');
      expect(rendered.problem, isNull);
    });

    test('gives a sentence for a design that is not valid', () {
      final rendered = render(const Design(kind: ContentKind.wifi, fields: {'ssid': 'Home'}));

      expect(rendered.svg, isNull);
      expect(rendered.problem, 'The password is empty.');
    });

    test('each style is in one group, and its label has no name of the group', () {
      expect([for (final styles in styleGroups.values) ...styles.keys], stylePresets.keys);
      expect(styleLabel('Christmas', 'christmasCandyCanes'), 'candy canes');
      expect(styleLabel('Everyday', 'ocean'), 'ocean');
    });

    test('a PNG file and a preview for each preset, and no warning for a preset', () {
      final previews = presetPreviews(const Design());

      expect(previews.keys, stylePresets.keys);
      expect(renderPng(const Design(), 200)!.take(4), [0x89, 0x50, 0x4E, 0x47]);
      expect(checkDesign(const Design(preset: 'confetti')), isEmpty);
    });

    test('a dark background gives a warning', () {
      expect(checkDesign(const Design().copyWith(background: 0xFF202020)), isNotEmpty);
    });
  });

  test('a CSS color and a color go both ways', () {
    expect(cssOf(0xFF0A2540), '#0a2540');
    expect(colorOf('#0a2540'), 0xFF0A2540);
    expect(colorOf('blue'), isNull);
  });
}
