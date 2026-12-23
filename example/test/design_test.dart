import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/design.dart';
import 'package:pure_qr_example/src/samples.dart';

void main() {
  test('each kind of content gives a text from its example fields', () {
    for (final kind in ContentKind.values) {
      expect(contentOf(kind, exampleFields), isA<QrSuccess<String>>(), reason: kind.name);
    }
  });

  test('each kind of content gives the text of its helper', () {
    expect(
      contentOf(ContentKind.wifi, const {'ssid': 'Home', 'password': 'secret'}).valueOrNull,
      'WIFI:T:WPA;S:Home;P:secret;;',
    );
    expect(contentOf(ContentKind.sms, const {'number': '123', 'message': 'Hi'}).valueOrNull, 'SMSTO:123:Hi');
    expect(contentOf(ContentKind.location, const {'latitude': '1.5', 'longitude': '-2'}).valueOrNull, 'geo:1.5,-2');
    expect(contentOf(ContentKind.whatsapp, const {'number': '+61 4'}).valueOrNull, 'https://wa.me/614');
    expect(contentOf(ContentKind.contact, const {'name': 'Alex'}).valueOrNull, contains('FN:Alex'));
    expect(contentOf(ContentKind.event, exampleFields).valueOrNull, contains('SUMMARY:Launch party'));
  });

  test('a field that is not valid gives a failure', () {
    expect(contentOf(ContentKind.text, const {}), isA<QrFailure<String>>());
    expect(contentOf(ContentKind.location, const {'latitude': 'north', 'longitude': '1'}), isA<QrFailure<String>>());
    expect(
      contentOf(ContentKind.event, const {'summary': 'A', 'start': 'soon', 'end': 'later'}),
      isA<QrFailure<String>>(),
    );
  });

  test('the changes replace only their values of the preset', () {
    const changes = StyleChanges(shape: QrModuleShape.heart, color: 0xFF1A237E);
    final style = changes.applyTo(QrStylePresets.ocean);

    expect(style.modules.shape, QrModuleShape.heart);
    expect(style.modules.fill, isA<QrSolidFill>().having((f) => f.color, 'color', 0xFF1A237E));
    expect(style.finders.ring, QrStylePresets.ocean.finders.ring);
    expect(style.finders.centerFill, isNull);
    expect(const StyleChanges().applyTo(QrStylePresets.ocean).modules.fill, same(QrStylePresets.ocean.modules.fill));
  });

  test('a design with a logo raises the error correction until the logo fits', () {
    const design = CodeDesign(withLogo: true, ecc: ErrorCorrection.low);
    final symbol = design.symbol().valueOrNull!;

    expect(sampleLogo.whyNotIn(symbol), isNull);
    expect(design.style.logo, same(sampleLogo));
  });

  test('the preview has a PNG file, an SVG text and no warning for each theme with a picture in the middle', () {
    for (final preset in stylePresets.keys) {
      final design = CodeDesign(preset: preset, withLogo: !QrStylePresets.themed.containsKey(preset));
      final preview = renderDesign(design, size: 300);

      expect(preview.png, isNotNull, reason: preset);
      expect(preview.svg, startsWith('<svg'), reason: preset);
      expect(preview.notes.where((note) => note.startsWith('Warning')), isEmpty, reason: preset);
    }
  });

  test('a picture has no warning with the classic theme, and the check warns about a light finder color', () {
    final classic = renderDesign(const CodeDesign(withPicture: true), size: 300);
    final ocean = renderDesign(const CodeDesign(preset: 'ocean', withPicture: true), size: 300);

    expect(classic.notes.where((note) => note.startsWith('Warning')), isEmpty);
    expect(ocean.notes, contains(startsWith('Warning: the contrast ratio')));
  });

  test('the preview of a design that is not valid has no files and tells why', () {
    final preview = renderDesign(const CodeDesign(kind: ContentKind.wifi, fields: {'ssid': 'Home'}));

    expect((preview.png, preview.svg), (null, null));
    expect(preview.notes.single, 'Cannot make the code: the password is empty.');
  });

  test('each style is in one group, and its label has no name of the group', () {
    expect([for (final styles in styleGroups.values) ...styles.keys], stylePresets.keys);
    expect(styleLabel('Christmas', 'christmasCandyCanes'), 'candy canes');
    expect(styleLabel('Everyday', 'ocean'), 'ocean');
  });

  test('there is a thumbnail for each preset and a sample for each shape', () {
    final shapes = renderShapeSamples(size: 64);

    expect(renderPresetThumbnails(const CodeDesign(), size: 64).keys, stylePresets.keys);
    expect(shapes.modules.keys, QrModuleShape.values);
    expect(shapes.finders.keys, QrFinderShape.values);
  });
}
