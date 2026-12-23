import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

import 'content.dart';

/// How the modules are colored.
enum FillMode {
  /// One color.
  solid('One color'),

  /// A gradient from the top left corner to the bottom right corner.
  linear('Diagonal gradient'),

  /// A gradient from the center to the corners.
  radial('Radial gradient');

  const FillMode(this.label);

  /// The name on the page.
  final String label;
}

/// The colors of a fill: the mode, the first color and the last color.
typedef FillColors = ({FillMode mode, QrColor first, QrColor last});

/// Returns the colors of [fill]. A fill with one color per module gives black.
FillColors colorsOf(QrFill fill) => switch (fill) {
  QrSolidFill(:final color) => (mode: FillMode.solid, first: color, last: color),
  QrLinearGradient(:final stops) => (mode: FillMode.linear, first: stops.first.color, last: stops.last.color),
  QrRadialGradient(:final stops) => (mode: FillMode.radial, first: stops.first.color, last: stops.last.color),
  QrCellColors() => (mode: FillMode.solid, first: 0xFF000000, last: 0xFF000000),
};

/// Returns the fill of [colors].
QrFill fillOf(FillColors colors) => switch (colors.mode) {
  FillMode.solid => QrFill.solid(colors.first),
  FillMode.linear => QrFill.linear(
    from: (x: 0, y: 0),
    to: (x: 1, y: 1),
    stops: [(offset: 0, color: colors.first), (offset: 1, color: colors.last)],
  ),
  FillMode.radial => QrFill.radial(
    center: (x: 0.5, y: 0.5),
    radius: 0.75,
    stops: [(offset: 0, color: colors.first), (offset: 1, color: colors.last)],
  ),
};

/// The color of the background, or `null` for no background.
QrColor? backgroundOf(QrStyle style) => switch (style.background) {
  QrSolidFill(:final color) => color,
  null => null,
  final QrFill fill => colorsOf(fill).first,
};

/// Each ready-made style, by its name.
const stylePresets = {...QrStylePresets.all, ...QrStylePresets.themed};

/// The ready-made styles in groups, by the title of the group. In a group, each style has its name in [stylePresets].
const styleGroups = {
  'Everyday': QrStylePresets.all,
  'Christmas': QrStylePresets.christmas,
  'Easter': QrStylePresets.easter,
  'Halloween': QrStylePresets.halloween,
};

/// Returns the name of a style for the user, such as "candy canes" for `christmasCandyCanes` in the group "Christmas".
String styleLabel(String group, String name) {
  final prefix = group.toLowerCase();
  final short = name.startsWith(prefix) ? name.substring(prefix.length) : name;
  return short.replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}').trim();
}

/// Everything that the user selected on the page.
///
/// The style starts from a preset. Each value that is not `null` replaces the value of the preset.
class Design {
  /// Creates a design.
  const Design({
    this.kind = ContentKind.url,
    this.fields = exampleFields,
    this.preset = 'classic',
    this.shape,
    this.size,
    this.ring,
    this.center,
    this.fill,
    this.finderColor,
    this.background,
    this.transparent = false,
    this.ecc = ErrorCorrection.medium,
    this.emblem = true,
    this.logo,
    this.logoSize = 0.22,
    this.picture,
  });

  /// The kind of content.
  final ContentKind kind;

  /// The value of each field, by the identifier of the field.
  final Map<String, String> fields;

  /// The name of a style in [stylePresets].
  final String preset;

  /// The shape of the modules.
  final QrModuleShape? shape;

  /// The size of the modules, from 0.5 to 1.
  final double? size;

  /// The shape of the ring of the finder patterns.
  final QrFinderShape? ring;

  /// The shape of the center of the finder patterns.
  final QrFinderShape? center;

  /// The colors of the modules.
  final FillColors? fill;

  /// The color of the finder patterns.
  final QrColor? finderColor;

  /// The color of the background.
  final QrColor? background;

  /// If `true`, the code has no background.
  final bool transparent;

  /// The lowest error correction level. A logo can make the level higher.
  final ErrorCorrection ecc;

  /// If `true`, and if there is no [logo], the code has the picture of the preset in the middle.
  final bool emblem;

  /// The pixels of the logo, or `null` for no logo.
  final QrImage? logo;

