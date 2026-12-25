/// The position of each bit of each word, and the positions of dark modules that have no word.
typedef WordPlacement = ({List<int> positions, List<int> fillers});

/// The distances from the last module of a word to its 8 modules, as (row, column).
const _shape = [(-2, -2), (-2, -1), (-1, -2), (-1, -1), (-1, 0), (0, -2), (0, -1), (0, 0)];

/// The modules of the 4 words with a different shape, at the corners of the code, as (row, column).
///
/// A negative position is the distance from the last row or column: -1 is the last one.
const _corners = [
  [(-1, 0), (-1, 1), (-1, 2), (0, -2), (0, -1), (1, -1), (2, -1), (3, -1)],
  [(-3, 0), (-2, 0), (-1, 0), (0, -4), (0, -3), (0, -2), (0, -1), (1, -1)],
  [(-3, 0), (-2, 0), (-1, 0), (0, -2), (0, -1), (1, -1), (2, -1), (3, -1)],
  [(-1, 0), (-1, -1), (0, -3), (0, -2), (0, -1), (1, -3), (1, -2), (1, -1)],
];

/// Puts the words in a code with [rows] and [columns], without the lines of its regions.
///
/// The words are on diagonal lines that go up and down, as the standard ISO/IEC 16022 gives them in its annex F. A
/// position is `row * columns + column`.
WordPlacement placeWords({required int rows, required int columns}) {
  final placer = _Placer(rows, columns);
  var (row, column) = (4, 0);
  while (row < rows || column < columns) {
    placer.addCorner(row, column);
    for (; row >= 0 && column < columns; row -= 2, column += 2) {
      placer.addWord(row, column);
    }
    (row, column) = (row + 1, column + 3);
    for (; row < rows && column >= 0; row += 2, column -= 2) {
      placer.addWord(row, column);
    }
    (row, column) = (row + 3, column + 1);
  }
  final last = rows * columns - 1;
  return (
    positions: placer.positions,
    fillers: placer.used.contains(last) ? const [] : [last, last - columns - 1],
  );
}

final class _Placer {
  _Placer(this.rows, this.columns);

  final int rows;
  final int columns;
  final List<int> positions = [];
  final Set<int> used = {};

  void _add(int position) {
    positions.add(position);
    used.add(position);
  }

  /// Adds the word whose last module is at ([row], [column]), if this module is in the code and is free.
  void addWord(int row, int column) {
    if (row < 0 || row >= rows || column < 0 || column >= columns || used.contains(row * columns + column)) return;
    for (final (dy, dx) in _shape) {
      var (y, x) = (row + dy, column + dx);
      // A module outside the code goes to the opposite side.
      if (y < 0) (y, x) = (y + rows, x + 4 - (rows + 4) % 8);
      if (x < 0) (y, x) = (y + 4 - (columns + 4) % 8, x + columns);
      _add(y * columns + x);
    }
  }

  /// Adds the word at the corners, if the size of the code needs one when the line starts at ([row], [column]).
  void addCorner(int row, int column) {
    final corner = switch ((row - rows, column)) {
      (0, 0) => 0,
      (-2, 0) when columns % 8 == 4 => 2,
      (-2, 0) when columns % 4 != 0 => 1,
      (4, 2) when columns % 8 == 0 => 3,
      _ => null,
    };
    if (corner == null) return;
    for (final (y, x) in _corners[corner]) {
      _add((y < 0 ? y + rows : y) * columns + (x < 0 ? x + columns : x));
    }
  }
}
