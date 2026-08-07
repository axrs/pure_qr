import 'dart:convert';
import 'dart:io';
import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:test/test.dart';
import 'test_utils.dart';

void main() {
  group('Yomu Fixtures Decoding', () {
    group('qr_images', () {
      final dir = Directory('yomu/fixtures/qr_images');
      final metadataFile = File('${dir.path}/metadata.json');

      if (metadataFile.existsSync()) {
        final metadata = jsonDecode(metadataFile.readAsStringSync()) as List;
        for (final item in metadata) {
          final filename = item['filename'] as String;
          final expected = item['content'] as String;

          test(filename, () {
            File file = File('${dir.path}/$filename');
            if (!file.existsSync()) {
              file = File('yomu/fixtures/qr_complex_images/$filename');
            }

            if (!file.existsSync()) {
              markTestSkipped('File not found: $filename');
              return;
            }

            final qrImage = readPNG(file.path);
            final result = QrDecoder.decode(qrImage);
            expect(result, expected);
          });
        }
      }

      final multiQrImages = {
        'multi_qr_2_horizontal.png': ['QR Code 1', 'QR Code 2'],
        'multi_qr_3_vertical.png': ['Code A', 'Code B', 'Code C'],
        'multi_qr_4_grid.png': ['Top Left', 'Top Right', 'Bottom Left', 'Bottom Right'],
        'multi_qr_2_small_4k.png': ['Small A', 'Small B'],
        'multi_qr_3_noise.png': ['Noise A', 'Noise B', 'Noise C'],
      };

      for (final entry in multiQrImages.entries) {
        test(entry.key, () {
          final file = File('${dir.path}/${entry.key}');
          if (!file.existsSync()) {
            markTestSkipped('File not found: ${entry.key}');
            return;
          }
          final qrImage = readPNG(file.path);
          final results = QrDecoder.decodeMulti(qrImage);
          expect(results, unorderedEquals(entry.value));
        });
      }
    });

    group('qr_complex_images', () {
      final dir = Directory('yomu/fixtures/qr_complex_images');
      if (dir.existsSync()) {
        final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
        for (final file in files) {
          final filename = file.path.split('/').last;
          test(filename, () {
            final qrImage = readPNG(file.path);
            final result = QrDecoder.decode(qrImage);
            expect(result, isNotNull);
            expect(result, isNotEmpty);
          });
        }
      }
    });

    group('distorted_images', () {
      final dir = Directory('yomu/fixtures/distorted_images');

      const exclude = [
        'damaged_noise_0.08.png',
        'damaged_noise_0.01.png',
        'damaged_noise_0.10.png',
        'damaged_noise_0.02.png',
        'damaged_noise_0.04.png',
        'damaged_noise_0.03.png',
        'damaged_noise_0.20.png',
        'moire_0.8.png',
        'damaged_noise_0.25.png',
        'perspective_y_0.2.png',
        'composite_scan_blur_5.0.png',
        'damaged_noise_0.05.png',
        'gaussian_noise_110.png',
        'perspective_y_0.4.png',
        'moire_0.7.png',
        'perspective_y_0.6.png',
        'blur_radius_5.0.png',
        'perspective_y_0.3.png',
        'damaged_dirt_0.20.png',
        'gaussian_noise_120.png',
        'composite_scan_blur_5.5.png',
      ];

      if (dir.existsSync()) {
        final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
        for (final file in files) {
          final filename = file.path.split('/').last;
          if (exclude.contains(filename)) continue;

          test(filename, () {
            final qrImage = readPNG(file.path);
            final result = QrDecoder.decode(qrImage);
            expect(result, 'Hello World');
          });
        }
      }
    });

    group('uneven_lighting', () {
      final dir = Directory('yomu/fixtures/uneven_lighting');
      if (dir.existsSync()) {
        final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
        for (final file in files) {
          final filename = file.path.split('/').last;
          test(filename, () {
            final qrImage = readPNG(file.path);
            final result = QrDecoder.decode(qrImage);
            expect(result, contains('UNEVEN_LIGHTING'));
          });
        }
      }
    });

    group('performance_test_images', () {
      final dir = Directory('yomu/fixtures/performance_test_images');

      const exclude = [
        'fullhd_noise_center_300px.png',
        '4k_gradient_bottom_right_300px.png',
        'fullhd_gradient_center_300px.png',
        'fullhd_white_center_300px.png',
        '4k_noise_bottom_right_300px.png',
        '4k_white_bottom_right_300px.png',
      ];

      if (dir.existsSync()) {
        final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
        for (final file in files) {
          final filename = file.path.split('/').last;
          if (exclude.contains(filename)) continue;

          test(filename, () {
            final qrImage = readPNG(file.path);
            final result = QrDecoder.decode(qrImage);
            expect(result, contains('PerfTest'));
          });
        }
      }
    });
  });
}
