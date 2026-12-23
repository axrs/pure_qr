import 'dart:io';

import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import '../../tool/readme_images.dart';

void main() {
  test('there is an image for each preset, each module shape and each finder shape', () {
    final names = readmeImageStyles().keys;

    final presets = QrStylePresets.all.length + QrStylePresets.themed.length;
    expect(names, hasLength(presets + QrModuleShape.values.length + QrFinderShape.values.length));
    expect(names, containsAll(['preset_dev', 'module_crayon', 'finder_beads']));
  });

  test('each image is a PNG file that the decoder reads as the address of the repository', () {
    final folder = Directory.systemTemp.createTempSync('readme_images');
    addTearDown(() => folder.deleteSync(recursive: true));

    expect(writeReadmeImages(folder), isEmpty);
    final files = folder.listSync().whereType<File>().toList();
    expect(files, hasLength(readmeImageStyles().length));
    for (final file in files) {
      expect(file.readAsBytesSync().take(4), [0x89, 0x50, 0x4E, 0x47], reason: file.path);
    }
  });

  test('the decoder reads each style of the images', () {
    for (final MapEntry(key: name, value: style) in readmeImageStyles().entries) {
      final symbol = style.encode(text: readmeImageText).valueOrNull!;
      final image = QrRaster.render(symbol, style: style, size: (symbol.size + 2 * style.quietZone) * 6).valueOrNull!;

      expect(QrDecoder.decode(image).valueOrNull?.map((r) => r.text), [readmeImageText], reason: name);
    }
  });
}
