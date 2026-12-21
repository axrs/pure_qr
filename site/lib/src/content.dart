import 'package:pure_qr/pure_qr.dart';

/// How the page asks for a field.
enum FieldType {
  /// One line of text.
  text,

  /// A web address.
  url,

  /// Some lines of text.
  multiline,

  /// A number with a decimal point and a sign.
  number,

  /// A telephone number.
  phone,

  /// An email address.
  email,

  /// A date and a local time, as `2026-12-24T18:00`.
  dateTime,

  /// The security of a Wi-Fi network: one of the names of [QrWifiSecurity].
  security,

  /// A box that is on or off. The value is `true` or an empty text.
  toggle,
}

/// A field of a kind of content.
typedef FieldSpec = ({String id, String label, FieldType type});

/// The kinds of content that the page can put in a code, with their fields.
enum ContentKind {
  /// A web address.
  url('Link', [(id: 'url', label: 'Web address', type: FieldType.url)]),

  /// Any text.
  text('Text', [(id: 'text', label: 'Text', type: FieldType.multiline)]),

  /// A Wi-Fi network.
  wifi('Wi-Fi', [
    (id: 'ssid', label: 'Network name', type: FieldType.text),
    (id: 'password', label: 'Password', type: FieldType.text),
    (id: 'security', label: 'Security', type: FieldType.security),
    (id: 'hidden', label: 'Hidden network', type: FieldType.toggle),
  ]),

  /// A contact card.
  contact('Contact', [
    (id: 'name', label: 'Name', type: FieldType.text),
    (id: 'organization', label: 'Organization', type: FieldType.text),
    (id: 'title', label: 'Job title', type: FieldType.text),
    (id: 'phone', label: 'Telephone number', type: FieldType.phone),
    (id: 'email', label: 'Email address', type: FieldType.email),
    (id: 'website', label: 'Web address', type: FieldType.url),
  ]),

  /// An email.
  email('Email', [
    (id: 'to', label: 'Email address', type: FieldType.email),
    (id: 'subject', label: 'Subject', type: FieldType.text),
    (id: 'body', label: 'Message', type: FieldType.multiline),
  ]),

  /// A text message.
  sms('SMS', [
    (id: 'number', label: 'Telephone number', type: FieldType.phone),
    (id: 'message', label: 'Message', type: FieldType.multiline),
  ]),

  /// A telephone call.
  phone('Call', [(id: 'number', label: 'Telephone number', type: FieldType.phone)]),

  /// A WhatsApp chat.
  whatsapp('WhatsApp', [
    (id: 'number', label: 'Telephone number with the country code', type: FieldType.phone),
    (id: 'message', label: 'Message', type: FieldType.multiline),
  ]),

  /// A place on a map.
  location('Location', [
    (id: 'latitude', label: 'Latitude', type: FieldType.number),
    (id: 'longitude', label: 'Longitude', type: FieldType.number),
  ]),

  /// A calendar event.
  event('Event', [
    (id: 'summary', label: 'Title', type: FieldType.text),
    (id: 'start', label: 'Start', type: FieldType.dateTime),
    (id: 'end', label: 'End', type: FieldType.dateTime),
    (id: 'place', label: 'Place', type: FieldType.text),
    (id: 'details', label: 'Details', type: FieldType.multiline),
  ]);

  const ContentKind(this.label, this.fields);

  /// The name on the page.
  final String label;

  /// The fields that the user fills in.
  final List<FieldSpec> fields;
}

/// The example value of each field, so that each kind shows a code at once. The values are samples.
const exampleFields = {
  'url': 'https://github.com/axrs/pure_qr',
  'text': 'Hello from pure_qr',
  'ssid': 'Guest network',
  'password': 'correct horse battery staple',
  'security': 'wpa',
  'hidden': '',
  'name': 'Alex Example',
  'organization': 'Example Studio',
  'title': 'Designer',
  'phone': '+1 555 0100',
  'email': 'alex@example.com',
  'website': 'https://example.com',
  'to': 'hello@example.com',
  'subject': 'Hello',
  'body': 'I scanned your code.',
  'number': '+1 555 0100',
  'message': 'Hello from pure_qr',
  'latitude': '-33.8568',
  'longitude': '151.2153',
  'summary': 'Launch party',
  'start': '2027-03-05T18:00',
  'end': '2027-03-05T21:00',
  'place': 'The roof garden',
  'details': '',
};

/// Returns the text to encode for [kind], from the values of [fields], or a failure if a field is not valid.
QrResult<String> contentOf(ContentKind kind, Map<String, String> fields) {
  String field(String id) => (fields[id] ?? '').trim();
  List<String> optional(String id) => [if (field(id).isNotEmpty) field(id)];
  return switch (kind) {
    ContentKind.url => _required(field('url'), 'the web address is empty'),
    ContentKind.text => _required(fields['text'] ?? '', 'the text is empty'),
    ContentKind.wifi => QrPayload.wifi(
      ssid: field('ssid'),
      password: field('password'),
      security: QrWifiSecurity.values.asNameMap()[field('security')] ?? QrWifiSecurity.wpa,
      hidden: field('hidden') == 'true',
    ),
    ContentKind.contact => QrPayload.contact(
      name: field('name'),
      organization: field('organization'),
      title: field('title'),
      phones: optional('phone'),
      emails: optional('email'),
      url: field('website'),
    ),
    ContentKind.email => QrPayload.email(to: field('to'), subject: field('subject'), body: field('body')),
    ContentKind.sms => QrPayload.sms(number: field('number'), message: field('message')),
    ContentKind.phone => QrPayload.phone(field('number')),
    ContentKind.whatsapp => QrPayload.whatsapp(number: field('number'), message: field('message')),
    ContentKind.location => QrPayload.geo(
      latitude: double.tryParse(field('latitude')) ?? double.nan,
      longitude: double.tryParse(field('longitude')) ?? double.nan,
    ),
    ContentKind.event => _eventOf(field),
  };
}

QrResult<String> _required(String text, String problem) =>
    text.trim().isEmpty ? QrFailure(QrFailureReason.invalidOptions, problem) : QrSuccess(text);

QrResult<String> _eventOf(String Function(String id) field) {
  final start = DateTime.tryParse(field('start'));
  final end = DateTime.tryParse(field('end'));
  if (start == null || end == null) {
    return const QrFailure(QrFailureReason.invalidOptions, 'the event needs a start and an end');
  }
  return QrPayload.event(
    summary: field('summary'),
    start: start,
    end: end,
    location: field('place'),
    description: field('details'),
  );
}
