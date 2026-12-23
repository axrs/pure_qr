import 'dart:isolate';
import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

import 'samples.dart';

/// How the page asks for a field.
enum FieldType {
  /// One line of text.
  text,

  /// Some lines of text.
  multiline,

  /// A number with a decimal point and a sign.
  number,

  /// A telephone number.
  phone,

  /// An email address.
  email,

  /// A date and a time, as 2026-12-24 18:00.
  dateTime,
}

/// A field of a kind of content: an identifier, a label and the type of input.
typedef FieldSpec = ({String id, String label, FieldType type});

/// The kinds of content that the create page can put in a code, with their fields.
enum ContentKind {
  /// Any text, for example a web address.
  text('Text', [(id: 'text', label: 'Text or web address', type: FieldType.multiline)]),

  /// The name and the password of a Wi-Fi network.
  wifi('Wi-Fi', [
    (id: 'ssid', label: 'Network name', type: FieldType.text),
    (id: 'password', label: 'Password', type: FieldType.text),
  ]),

  /// A telephone number to call.
  phone('Call', [(id: 'number', label: 'Telephone number', type: FieldType.phone)]),

  /// A message to send to a telephone number.
  sms('SMS', [
    (id: 'number', label: 'Telephone number', type: FieldType.phone),
    (id: 'message', label: 'Message', type: FieldType.multiline),
  ]),

  /// An email address, with a subject and a body.
  email('Email', [
    (id: 'to', label: 'Email address', type: FieldType.email),
    (id: 'subject', label: 'Subject', type: FieldType.text),
    (id: 'body', label: 'Body', type: FieldType.multiline),
  ]),

  /// A WhatsApp chat.
  whatsapp('WhatsApp', [
    (id: 'number', label: 'Telephone number', type: FieldType.phone),
    (id: 'message', label: 'Message', type: FieldType.multiline),
  ]),

  /// A place on a map.
  location('Location', [
    (id: 'latitude', label: 'Latitude', type: FieldType.number),
    (id: 'longitude', label: 'Longitude', type: FieldType.number),
  ]),

  /// A contact card.
  contact('Contact', [
    (id: 'name', label: 'Name', type: FieldType.text),
    (id: 'organization', label: 'Organization', type: FieldType.text),
    (id: 'phone', label: 'Telephone number', type: FieldType.phone),
    (id: 'email', label: 'Email address', type: FieldType.email),
    (id: 'url', label: 'Web address', type: FieldType.text),
  ]),

  /// A calendar event.
  event('Event', [
    (id: 'summary', label: 'Title', type: FieldType.text),
    (id: 'start', label: 'Start (2026-12-24 18:00)', type: FieldType.dateTime),
    (id: 'end', label: 'End (2026-12-24 21:00)', type: FieldType.dateTime),
    (id: 'location', label: 'Place', type: FieldType.text),
  ]);

  const ContentKind(this.label, this.fields);

  /// The name in the app.
  final String label;

  /// The fields that the user fills in.
  final List<FieldSpec> fields;
}

/// The example values of the fields, so that each kind shows a code at once.
const exampleFields = {
  'text': 'https://pub.dev/packages/pure_qr',
  'ssid': 'Home network',
  'password': 'correct horse battery staple',
  'number': '+61 400 000 000',
  'message': 'Hello from pure_qr',
  'to': 'hello@example.com',
  'subject': 'A styled code',
  'latitude': '-33.8568',
  'longitude': '151.2153',
  'name': 'Alex Example',
  'organization': 'Example Pty Ltd',
  'phone': '+61 400 000 000',
  'email': 'alex@example.com',
  'url': 'https://example.com',
  'summary': 'Launch party',
  'start': '2026-12-24 18:00',
  'end': '2026-12-24 21:00',
  'location': 'Sydney',
};

