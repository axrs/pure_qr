import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart' as codes;
import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr_site/src/scan.dart';
import 'package:test/test.dart';

/// Reads a frame of [width] x [height] pixels, in which [isDark] gives the dark pixels.
List<ScanHit> _scan(
  bool Function(int x, int y) isDark, {
  required int width,
  required int height,
  required Set<ScanGroup> groups,
}) => scanFrame(
  Uint8List.fromList([
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++) ...[...List.filled(3, isDark(x, y) ? 0 : 255), 255],
  ]),
  width: width,
  height: height,
  groups: groups,
);

/// Reads a QR code whose top left corner is at (40, 40), with modules of 4 pixels.
List<ScanHit> _scanQr(String text, Set<ScanGroup> groups) {
  final code = encodeQR(text: text).valueOrNull!.toBitmap(border: 0);
  bool isDark(int x, int y) {
    final (column, row) = ((x - 40) ~/ 4, (y - 40) ~/ 4);
    return x >= 40 && y >= 40 && column < code.width && row < code.height && code.get(x: column, y: row);
  }

  final side = 80 + 4 * code.width;
  return _scan(isDark, width: side, height: side, groups: groups);
}

List<ScanHit> _scanEan(Set<ScanGroup> groups) {
  final code = codes.encodeBarcode(text: '4006381333931', format: .ean13).valueOrNull!.toBitmap();
  bool isDark(int x, int y) => y >= 20 && y < 120 && code.get(x: x ~/ 3, y: code.height ~/ 2);
  return _scan(isDark, width: 3 * code.width, height: 140, groups: groups);
}

ScanHit _hit(String text, {ScanGroup group = ScanGroup.qr}) =>
    ScanHit(group: group, kind: group.name, text: text, corners: const []);

void main() {
  group('scanFrame', () {
    test('reads a QR code and gives its corners', () {
      final hit = _scanQr('https://example.com', {ScanGroup.qr}).single;

      expect((hit.kind, hit.text), ('QR code', 'https://example.com'));
      final end = 40 + 4 * 25;
      for (final (index, (x, y)) in [(40, 40), (end, 40), (end, end), (40, end)].indexed) {
        expect(hit.corners[index].x, closeTo(x, 3));
        expect(hit.corners[index].y, closeTo(y, 3));
      }
    });

    test('reads a barcode', () {
      final hit = _scanEan({ScanGroup.barcode}).single;

      expect((hit.group, hit.kind, hit.text), (ScanGroup.barcode, 'EAN-13', '4006381333931'));
    });

    test('does not read the kinds that are off', () {
      expect(_scanQr('off', {ScanGroup.barcode}), isEmpty);
      expect(_scanEan({ScanGroup.qr}), isEmpty);
      expect(_scanQr('off', {}), isEmpty);
    });

    test('each kind of pure_codes belongs to a group and has a name', () {
      for (final format in codes.CodeFormat.all) {
        expect(groupOf(format), isNotNull, reason: format.name);
        expect(nameOf(format), isNot(format.name));
      }
    });
  });

  test('the hits are the same after the way to the page', () {
    final hits = _scanQr('Grüße "1"\n', {ScanGroup.qr});
    final copy = decodeHits(encodeHits(hits)).single;

    expect((copy.group, copy.kind, copy.text), (hits.single.group, hits.single.kind, hits.single.text));
    expect(copy.corners, hits.single.corners);
  });

  group('ScanLog', () {
    test('has each code one time, the newest first', () {
      final log = ScanLog()
        ..add([_hit('a')])
        ..add([_hit('b'), _hit('a'), _hit('b')]);

      expect([for (final code in log.codes) code.text], ['b', 'a']);
    });

    test('shows a barcode only after two frames', () {
      final log = ScanLog();
      final hit = _hit('1', group: ScanGroup.barcode);

      expect(log.add([hit, hit]), isEmpty);
      expect(log.add([hit]), [hit]);
      expect(log.add([hit]), isEmpty);
    });

    test('shows a code again after clear', () {
      final log = ScanLog()
        ..add([_hit('a')])
        ..clear();

      expect(log.codes, isEmpty);
      expect(log.add([_hit('a')]), hasLength(1));
    });
  });

  test('only a web address is a link', () {
    expect(linkOf('https://example.com/a?b=c'), 'https://example.com/a?b=c');
    for (final text in ['javascript:alert(1)', 'data:text/html,x', 'https://', 'WIFI:S:x;;', 'hello', '::']) {
      expect(linkOf(text), isNull, reason: text);
    }
  });

  test('a frame keeps its shape, with a longest side of 1280 pixels', () {
    expect(frameSizeOf(640, 480), (width: 640, height: 480));
    expect(frameSizeOf(1080, 1920), (width: 720, height: 1280));
  });
}
