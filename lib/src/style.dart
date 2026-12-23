import 'package:pure_qr/src/drawing.dart';
import 'package:pure_qr/src/emblem.dart';
import 'package:pure_qr/src/encode_qr.dart';
import 'package:pure_qr/src/finder_shapes.dart';
import 'package:pure_qr/src/logo.dart';
import 'package:pure_qr/src/module_cells.dart';
import 'package:pure_qr/src/module_shapes.dart';
import 'package:pure_qr/src/opts.dart';
import 'package:pure_qr/src/picture.dart';
import 'package:pure_qr/src/result.dart';
import 'package:pure_qr/src/shapes.dart';
import 'package:pure_qr/src/symbol.dart';
import 'package:pure_qr/src/themed_shapes.dart';

/// The look of the dark modules that are not in a finder pattern.
final class QrModuleStyle {
  /// Creates the look of the modules.
  const QrModuleStyle({
    this.shape = .square,
    this.size = 1,
    this.fill = const QrFill.solid(0xFF000000),
    this.accentFill,
    this.detailFill,
  });

  /// The shape of each module.
  final QrModuleShape shape;

  /// The size of the shape, as a part of the module, from 0.3 to 1.
  ///
  /// A scanner reads the center of each module. A small size makes the code lighter, but harder to read from far away.
  final double size;

  /// The paint of the modules.
  final QrFill fill;

  /// The second paint of a shape with two colors, or `null` for [fill]. [QrModuleShape.morse] and
  /// [QrModuleShape.gifts] use it. It must be dark, as [fill].
  final QrFill? accentFill;

  /// The paint of the ribbons of [QrModuleShape.gifts], or `null` for no ribbons. It can be light, because a ribbon is
  /// not on the center of a module.
  final QrFill? detailFill;
}

/// The look of the three finder patterns.
final class QrFinderStyle {
  /// Creates the look of the finder patterns.
  const QrFinderStyle({
    this.ring = .square,
    this.center = .square,
    this.ringFill,
    this.centerFill,
    this.ringAccentFill,
    this.centerAccentFill,
  });

  /// The shape of the dark ring of 7 modules.
  final QrFinderShape ring;

  /// The shape of the dark center of 3 modules.
  final QrFinderShape center;

  /// The paint of the ring, or `null` for the paint of the modules.
  final QrFill? ringFill;

  /// The paint of the center, or `null` for the paint of the ring.
  final QrFill? centerFill;

  /// The second paint of a ring with two colors, or `null` for the paint of the ring. [QrFinderShape.telegraph] and
  /// [QrFinderShape.wreath] use it. It must be dark.
  final QrFill? ringAccentFill;

  /// The second paint of a center with two colors, or `null` for the paint of the center. It must be dark.
  final QrFill? centerAccentFill;
}

/// The look of a styled code.
///
/// Use [draw] to get a [QrDrawing], and `QrSvg` to get SVG text. The finder patterns keep their proportions and every
/// module keeps a dark or light center, so that scanners can read the code.
final class QrStyle {
  /// Creates a style. The default is black squares on white, with a quiet zone of 4 modules.
  const QrStyle({
    this.modules = const QrModuleStyle(),
    this.finders = const QrFinderStyle(),
    this.background = const QrFill.solid(0xFFFFFFFF),
    this.quietZone = 4,
    this.logo,
    this.picture,
  });

  /// The look of the modules that are not in a finder pattern.
  final QrModuleStyle modules;

  /// The look of the finder patterns.
  final QrFinderStyle finders;

  /// The paint under the code and its quiet zone, or `null` for a transparent background.
  final QrFill? background;

  /// The width of the light area around the code, in modules. The QR standard asks for 4.
  final int quietZone;

  /// The logo in the middle of the code, or `null` for no logo.
  final QrLogo? logo;

  /// The picture that shows through the modules, or `null` for no picture. A picture replaces the fill of the modules.
  final QrPicture? picture;

  /// Returns a description of the first value that is not valid, or `null` if all the values are valid.
  String? get problem {
    final size = modules.size;
    if (!(size >= _minModuleSize && size <= 1)) return 'the module size is $size, but it must be $_minModuleSize to 1';
    if (quietZone < 0) return 'quietZone is $quietZone, but it must not be negative';
    return logo?.problem ?? picture?.problem;
  }

  /// Returns the drawing of [symbol] in this style.
  ///
  /// The result is a [QrFailure] with [QrFailureReason.invalidOptions] if a value of the style is not permitted, or
  /// with [QrFailureReason.logoTooLarge] if the error correction of [symbol] cannot repair the modules under the logo.
  QrResult<QrDrawing> draw(QrSymbol symbol) {
    if (problem case final problem?) return QrFailure(.invalidOptions, problem);
    if (logo?.whyNotIn(symbol) case final reason?) return QrFailure(.logoTooLarge, reason);
    final offset = quietZone.toDouble();
    final layers = [
      ..._moduleLayers(symbol, offset),
      ..._finderLayers(symbol, offset, ring: true),
      ..._finderLayers(symbol, offset, ring: false),
      ..._emblemLayers(symbol, offset),
    ];
    return QrSuccess(
      QrDrawing(
        size: symbol.size + 2 * offset,
        background: background,
        layers: [...layers.where((l) => !l.path.isEmpty)],
        logo: _logoLayer(symbol, offset),
      ),
    );
  }