/// The text that is encoded for [kind], from the values of [fields], or a failure if a field is not valid.
QrResult<String> contentOf(ContentKind kind, Map<String, String> fields) {
  String field(String id) => (fields[id] ?? '').trim();
  return switch (kind) {
    ContentKind.text =>
      field('text').isEmpty
          ? const QrFailure(QrFailureReason.invalidOptions, 'the text is empty')
          : QrSuccess(field('text')),
    ContentKind.wifi => QrPayload.wifi(ssid: field('ssid'), password: field('password')),
    ContentKind.phone => QrPayload.phone(field('number')),
    ContentKind.sms => QrPayload.sms(number: field('number'), message: field('message')),
    ContentKind.email => QrPayload.email(to: field('to'), subject: field('subject'), body: field('body')),
    ContentKind.whatsapp => QrPayload.whatsapp(number: field('number'), message: field('message')),
    ContentKind.location => QrPayload.geo(
      latitude: double.tryParse(field('latitude')) ?? double.nan,
      longitude: double.tryParse(field('longitude')) ?? double.nan,
    ),
    ContentKind.contact => QrPayload.contact(
      name: field('name'),
      organization: field('organization'),
      phones: [if (field('phone').isNotEmpty) field('phone')],
      emails: [if (field('email').isNotEmpty) field('email')],
      url: field('url'),
    ),
    ContentKind.event => _eventOf(field),
  };
}

QrResult<String> _eventOf(String Function(String id) field) {
  final start = DateTime.tryParse(field('start').replaceFirst(' ', 'T'));
  final end = DateTime.tryParse(field('end').replaceFirst(' ', 'T'));
  if (start == null || end == null) {
    return const QrFailure(QrFailureReason.invalidOptions, 'write the times as 2026-12-24 18:00');
  }
  return QrPayload.event(summary: field('summary'), start: start, end: end, location: field('location'));
}

/// The colors that the page offers for the modules. Each one has a contrast ratio of at least 4.5 with white.
const moduleColors = [0xFF000000, 0xFF0B2545, 0xFF1A237E, 0xFF4A148C, 0xFF880E4F, 0xFFB71C1C, 0xFF1B5E20, 0xFF004D40];

/// The colors that the page offers for the background.
const backgroundColors = [0xFFFFFFFF, 0xFFFFF8E7, 0xFFE3F2FD, 0xFFE8F5E9, 0xFFFCE4EC, 0xFFF3E5F5];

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

/// The changes that the user made to a preset. A `null` value keeps the value of the preset.
class StyleChanges {
  /// Creates the changes.
  const StyleChanges({this.shape, this.size, this.ring, this.center, this.color, this.background});

  /// The shape of the modules.
  final QrModuleShape? shape;

  /// The size of the modules, from 0.5 to 1.
  final double? size;

  /// The shape of the ring of the finder patterns.
  final QrFinderShape? ring;

  /// The shape of the center of the finder patterns.
  final QrFinderShape? center;

  /// The color of the modules and the finder patterns.
  final QrColor? color;

  /// The color of the background.
  final QrColor? background;

  /// Returns [preset] with these changes.
  QrStyle applyTo(QrStyle preset) {
    final color = this.color;
    return QrStyle(
      modules: QrModuleStyle(
        shape: shape ?? preset.modules.shape,
        size: size ?? preset.modules.size,
        fill: color == null ? preset.modules.fill : QrFill.solid(color),
        accentFill: color == null ? preset.modules.accentFill : null,
        detailFill: preset.modules.detailFill ?? const QrFill.solid(0xFFF2B632),
      ),
      finders: QrFinderStyle(
        ring: ring ?? preset.finders.ring,
        center: center ?? preset.finders.center,
        ringFill: color == null ? preset.finders.ringFill : null,
        centerFill: color == null ? preset.finders.centerFill : null,
        ringAccentFill: color == null ? preset.finders.ringAccentFill : null,
        centerAccentFill: color == null ? preset.finders.centerAccentFill : null,
      ),
      background: background == null ? preset.background : QrFill.solid(background!),
      quietZone: preset.quietZone,
      logo: preset.logo,
    );
  }
}

/// What the user selected on the create page.
class CodeDesign {
  /// Creates a design.
  const CodeDesign({
    this.kind = ContentKind.text,
    this.fields = exampleFields,
    this.preset = 'classic',
    this.changes = const StyleChanges(),
    this.ecc = ErrorCorrection.medium,
    this.withLogo = false,
    this.withPicture = false,
  });

  /// The kind of content.
  final ContentKind kind;

  /// The value of each field, by the identifier of the field.
  final Map<String, String> fields;

  /// The name of a style in [stylePresets].
  final String preset;

