import 'package:pure_qr/pure_qr.dart';
import 'package:pure_qr/src/alignment_grid.dart';
import 'package:pure_qr/src/image_point.dart';
import 'package:pure_qr/src/perspective.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

const _scale = 4;

/// The version 7 has alignment patterns in 3 rows and 3 columns, and 45 modules on a side.
const _size = 45;

/// Returns a transform that puts each module [error] pixels too far to the right.
Perspective _transformWith({required double error}) {
  const List<ImagePoint> corners = [
    (x: 0, y: 0),
    (x: _size + 0.0, y: 0),
    (x: _size + 0.0, y: _size + 0.0),
    (x: 0, y: _size + 0.0),
  ];
  return perspectiveOf(
    from: [for (final (:x, :y) in corners) (x: x * _scale + error, y: y * _scale)],
    to: corners,
  );
}

void main() {
  final code = encodeCode(text: 'GRID', opts: const QrOpts(version: 7, border: 0));
  final image = code.scale(factor: _scale);

  test('the lines of the grid go through the centers of the alignment patterns', () {
    expect(findAlignmentGrid(image, _transformWith(error: 0), size: _size).lines, [6.5, 22.5, 38.5]);
  });

  test('the search corrects an estimate that is wrong by 1.5 modules', () {
    final grid = findAlignmentGrid(image, _transformWith(error: 1.5 * _scale), size: _size);

    final center = grid.nodes[1][1];
    expect([center.x, center.y], everyElement(closeTo(22.5 * _scale, 1)));
  });

  test('the search keeps the estimate if there is no alignment pattern', () {
    final blank = Bitmap(width: image.width, height: image.height);

    final grid = findAlignmentGrid(blank, _transformWith(error: 0), size: _size);

    expect(grid.nodes[1][1], (x: 22.5 * _scale, y: 22.5 * _scale));
  });

  test('sampleGrid reads each module, also outside the first and the last line', () {
    final grid = findAlignmentGrid(image, _transformWith(error: 0), size: _size);

    expect('${sampleGrid(image, grid, size: _size)}', '$code');
  });
}
