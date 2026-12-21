import 'package:pure_qr/pure_qr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

/// Returns the reason of [result]. If [result] is a success, the test fails.
QrFailureReason _reasonOf(QrResult<String> result) => switch (result) {
  QrFailure(:final reason) => reason,
  QrSuccess(:final value) => fail('expected a failure, but got "$value"'),
};

void main() {
  group('wifi', () {
    test('a WPA network has its type, its name and its password', () {
      expect(successOf(QrPayload.wifi(ssid: 'Home', password: 'secret')), 'WIFI:T:WPA;S:Home;P:secret;;');
    });

    test('the special characters get a backslash', () {
      final text = successOf(QrPayload.wifi(ssid: r'a;b,c:d"e\f', password: 'p;w'));

      expect(text, r'WIFI:T:WPA;S:a\;b\,c\:d\"e\\f;P:p\;w;;');
    });

    test('an open network has no password, and a hidden network has H:true', () {
      final text = successOf(QrPayload.wifi(ssid: 'Cafe', security: .none, hidden: true));

      expect(text, 'WIFI:T:nopass;S:Cafe;H:true;;');
    });

    test('WPA3 uses the type SAE', () {
      expect(successOf(QrPayload.wifi(ssid: 'N', password: 'p', security: .wpa3)), startsWith('WIFI:T:SAE;'));
    });

    test('an empty name or an empty password is a failure', () {
      expect(_reasonOf(QrPayload.wifi(ssid: '', password: 'p')), QrFailureReason.invalidOptions);
      expect(_reasonOf(QrPayload.wifi(ssid: 'N')), QrFailureReason.invalidOptions);
    });
  });

  group('messages and calls', () {
    test('a text message has the number without spaces, and the text', () {
      expect(
        successOf(QrPayload.sms(number: '+61 (400) 123-456', message: 'Hi: there')),
        'SMSTO:+61400123456:Hi: there',
      );
    });

    test('a call has the tel scheme', () {
      expect(successOf(QrPayload.phone('+1 555 0100')), 'tel:+15550100');
    });

    test('a WhatsApp chat uses only the digits, and encodes the text', () {
      final text = successOf(QrPayload.whatsapp(number: '+61 400 123 456', message: 'Hello world & more'));

      expect(text, 'https://wa.me/61400123456?text=Hello%20world%20%26%20more');
    });

    test('a number with no digits is a failure', () {
      expect(_reasonOf(QrPayload.sms(number: '+-')), QrFailureReason.invalidOptions);
      expect(_reasonOf(QrPayload.phone('')), QrFailureReason.invalidOptions);
      expect(_reasonOf(QrPayload.whatsapp(number: 'none')), QrFailureReason.invalidOptions);
    });
  });

  group('email', () {
    test('the subject and the body are encoded', () {
      final text = successOf(QrPayload.email(to: 'a@b.co', subject: 'Re: hi', body: 'x=1&y'));

      expect(text, 'mailto:a@b.co?subject=Re%3A%20hi&body=x%3D1%26y');
    });

    test('an address alone has no query', () {
      expect(successOf(QrPayload.email(to: 'a@b.co')), 'mailto:a@b.co');
    });

    test('an address with no @ is a failure', () {
      expect(_reasonOf(QrPayload.email(to: 'nobody')), QrFailureReason.invalidOptions);
    });
  });

  group('geo', () {
    test('the degrees have no zeros at the end', () {
      expect(successOf(QrPayload.geo(latitude: -33.8568, longitude: 151.2153)), 'geo:-33.8568,151.2153');
      expect(successOf(QrPayload.geo(latitude: 0, longitude: -0.00000001)), 'geo:0,0');
    });

    test('a value out of range, or not a number, is a failure', () {
      expect(_reasonOf(QrPayload.geo(latitude: 91, longitude: 0)), QrFailureReason.invalidOptions);
      expect(_reasonOf(QrPayload.geo(latitude: 0, longitude: .nan)), QrFailureReason.invalidOptions);
    });
  });

  group('contact', () {
    test('a vCard has the lines of each given field, with CRLF', () {
      final text = successOf(
        QrPayload.contact(name: 'Ada Lovelace', organization: 'Analytical, Inc.', phones: ['+44 20 7946 0000']),
      );

      expect(
        text,
        'BEGIN:VCARD\r\nVERSION:3.0\r\nFN:Ada Lovelace\r\nN:Ada Lovelace;;;;\r\nORG:Analytical\\, Inc.\r\n'
        'TEL:+442079460000\r\nEND:VCARD',
      );
    });

    test('a new line in a value becomes \\n', () {
      expect(successOf(QrPayload.contact(name: 'A', note: 'one\ntwo')), contains(r'NOTE:one\ntwo'));
    });

    test('an empty name is a failure', () {
      expect(_reasonOf(QrPayload.contact(name: ' ')), QrFailureReason.invalidOptions);
    });
  });

  group('event', () {
    test('the times are in UTC', () {
      final text = successOf(
        QrPayload.event(
          summary: 'Launch; party',
          start: DateTime.utc(2027, 3, 4, 18, 30),
          end: DateTime.utc(2027, 3, 4, 21),
          location: 'Hall',
        ),
      );

      expect(
        text,
        'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nSUMMARY:Launch\\; party\r\n'
        'DTSTART:20270304T183000Z\r\nDTEND:20270304T210000Z\r\nLOCATION:Hall\r\nEND:VEVENT\r\nEND:VCALENDAR',
      );
    });

    test('an event for all of a day ends on the next day', () {
      final day = DateTime(2027, 12, 31);
      final text = successOf(QrPayload.event(summary: 'Holiday', start: day, end: day, allDay: true));

      expect(text, contains('DTSTART;VALUE=DATE:20271231\r\nDTEND;VALUE=DATE:20280101'));
    });

    test('an end before the start, or an empty summary, is a failure', () {
      final now = DateTime.utc(2027);
      final before = now.subtract(const Duration(hours: 1));

      expect(_reasonOf(QrPayload.event(summary: 'x', start: now, end: before)), QrFailureReason.invalidOptions);
      expect(_reasonOf(QrPayload.event(summary: '', start: now, end: now)), QrFailureReason.invalidOptions);
    });
  });

  test('the text of a Wi-Fi code encodes and decodes', () {
    final text = successOf(QrPayload.wifi(ssid: 'Home', password: 'secret'));
    final code = encodeCode(text: text, opts: const QrOpts(scale: 4, border: 4));

    expect(successOf(QrDecoder.decode(imageOfBitmap(code))).single.text, text);
  });
}
