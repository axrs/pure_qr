import 'dart:typed_data';

import 'package:pure_qr/pure_qr.dart';

/// The kinds of content that the create page can put in a code.
enum ContentKind {
  /// Any text, for example a web address.
  text('Text'),

  /// The name and the password of a Wi-Fi network.
  wifi('Wi-Fi'),

  /// A telephone number to call.
  phone('Call'),

  /// A message to send to a telephone number.
  sms('SMS'),

  /// An email address.
  email('Email');

  const ContentKind(this.label);

  /// The name in the app.
  final String label;
}

/// What the user selected on the create page.
class CodeDesign {
  /// Creates a design.
  const CodeDesign({
    this.kind = ContentKind.text,
    this.text = 'https://pub.dev/packages/pure_qr',
    this.secondary = '',
    this.preset = 'classic',
  });

  /// The kind of content.
  final ContentKind kind;

  /// The main field: the text, the network name, the telephone number or the email address.
  final String text;

  /// The second field: the Wi-Fi password, the SMS message or the email subject. The other kinds do not use it.
  final String secondary;

  /// The name of a style in [QrStylePresets.all].
  final String preset;

  /// The label of the second field, or `null` if the kind has no second field.
  String? get secondaryLabel => switch (kind) {
    ContentKind.wifi => 'Password',
    ContentKind.sms => 'Message',
    ContentKind.email => 'Subject',
    ContentKind.text || ContentKind.phone => null,
  };

  /// The label of the main field.
  String get textLabel => switch (kind) {
    ContentKind.text => 'Text or web address',
    ContentKind.wifi => 'Network name',
    ContentKind.phone || ContentKind.sms => 'Telephone number',
    ContentKind.email => 'Email address',
  };

  /// The style of [preset], or the classic style if the name is not known.
  QrStyle get style => QrStylePresets.all[preset] ?? QrStylePresets.classic;

  /// The text to encode, or a failure if a field is not valid.
  QrResult<String> content() => switch (kind) {
    ContentKind.text =>
      text.isEmpty ? const QrFailure(QrFailureReason.invalidOptions, 'the text is empty') : QrSuccess(text),
    ContentKind.wifi => QrPayload.wifi(ssid: text, password: secondary),
    ContentKind.phone => QrPayload.phone(text),
    ContentKind.sms => QrPayload.sms(number: text, message: secondary),
    ContentKind.email => QrPayload.email(to: text, subject: secondary),
  };

  /// Returns a copy with the given values.
  CodeDesign copyWith({ContentKind? kind, String? text, String? secondary, String? preset}) => CodeDesign(
    kind: kind ?? this.kind,
    text: text ?? this.text,
    secondary: secondary ?? this.secondary,
    preset: preset ?? this.preset,
  );
}

/// The result of [renderDesign]: the PNG file of the code, or `null`, and the notes for the user.
typedef DesignPreview = ({Uint8List? png, List<String> notes});

/// Returns the PNG file of [design] with [size] pixels, and the problems that [QrStyleCheck] finds.
///
/// This function decodes the code several times. Call it in a background isolate, for example with `Isolate.run`.
DesignPreview renderDesign(CodeDesign design, {int size = 600}) {
  final content = design.content();
  if (content case QrFailure(:final message)) return (png: null, notes: ['Cannot make the code: $message.']);
  final symbol = encodeQR(
    text: content.valueOrNull!,
    opts: const QrOpts(ecc: ErrorCorrection.medium),
  );
  if (symbol case QrFailure(:final message)) return (png: null, notes: ['Cannot make the code: $message.']);
  final code = symbol.valueOrNull!;
  final warnings = QrStyleCheck.of(code, design.style);
  return (
    png: QrPng.render(code, style: design.style, size: size).valueOrNull,
    notes: [
      'Version ${code.version}, ${code.size} x ${code.size} modules, error correction ${code.ecc.name}.',
      if (warnings.isEmpty) 'The decoder of pure_qr reads this style with 3 and 6 pixels for each module.',
      for (final warning in warnings) 'Warning: ${warning.message}.',
    ],
  );
}
