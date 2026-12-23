/// Draws the images of the styles in the README: one PNG file for each preset, each module shape and each finder
/// shape. Each image is a code of the address of the repository.
///
/// Run `task images`, or `dart run tool/readme_images.dart [folder]` at the root. The default folder is `doc/images`.
library;

import 'dart:io';

import 'package:pure_qr/pure_qr.dart';

/// The text of each image.
const readmeImageText = 'https://github.com/axrs/pure_qr';

/// The pixels for each module of an image. The README shows the images at half of their size, for sharp screens.
const _pixelsPerModule = 6;

/// Returns the style of each image, by the name of its file without the extension.
Map<String, QrStyle> readmeImageStyles() => {
  for (final MapEntry(:key, :value) in {...QrStylePresets.all, ...QrStylePresets.themed}.entries) 'preset_$key': value,
  for (final shape in QrModuleShape.values)
    'module_${shape.name}': QrStyle(
      modules: QrModuleStyle(shape: shape, accentFill: const .solid(0xFF6B7280), detailFill: const .solid(0xFFFFFFFF)),
    ),
  for (final shape in QrFinderShape.values)
    'finder_${shape.name}': QrStyle(
      modules: const QrModuleStyle(fill: .solid(0xFF9AA0A6)),
      finders: QrFinderStyle(
        ring: shape,
        center: shape,
        ringFill: const .solid(0xFF000000),
        ringAccentFill: const .solid(0xFF6B7280),
        centerAccentFill: const .solid(0xFF6B7280),
      ),
    ),
};

/// Writes the PNG file of each style in [folder]. Returns the problems, or an empty list if there is none.
List<String> writeReadmeImages(Directory folder) {
  folder.createSync(recursive: true);
  final problems = <String>[];
  for (final MapEntry(key: name, value: style) in readmeImageStyles().entries) {
    final symbol = style.encode(text: readmeImageText).valueOrNull;
    if (symbol == null) {
      problems.add('$name: cannot encode $readmeImageText');
      continue;
    }
    final size = (symbol.size + 2 * style.quietZone) * _pixelsPerModule;
    switch (QrPng.render(symbol, style: style, size: size)) {
      case QrSuccess(:final value):
        File('${folder.path}/$name.png').writeAsBytesSync(value);
      case QrFailure(:final message):
        problems.add('$name: $message');
    }
  }
  return problems;
}

void main(List<String> arguments) {
  final folder = Directory(arguments.isEmpty ? 'doc/images' : arguments.first);
  final problems = writeReadmeImages(folder);
  for (final problem in problems) {
    stderr.writeln(problem);
  }
  if (problems.isNotEmpty) exitCode = 1;
}