  /// The side of the logo, as a part of the side of the code.
  final double logoSize;

  /// The pixels of the picture that shows through the code, or `null` for no picture.
  final QrImage? picture;

  /// The preset of [preset], or the classic style if the name is not known.
  QrStyle get base => stylePresets[preset] ?? QrStylePresets.classic;

  /// The shape of the modules, with the preset.
  QrModuleShape get moduleShape => shape ?? base.modules.shape;

  /// The size of the modules, with the preset.
  double get moduleSize => size ?? base.modules.size;

  /// The shape of the ring of the finder patterns, with the preset.
  QrFinderShape get finderRing => ring ?? base.finders.ring;

  /// The shape of the center of the finder patterns, with the preset.
  QrFinderShape get finderCenter => center ?? base.finders.center;

  /// The colors of the modules, with the preset.
  FillColors get moduleColors => fill ?? colorsOf(base.modules.fill);

  /// The color of the finder patterns, with the preset.
  QrColor get finderColorOrBase =>
      finderColor ?? colorsOf(base.finders.ringFill ?? base.finders.centerFill ?? base.modules.fill).first;

  /// The color of the background, with the preset. White if the preset has no background.
  QrColor get backgroundColor => background ?? backgroundOf(base) ?? 0xFFFFFFFF;

  /// The logo of the user, or the picture of the preset, or `null` if the design has none.
  QrLogo? get qrLogo => switch (logo) {
    final image? => QrLogo(image: image, size: logoSize),
    null => emblem ? base.logo : null,
  };

  /// The style of the design: the preset with the changes of the user.
  QrStyle get style {
    final base = this.base;
    final finderColor = this.finderColor;
    return QrStyle(
      modules: QrModuleStyle(
        shape: moduleShape,
        size: moduleSize,
        fill: fill == null ? base.modules.fill : fillOf(fill!),
        accentFill: fill == null ? base.modules.accentFill : null,
        detailFill: base.modules.detailFill ?? _ribbonFill,
      ),
      finders: QrFinderStyle(
        ring: finderRing,
        center: finderCenter,
        ringFill: finderColor == null ? base.finders.ringFill : QrFill.solid(finderColor),
        centerFill: finderColor == null ? base.finders.centerFill : QrFill.solid(finderColor),
        ringAccentFill: finderColor == null ? base.finders.ringAccentFill : null,
        centerAccentFill: finderColor == null ? base.finders.centerAccentFill : null,
      ),
      background: transparent ? null : (background == null ? base.background : QrFill.solid(background!)),
      quietZone: base.quietZone,
      logo: qrLogo,
      picture: picture == null ? null : QrPicture(image: picture!),
    );
  }

  /// The text of the code, or a failure if a field is not valid.
  QrResult<String> content() => contentOf(kind, fields);

  /// The code of the content. If the design has a logo, the error correction level can be higher than [ecc].
  QrResult<QrSymbol> symbol() => switch (content()) {
    QrSuccess(:final value) => style.encode(
      text: value,
      opts: QrOpts(ecc: ecc),
    ),
    QrFailure(:final reason, :final message) => QrFailure(reason, message),
  };

  /// Returns a copy with the preset [name] and with none of the changes to the style.
  Design withPreset(String name) =>
      Design(kind: kind, fields: fields, preset: name, ecc: ecc, logo: logo, logoSize: logoSize, picture: picture);

  /// Returns a copy with the given values. To remove the logo or the picture, use [withoutLogo] or [withoutPicture].
  Design copyWith({
    ContentKind? kind,
    Map<String, String>? fields,
    QrModuleShape? shape,
    double? size,
    QrFinderShape? ring,
    QrFinderShape? center,
    FillColors? fill,
    QrColor? finderColor,
    QrColor? background,
    bool? transparent,
    ErrorCorrection? ecc,
    bool? emblem,
    QrImage? logo,
    double? logoSize,
    QrImage? picture,
  }) => Design(
    kind: kind ?? this.kind,
    fields: fields ?? this.fields,
    preset: preset,
    shape: shape ?? this.shape,
    size: size ?? this.size,
    ring: ring ?? this.ring,
    center: center ?? this.center,
    fill: fill ?? this.fill,
    finderColor: finderColor ?? this.finderColor,
    background: background ?? this.background,
    transparent: transparent ?? this.transparent,
    ecc: ecc ?? this.ecc,
    emblem: emblem ?? this.emblem,
    logo: logo ?? this.logo,
    logoSize: logoSize ?? this.logoSize,
    picture: picture ?? this.picture,
  );

