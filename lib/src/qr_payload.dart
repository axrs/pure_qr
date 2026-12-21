import 'package:pure_qr/src/result.dart';

/// The security of a Wi-Fi network in [QrPayload.wifi].
enum QrWifiSecurity {
  /// The network has no password.
  none('nopass'),

  /// WEP. Use it only for old networks.
  wep('WEP'),

  /// WPA or WPA2 with a password. Most phones also use this value for WPA3 networks.
  wpa('WPA'),

  /// WPA3 only.
  wpa3('SAE');

  const QrWifiSecurity(this.code);

  /// The value of the field `T` in the text of the code.
  final String code;
}

/// Makes the text of a code that a phone reads as a Wi-Fi network, a message, a contact or an event.
///
/// Give the text to `encodeQR`. Each function returns a [QrFailure] with [QrFailureReason.invalidOptions] if a value
/// that it must have is empty or not permitted.
abstract final class QrPayload {
  /// Returns the text of a code that connects a phone to the Wi-Fi network [ssid].
  ///
  /// The [password] is necessary unless [security] is [QrWifiSecurity.none]. Set [hidden] if the network does not send
  /// its name.
  static QrResult<String> wifi({
    required String ssid,
    String password = '',
    QrWifiSecurity security = .wpa,
    bool hidden = false,
  }) {
    if (ssid.isEmpty) return const QrFailure(.invalidOptions, 'the ssid is empty');
    if (security != .none && password.isEmpty) return const QrFailure(.invalidOptions, 'the password is empty');
    final key = security == .none ? '' : 'P:${_escapeWifi(password)};';
    return QrSuccess('WIFI:T:${security.code};S:${_escapeWifi(ssid)};$key${hidden ? 'H:true;' : ''};');
  }

  /// Returns the text of a code that opens a text message to [number], with the text [message].
  static QrResult<String> sms({required String number, String message = ''}) {
    if (_digitsOf(number).isEmpty) return const QrFailure(.invalidOptions, 'the number has no digits');
    return QrSuccess('SMSTO:${_compact(number)}:$message');
  }

  /// Returns the text of a code that calls [number].
  static QrResult<String> phone(String number) {
    if (_digitsOf(number).isEmpty) return const QrFailure(.invalidOptions, 'the number has no digits');
    return QrSuccess('tel:${_compact(number)}');
  }

  /// Returns the text of a code that opens an email to [to], with the [subject] and the [body].
  static QrResult<String> email({required String to, String subject = '', String body = ''}) {
    if (!to.contains('@')) return QrFailure(.invalidOptions, 'the address "$to" has no @');
    final query = [
      if (subject.isNotEmpty) 'subject=${Uri.encodeComponent(subject)}',
      if (body.isNotEmpty) 'body=${Uri.encodeComponent(body)}',
    ];
    return QrSuccess('mailto:${to.trim()}${query.isEmpty ? '' : '?${query.join('&')}'}');
  }

  /// Returns the text of a code that opens a WhatsApp chat with [number], with the text [message].
  ///
  /// The [number] must have the country code. The function uses only its digits.
  static QrResult<String> whatsapp({required String number, String message = ''}) {
    final digits = _digitsOf(number);
    if (digits.isEmpty) return const QrFailure(.invalidOptions, 'the number has no digits');
    return QrSuccess('https://wa.me/$digits${message.isEmpty ? '' : '?text=${Uri.encodeComponent(message)}'}');
  }

  /// Returns the text of a code that opens a map at the [latitude] and the [longitude], in degrees.
  static QrResult<String> geo({required double latitude, required double longitude}) {
    if (!(latitude.abs() <= 90)) return QrFailure(.invalidOptions, 'latitude is $latitude, but it must be -90 to 90');
    if (!(longitude.abs() <= 180)) {
      return QrFailure(.invalidOptions, 'longitude is $longitude, but it must be -180 to 180');
    }
    return QrSuccess('geo:${_degrees(latitude)},${_degrees(longitude)}');
  }

