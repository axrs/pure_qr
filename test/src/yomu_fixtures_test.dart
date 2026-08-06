import 'dart:convert';
import 'dart:io';

import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  group('Yomu Fixtures', () {
    test('alphanumeric_hello.png', () {
      final imagePath = 'yomu/fixtures/qr_images/alphanumeric_hello.png';
      final qrImage = readPNG(imagePath);
      final result = QrDecoder.decode(qrImage);
      expect(result, equals('HELLO WORLD'));
    });
  });
}