  /// Returns a copy with no logo.
  Design withoutLogo() => _with(logo: null, picture: picture);

  /// Returns a copy with no picture.
  Design withoutPicture() => _with(logo: logo, picture: null);

  Design _with({required QrImage? logo, required QrImage? picture}) => Design(
    kind: kind,
    fields: fields,
    preset: preset,
    shape: shape,
    size: size,
    ring: ring,
    center: center,
    fill: fill,
    finderColor: finderColor,
    background: background,
    transparent: transparent,
    ecc: ecc,
    emblem: emblem,
    logo: logo,
    logoSize: logoSize,
    picture: picture,
  );
}

/// The result of [render]: the SVG text of the code, or a problem, the text and the facts of the code, and its error
/// correction level.
typedef Rendered = ({String? svg, String? problem, String? text, String? facts, ErrorCorrection? ecc});

/// Returns the SVG text of [design], with [size] pixels.
Rendered render(Design design, {double size = 512}) {
  final symbol = design.symbol();
  if (symbol case QrFailure(:final message)) {
    return (svg: null, problem: _sentence(message), text: null, facts: null, ecc: null);
  }
  final code = symbol.valueOrNull!;
  return switch (QrSvg.render(code, style: design.style, size: size)) {
    QrSuccess(:final value) => (
      svg: value,
      problem: null,
      text: design.content().valueOrNull,
      facts: 'Version ${code.version} · ${code.size} × ${code.size} modules · error correction ${_levelOf(code.ecc)}',
      ecc: code.ecc,
    ),
    QrFailure(:final message) => (svg: null, problem: _sentence(message), text: null, facts: null, ecc: null),
  };
}

/// Returns the PNG file of [design], with [size] pixels, or `null` if the design has a problem.
Uint8List? renderPng(Design design, int size) => switch (design.symbol()) {
  QrSuccess(:final value) => QrPng.render(value, style: design.style, size: size).valueOrNull,
  QrFailure() => null,
};

/// Returns the warnings of [QrStyleCheck] for [design], as sentences. The list is empty if the decoder reads the code.
List<String> checkDesign(Design design) => switch (design.symbol()) {
  QrSuccess(:final value) => [for (final warning in QrStyleCheck.of(value, design.style)) _sentence(warning.message)],
  QrFailure() => const [],
};

/// Returns the SVG text of the content of [design] in each preset, by the name of the preset.
Map<String, String> presetPreviews(Design design, {double size = 120}) {
  final text = design.content().valueOrNull;
  if (text == null) return const {};
  final opts = QrOpts(ecc: design.ecc);
  final plain = encodeQR(text: text, opts: opts).valueOrNull;
  return {
    for (final MapEntry(:key, value: style) in stylePresets.entries)
      if (style.logo == null ? plain : style.encode(text: text, opts: opts).valueOrNull case final symbol?)
        key: ?QrSvg.render(symbol, style: style, size: size).valueOrNull,
  };
}

/// The paint of the ribbons of the presents, if the preset has none.
const _ribbonFill = QrFill.solid(0xFFF2B632);

String _levelOf(ErrorCorrection ecc) => switch (ecc) {
  ErrorCorrection.low => 'L (7%)',
  ErrorCorrection.medium => 'M (15%)',
  ErrorCorrection.quartile => 'Q (25%)',
  ErrorCorrection.high => 'H (30%)',
};

String _sentence(String message) => message.isEmpty ? message : '${message[0].toUpperCase()}${message.substring(1)}.';

/// Returns [color] as a CSS color, `#rrggbb`.
String cssOf(QrColor color) => '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Returns the color of the CSS color [css], `#rrggbb`, or `null` if it is not one.
QrColor? colorOf(String css) {
  if (css.length != 7 || !css.startsWith('#')) return null;
  final value = int.tryParse(css.substring(1), radix: 16);
  return value == null ? null : 0xFF000000 | value;
}
