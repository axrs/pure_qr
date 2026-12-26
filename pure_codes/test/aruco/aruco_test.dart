import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/pure_codes.dart';
import 'package:pure_codes/src/aruco/aruco_format.dart' show ArucoMarkers;
import 'package:test/test.dart';

import '../../benchmark/qr_codes.dart';
import '../../benchmark/scene.dart';
import '../ring/ring_test_utils.dart' show mapPixels, sheetOf;

ArucoSymbol _markerOf(int id, ArucoFormat format) => encodeAruco(id: id, format: format).valueOrNull!;

List<(ArucoFormat, int)> _read(CodeImage image) => [
  for (final marker in ArucoDecoder.decode(image).valueOrNull ?? const <ArucoResult>[]) (marker.format, marker.id),
];

void main() {
  test('encodeAruco draws the first marker of DICT_4X4', () {
    final marker = _markerOf(0, .aruco4x4);

    expect(
      [
        for (var y = 0; y < marker.size; y++)
          [for (var x = 0; x < marker.size; x++) marker.isDark(x: x, y: y) ? '#' : '.'].join(),
      ],
      ['######', '#.#..#', '##.#.#', '###..#', '###.##', '######'],
    );
  });

  test('encodeAruco draws the first tag of tag36h11', () {
    final tag = _markerOf(0, .aprilTag36h11);

    // The number of the tag in the first versions of AprilTag is d5d628584.
    expect(
      [
        for (var y = 1; y < 7; y++) [for (var x = 1; x < 7; x++) tag.isDark(x: x, y: y) ? '0' : '1'].join(),
      ].join(),
      0xd5d628584.toRadixString(2),
    );
    expect(tag.size, 8);
  });

  test('the markers of a dictionary have the minimum distance of the dictionary', () {
    // OpenCV can repair 1, 3 and 6 cells in these dictionaries. A wrong value in a table makes the distance smaller.
    for (final (format, minimum) in const [
      (ArucoFormat.aruco4x4, 4),
      (ArucoFormat.aruco5x5, 8),
      (ArucoFormat.aruco6x6, 13),
      (ArucoFormat.aprilTag36h11, 11),
      (ArucoFormat.aprilTag25h9, 9),
      (ArucoFormat.aprilTag16h5, 5),
    ]) {
      final markers = [for (var id = 0; id < format.count; id++) format.markerOf(id)];
      var smallest = 99;
      for (var i = 0; i < markers.length; i++) {
        for (var k = 0; k < i; k++) {
          var turned = markers[k];
          for (var turn = 0; turn < 4; turn++) {
            smallest = math.min(
              smallest,
              [
                for (var c = 0; c < turned.length; c++)
                  if (turned[c] != markers[i][c]) c,
              ].length,
            );
            final side = format.cells;
            final source = turned;
            turned = [
              for (var y = 0; y < side; y++)
                for (var x = 0; x < side; x++) source[(side - 1 - x) * side + y],
            ];
          }
        }
      }
      expect(smallest, greaterThanOrEqualTo(minimum), reason: format.name);
    }
  });

  test('encodeAruco returns a failure for a number that is not in the dictionary', () {
    for (final (id, format) in [
      (-1, ArucoFormat.aruco4x4),
      (50, ArucoFormat.aruco4x4),
      (587, ArucoFormat.aprilTag36h11),
    ]) {
      expect(
        encodeAruco(id: id, format: format),
        isA<CodeFailure<ArucoSymbol>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidOptions),
      );
    }
  });

  test('a marker gives a bitmap, an image and SVG text', () {
    final marker = _markerOf(3, .aruco5x5);

    expect((marker.size, marker.toBitmap().width, marker.toBitmap(border: 0, scale: 2).width), (7, 9, 14));
    expect(marker.toSvg(), startsWith('<svg'));
    expect(marker.isDark(x: 7, y: 0), isFalse);
  });

  for (final format in ArucoFormat.values) {
    test('decode reads each marker of ${format.name}', () {
      // A step makes the test of the 587 tags faster, and it includes the last tag.
      for (var id = format.count - 1; id >= 0; id -= format.count > 100 ? 7 : 1) {
        expect(_read(_markerOf(id, format).toImage(scale: 6)), [(format, id)]);
      }
    });

    test('decode reads ${format.name} in photos', () {
      final code = _markerOf(23, format).toBitmap();
      for (final scene in const [
        Scene(side: 120, tilt: 60, turn: 40, noise: 6),
        Scene(side: 60, turn: 100),
        Scene(blur: 6, turn: 300),
      ]) {
        expect(_read(scene.photograph(code, math.Random(2))), [(format, 23)]);
      }
    });
  }

  test('decode gives the corners, from the top left of the marker', () {
    final sheet = sheetOf([_markerOf(5, .aruco6x6).toImage(border: 0, scale: 10)], margin: 20);
    final width = sheet.width;
    final turned = mapPixels(sheet, (x, y) => sheet.data[(width - 1 - x) * width + y]);

    List<(int, int)> cornersOf(CodeImage image) => [
      for (final (:x, :y) in ArucoDecoder.decode(image).valueOrNull!.single.corners) (x.round(), y.round()),
    ];
    expect(cornersOf(sheet), [(20, 20), (100, 20), (100, 100), (20, 100)]);
    expect(cornersOf(turned), [(100, 20), (100, 100), (20, 100), (20, 20)]);
  });

  test('decode reads all the markers, or the first one', () {
    final sheet = sheetOf([
      _markerOf(1, .aruco4x4).toImage(scale: 8),
      _markerOf(2, .aruco5x5).toImage(scale: 8),
      _markerOf(3, .aruco6x6).toImage(scale: 8),
    ]);

    expect(
      _read(sheet),
      unorderedEquals([(ArucoFormat.aruco4x4, 1), (ArucoFormat.aruco5x5, 2), (ArucoFormat.aruco6x6, 3)]),
    );
    expect(ArucoDecoder.decode(sheet, formats: {.aruco5x5}).valueOrNull!.single.text, '2');
    expect(ArucoDecoder.decode(sheet, stopAtFirst: true).valueOrNull, hasLength(1));
    expect(ArucoDecoder.decode(sheet, formats: const {}).valueOrNull, isEmpty);
  });

  test('decode repairs cells of 6x6, but not of 4x4', () {
    CodeImage changed(ArucoFormat format) {
      final image = _markerOf(9, format).toImage(border: 2, scale: 10);
      return mapPixels(image, (x, y) {
        final value = image.data[y * image.width + x];
        return x ~/ 10 == 4 && y ~/ 10 == 4 ? 255 - value : value;
      });
    }

    expect(ArucoDecoder.decode(changed(.aruco6x6)).valueOrNull!.single.repairedCells, 1);
    expect(_read(changed(.aruco6x6)), [(ArucoFormat.aruco6x6, 9)]);
    expect(_read(changed(.aruco4x4)), isEmpty);
  });

  test('decode finds no marker in a letter C or in a QR code', () {
    // The marker 17 of 4x4 is dark, with a light square. The letter has the same square with a hole in the border.
    final marker = _markerOf(17, .aruco4x4).toImage(border: 2, scale: 10);
    final letter = mapPixels(marker, (x, y) {
      final isHole = x ~/ 10 >= 5 && x ~/ 10 < 8 && (y ~/ 10 == 3 || y ~/ 10 == 4);
      return isHole ? 255 : marker.data[y * marker.width + x];
    });

    expect(_read(marker), [(ArucoFormat.aruco4x4, 17)]);
    expect(_read(letter), isEmpty);
    for (var i = 0; i < 12; i++) {
      final photo = Scene(side: 200, turn: 30.0 * i, noise: 4).photograph(qrBitmapOf('Number $i'), math.Random(i));
      expect(_read(photo), isEmpty);
    }
  });

  test('decode returns a failure for an image that it cannot use', () {
    final image = CodeImage(width: 100, height: 100, data: Uint8List(10), format: .grayscale);

    expect(
      ArucoDecoder.decode(image),
      isA<CodeFailure<List<ArucoResult>>>().having((f) => f.reason, 'reason', CodeFailureReason.invalidImage),
    );
  });
}
