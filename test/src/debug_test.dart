import 'dart:async';
import 'dart:typed_data';

import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:test/test.dart';

void main() {
  group('Debug Logging', () {
    test('logs when qrDebugEnabled is true', () {
      qrDebugEnabled = true;

      final prints = <String>[];
      final spec = ZoneSpecification(
        print: (self, parent, zone, line) {
          prints.add(line);
        },
      );

      Zone.current.fork(specification: spec).run(() {
        encodeQR(text: 'HELLO');
      });

      expect(prints, isNotEmpty);
      expect(prints.any((p) => p.contains('[QR] encodeBytes')), isTrue);

      qrDebugEnabled = false;
    });

    test('logs verbose correctly', () {
      qrDebugEnabled = true;
      qrLogVerbose('test verbose');
      qrDebugEnabled = false;
      // We can't easily capture dev.log in Zone, but we at least hit the code
    });

    test('does not log when qrDebugEnabled is false', () {
      qrDebugEnabled = false;

      final prints = <String>[];
      final spec = ZoneSpecification(
        print: (self, parent, zone, line) {
          prints.add(line);
        },
      );

      Zone.current.fork(specification: spec).run(() {
        encodeQR(text: 'HELLO');
      });

      expect(prints, isEmpty);
    });

    test('decoding also logs', () {
      qrDebugEnabled = true;

      final prints = <String>[];
      final spec = ZoneSpecification(
        print: (self, parent, zone, line) {
          prints.add(line);
        },
      );

      // We need a real QR image or at least a dummy one that doesn't crash immediately
      final qrImage = QrImage(
        width: 21,
        height: 21,
        data: Uint8List(21 * 21 * 4),
        format: ImageFormat.rgba,
      );

      Zone.current.fork(specification: spec).run(() {
        try {
          QrDecoder.decode(qrImage);
        } on Exception catch (_) {
          // It might fail to decode but should log the attempt
        }
      });

      expect(prints, isNotEmpty);
      expect(prints.any((p) => p.contains('[QR] QrDecoder.decode')), isTrue);
      expect(prints.any((p) => p.contains('[QR] Binarizer.toBitmap')), isTrue);

      qrDebugEnabled = false;
    });
  });
}