  /// Returns the text of a code that adds a contact, as a vCard 3.0.
  ///
  /// The [name] is the full name that the phone shows. It must not be empty.
  static QrResult<String> contact({
    required String name,
    String organization = '',
    String title = '',
    List<String> phones = const [],
    List<String> emails = const [],
    String url = '',
    String address = '',
    String note = '',
  }) {
    if (name.trim().isEmpty) return const QrFailure(.invalidOptions, 'the name is empty');
    final lines = [
      'BEGIN:VCARD',
      'VERSION:3.0',
      'FN:${_escapeText(name)}',
      'N:${_escapeText(name)};;;;',
      if (organization.isNotEmpty) 'ORG:${_escapeText(organization)}',
      if (title.isNotEmpty) 'TITLE:${_escapeText(title)}',
      for (final phone in phones) 'TEL:${_compact(phone)}',
      for (final email in emails) 'EMAIL:${email.trim()}',
      if (url.isNotEmpty) 'URL:${_escapeText(url)}',
      if (address.isNotEmpty) 'ADR:;;${_escapeText(address)};;;;',
      if (note.isNotEmpty) 'NOTE:${_escapeText(note)}',
      'END:VCARD',
    ];
    return QrSuccess(lines.join('\r\n'));
  }

  /// Returns the text of a code that adds an event to a calendar, as an iCalendar event.
  ///
  /// The [end] must not be before the [start]. If [allDay] is `true`, the event uses only the dates of [start] and
  /// [end], and [end] is the last day of the event. If not, the times are written in UTC.
  static QrResult<String> event({
    required String summary,
    required DateTime start,
    required DateTime end,
    bool allDay = false,
    String location = '',
    String description = '',
  }) {
    if (summary.trim().isEmpty) return const QrFailure(.invalidOptions, 'the summary is empty');
    if (end.isBefore(start)) return const QrFailure(.invalidOptions, 'the end is before the start');
    final lines = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'BEGIN:VEVENT',
      'SUMMARY:${_escapeText(summary)}',
      ..._timesOf(start, end, allDay: allDay),
      if (location.isNotEmpty) 'LOCATION:${_escapeText(location)}',
      if (description.isNotEmpty) 'DESCRIPTION:${_escapeText(description)}',
      'END:VEVENT',
      'END:VCALENDAR',
    ];
    return QrSuccess(lines.join('\r\n'));
  }
}

/// Returns the lines of the start and the end of an event.
///
/// The end of an event for all of a day is the day after the last day.
List<String> _timesOf(DateTime start, DateTime end, {required bool allDay}) {
  if (allDay) {
    final last = DateTime.utc(end.year, end.month, end.day + 1);
    return ['DTSTART;VALUE=DATE:${_date(start)}', 'DTEND;VALUE=DATE:${_date(last)}'];
  }
  final (from, to) = (start.toUtc(), end.toUtc());
  return ['DTSTART:${_date(from)}T${_time(from)}Z', 'DTEND:${_date(to)}T${_time(to)}Z'];
}

String _date(DateTime t) => '${_pad(t.year, 4)}${_pad(t.month, 2)}${_pad(t.day, 2)}';

String _time(DateTime t) => '${_pad(t.hour, 2)}${_pad(t.minute, 2)}${_pad(t.second, 2)}';

String _pad(int value, int width) => value.toString().padLeft(width, '0');

/// Writes [value] with no more than 7 decimals, and with no zeros at the end.
String _degrees(double value) {
  final fixed = value.toStringAsFixed(7);
  final trimmed = fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  return trimmed == '-0' ? '0' : trimmed;
}

String _digitsOf(String number) => number.replaceAll(RegExp('[^0-9]'), '');

/// Removes the spaces, the dashes, the dots and the parentheses from a phone number.
String _compact(String number) => number.replaceAll(RegExp(r'[\s\-.()]'), '');

String _withBackslash(Match match) => '\\${match.group(0) ?? ''}';

/// Puts a backslash before each character that has a special meaning in the text of a Wi-Fi code.
String _escapeWifi(String value) => value.replaceAllMapped(RegExp(r'[\\;,:"]'), _withBackslash);

/// Puts a backslash before each character that has a special meaning in a vCard or an iCalendar value.
String _escapeText(String value) =>
    value.replaceAllMapped(RegExp(r'[\\;,]'), _withBackslash).replaceAll('\r\n', r'\n').replaceAll('\n', r'\n');
