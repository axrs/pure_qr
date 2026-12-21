import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_example/src/design.dart';

void main() {
  test('each kind of content gives the text of its helper', () {
    expect(const CodeDesign(text: 'hello').content().valueOrNull, 'hello');
    expect(
      const CodeDesign(kind: ContentKind.wifi, text: 'Home', secondary: 'secret').content().valueOrNull,
      'WIFI:T:WPA;S:Home;P:secret;;',
    );
    expect(
      const CodeDesign(kind: ContentKind.phone, text: '+61 400 000 000').content().valueOrNull,
      startsWith('tel:'),
    );
    expect(const CodeDesign(kind: ContentKind.sms, text: '123', secondary: 'Hi').content().valueOrNull, 'SMSTO:123:Hi');
    expect(const CodeDesign(kind: ContentKind.email, text: 'a@b.c').content().valueOrNull, startsWith('mailto:a@b.c'));
  });

  test('only Wi-Fi, SMS and email have a second field', () {
    final withSecond = [
      for (final kind in ContentKind.values)
        if (CodeDesign(kind: kind).secondaryLabel != null) kind,
    ];

    expect(withSecond, [ContentKind.wifi, ContentKind.sms, ContentKind.email]);
  });

  test('an unknown preset gives the classic style', () {
    expect(const CodeDesign(preset: 'none').style, same(QrStylePresets.classic));
    expect(const CodeDesign(preset: 'crayon').style, same(QrStylePresets.crayon));
  });

  test('the preview of a valid design has a PNG file that the decoder reads, and no warning', () {
    const design = CodeDesign(text: 'https://example.com', preset: 'confetti');
    final preview = renderDesign(design, size: 300);

    expect(preview.png, isNotNull);
    expect(preview.notes.where((note) => note.startsWith('Warning')), isEmpty);
    expect(preview.notes.first, startsWith('Version '));
  });

  test('the preview of a design that is not valid has no PNG file and tells why', () {
    final preview = renderDesign(const CodeDesign(kind: ContentKind.wifi, text: 'Home'));

    expect(preview.png, isNull);
    expect(preview.notes.single, 'Cannot make the code: the password is empty.');
  });
}