  /// The changes to the preset.
  final StyleChanges changes;

  /// The lowest error correction level. A logo can make the level higher.
  final ErrorCorrection ecc;

  /// Whether the code has the sample logo in the middle, in place of the picture of the preset.
  final bool withLogo;

  /// Whether the sample picture shows through the code.
  final bool withPicture;

  /// The text to encode, or a failure if a field is not valid.
  QrResult<String> content() => contentOf(kind, fields);

  /// The preset with the changes, the logo and the picture.
  QrStyle get style {
    final base = changes.applyTo(stylePresets[preset] ?? QrStylePresets.classic);
    return QrStyle(
      modules: base.modules,
      finders: base.finders,
      background: base.background,
      quietZone: base.quietZone,
      logo: withLogo ? sampleLogo : base.logo,
      picture: withPicture ? samplePicture : null,
    );
  }

  /// The code of [content], with an error correction level that holds the logo.
  QrResult<QrSymbol> symbol() => switch (content()) {
    QrSuccess(:final value) => style.encode(
      text: value,
      opts: QrOpts(ecc: ecc),
    ),
    QrFailure(:final reason, :final message) => QrFailure(reason, message),
  };

  /// Returns a copy with the given values.
  CodeDesign copyWith({
    ContentKind? kind,
    Map<String, String>? fields,
    String? preset,
    StyleChanges? changes,
    ErrorCorrection? ecc,
    bool? withLogo,
    bool? withPicture,
  }) => CodeDesign(
    kind: kind ?? this.kind,
    fields: fields ?? this.fields,
    preset: preset ?? this.preset,
    changes: changes ?? this.changes,
    ecc: ecc ?? this.ecc,
    withLogo: withLogo ?? this.withLogo,
    withPicture: withPicture ?? this.withPicture,
  );
}

/// The result of [renderDesign]: the files of the code, or `null`, and the notes for the user.
typedef DesignPreview = ({Uint8List? png, String? svg, String? content, List<String> notes});

/// Returns the PNG file and the SVG text of [design] with [size] pixels, and the problems that [QrStyleCheck] finds.
///
/// This function decodes the code several times. Call it in a background isolate, for example with `Isolate.run`.
DesignPreview renderDesign(CodeDesign design, {int size = 600}) {
  final result = design.symbol();
  if (result case QrFailure(:final message)) {
    return (png: null, svg: null, content: null, notes: ['Cannot make the code: $message.']);
  }
  final code = result.valueOrNull!;
  final style = design.style;
  final warnings = QrStyleCheck.of(code, style);
  return (
    png: QrPng.render(code, style: style, size: size).valueOrNull,
    svg: QrSvg.render(code, style: style, size: size.toDouble()).valueOrNull,
    content: design.content().valueOrNull,
    notes: [
      'Version ${code.version}, ${code.size} x ${code.size} modules, error correction ${code.ecc.name}.',
      if (warnings.isEmpty) 'The decoder of pure_qr reads this style with 3 and 6 pixels for each module.',
      for (final warning in warnings) 'Warning: ${warning.message}.',
    ],
  );
}

/// Runs [renderDesign] in a background isolate.
///
/// This function is at the top level, so that the closure keeps only [design]. A closure in a widget can also keep
/// the widget, which an isolate cannot receive.
Future<DesignPreview> renderDesignInBackground(CodeDesign design) => Isolate.run(() => renderDesign(design));

/// Runs [renderPresetThumbnails] in a background isolate.
Future<Map<String, Uint8List>> renderThumbnailsInBackground(CodeDesign design) =>
    Isolate.run(() => renderPresetThumbnails(design));

/// Returns a small PNG file of the code of [design] in each preset, by the name of the preset.
///
/// The thumbnails have no check, so they are fast. Call this function in a background isolate.
Map<String, Uint8List> renderPresetThumbnails(CodeDesign design, {int size = 160}) {
  final designs = {
    for (final name in stylePresets.keys) name: design.copyWith(preset: name, changes: const StyleChanges()),
  };
  return {
    for (final MapEntry(key: name, value: design) in designs.entries)
      if (design.symbol().valueOrNull case final code?)
        name: ?QrPng.render(code, style: design.style, size: size).valueOrNull,
  };
}