  /// Returns a symbol of [text] for this style.
  ///
  /// If the style has a logo, the error correction level can be higher than the level of [opts], and the code can be
  /// larger, so that the code holds the logo. See [QrLogo.encode]. If not, the result is the result of [encodeQR].
  QrResult<QrSymbol> encode({required String text, QrOpts opts = const QrOpts()}) =>
      logo?.encode(text: text, opts: opts) ?? encodeQR(text: text, opts: opts);

  /// Returns the layers of the modules, from the bottom to the top. A picture replaces each fill of the modules.
  List<QrLayer> _moduleLayers(QrSymbol symbol, double offset) {
    final dark = _pictureFill(symbol, offset, dark: true);
    final fill = dark ?? modules.fill;
    final parts = _moduleParts(symbol, offset);
    return [
      if (_pictureFill(symbol, offset, dark: false) case final light?)
        QrLayer(fill: light, path: _lightModulesPath(symbol, offset)),
      QrLayer(fill: fill, path: parts.main.build()),
      QrLayer(fill: dark ?? modules.accentFill ?? fill, path: parts.accent.build()),
      if (modules.detailFill case final detail? when dark == null) QrLayer(fill: detail, path: parts.detail.build()),
    ];
  }

  /// Returns the layers of the rings, or of the centers, of the finder patterns.
  List<QrLayer> _finderLayers(QrSymbol symbol, double offset, {required bool ring}) {
    final ringFill = finders.ringFill ?? modules.fill;
    final fill = ring ? ringFill : (finders.centerFill ?? ringFill);
    final parts = _finderParts(symbol, offset, ring: ring);
    return [
      QrLayer(fill: fill, path: parts.main.build()),
      QrLayer(fill: (ring ? finders.ringAccentFill : finders.centerAccentFill) ?? fill, path: parts.accent.build()),
    ];
  }

  List<QrLayer> _emblemLayers(QrSymbol symbol, double offset) {
    final (emblem, area) = (logo?.emblem, _logoSquare(symbol, offset));
    if (emblem == null || area == null) return const [];
    return emblemLayers(emblem, area);
  }

  /// Returns a fill with the dark or the light color of the picture for each module, or `null` if the style has no
  /// picture.
  QrFill? _pictureFill(QrSymbol symbol, double offset, {required bool dark}) {
    final picture = this.picture;
    if (picture == null) return null;
    final side = symbol.size + 2 * offset;
    return QrFill.cells(
      origin: (x: offset / side, y: offset / side),
      cell: 1 / side,
      columns: symbol.size,
      colors: picture.colorsFor(symbol, dark: dark),
    );
  }

  /// Returns a square for each module that is not in a finder pattern and is not under the logo.
  QrPath _lightModulesPath(QrSymbol symbol, double offset) {
    final builder = PathBuilder();
    final cells = ModuleCells(symbol, logo: logo);
    for (var y = 0; y < symbol.size; y++) {
      for (var x = 0; x < symbol.size; x++) {
        if (cells.isFree(x, y)) builder.rect(x: x + offset, y: y + offset, width: 1, height: 1);
      }
    }
    return builder.build();
  }

  /// Returns the square of the logo in the drawing, or `null` if the style has no logo.
  ({double x, double y, double side})? _logoSquare(QrSymbol symbol, double offset) {
    final logo = this.logo;
    if (logo == null) return null;
    final side = logo.size * symbol.size;
    final start = offset + (symbol.size - side) / 2;
    return (x: start, y: start, side: side);
  }

  /// Returns the layer of a logo of pixels or of an address. An emblem is in the layers of the drawing.
  QrLogoLayer? _logoLayer(QrSymbol symbol, double offset) {
    final (logo, area) = (this.logo, _logoSquare(symbol, offset));
    if (logo == null || area == null || logo.emblem != null) return null;
    return QrLogoLayer(logo: logo, x: area.x, y: area.y, side: area.side);
  }

  ShapeParts _moduleParts(QrSymbol symbol, double offset) {
    final parts = newShapeParts();
    moduleDrawers[modules.shape]?.call(
      parts,
      .new(symbol, logo: logo),
      offset: offset,
      size: modules.size,
    );
    return parts;
  }

  ShapeParts _finderParts(QrSymbol symbol, double offset, {required bool ring}) {
    final parts = newShapeParts();
    final last = symbol.size - 7.0;
    final drawers = finderDrawers[ring ? finders.ring : finders.center];
    final draw = ring ? drawers?.ring : drawers?.center;
    for (final (x, y) in [(0.0, 0.0), (last, 0.0), (0.0, last)]) {
      draw?.call(parts, cx: x + offset + 3.5, cy: y + offset + 3.5);
    }
    return parts;
  }
}

const _minModuleSize = 0.3;
