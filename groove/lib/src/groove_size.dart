import 'dart:math';
import 'dart:typed_data';

import 'ldpc.dart';
import 'xor_shift.dart';

/// The outer radius of the disc is 1. The other radii are parts of it.
const double rimInner = 0.97;

/// The radius where the spiral starts.
const double dataOuter = 0.945;

/// The radius where the spiral ends.
const double dataInner = 0.3;

/// The radius of the dot in the center.
const double hubRadius = 0.1;

/// How fine the line is. A finer line holds more, but it needs a better print and a better photo.
enum GrooveSize {
  /// The widest line. It holds the least.
  bold('Bold', 12 / 900, 10 / 900, 1, 0.5),

  /// A wide line.
  medium('Medium', 8 / 900, 7 / 900, 2, 0.5),

  /// A thin line.
  fine('Fine', 6.5 / 900, 6 / 900, 2, 0.6),

  /// The thinnest line. It holds the most.
  extraFine('Extra fine', 5 / 900, 5 / 900, 2, 0.6);

  const GrooveSize(this.label, this.pitch, this.arc, this.bits, this.rate);

  /// The name for the user.
  final String label;

  /// The distance between two turns of the line.
  final double pitch;

  /// The length of one cell on the line.
  final double arc;

  /// The number of bits in one cell.
  final int bits;

  /// The part of the bits that is data. The other part repairs damage.
  final double rate;

  /// The number of steps of the width.
  int get levels => 1 << bits;

  /// The positions of the cells, which are made one time.
  GrooveLayout get layout => _layouts[this] ??= GrooveLayout(this);

  /// The bytes that a message can use.
  int get capacity => layout.infoBits ~/ 8 - 7;

  static final _layouts = <GrooveSize, GrooveLayout>{};
}

/// The cells of one [GrooveSize]: where they are, and which of them are pilots.
final class GrooveLayout {
  /// Creates the layout of [size].
  GrooveLayout(this.size) {
    for (var turn = 0; turn < turns; turn++) {
      starts.add(cellCount);
      counts.add((2 * pi * (dataOuter - (turn + 1) * size.pitch) / size.arc).round());
      cellCount += counts.last;
    }
    _placePilots();
  }

  /// The size of this layout.
  final GrooveSize size;

  /// The number of cells in each turn.
  final List<int> counts = [];

  /// The number of the first cell of each turn.
  final List<int> starts = [];

  /// The number of all the cells.
  int cellCount = 0;

  /// The level that each cell has if it is a pilot.
  late final Uint8List pilotLevels = Uint8List(cellCount);

  /// The cells with a known level.
  final List<int> pilots = [];

  /// The cells with data, in the order of the bits.
  final List<int> data = [];

  /// The turn of each cell.
  late final Int32List turnOf = Int32List(cellCount);

  /// The error correction.
  late final Ldpc ldpc = Ldpc(infoBits, codedBits - infoBits);

  /// The number of turns of the line.
  int get turns => ((dataOuter - dataInner) / size.pitch).floor() - 1;

  /// The number of all the bits.
  int get codedBits => data.length * size.bits;

  /// The number of bits with data, in full bytes.
  int get infoBits => (codedBits * size.rate).floor() ~/ 8 * 8;

  void _placePilots() {
    final random = XorShift(0x6d2b79f5);
    for (var turn = 0; turn < turns; turn++) {
      turnOf.fillRange(starts[turn], starts[turn] + counts[turn], turn);
    }
    for (var cell = 0; cell < cellCount; cell++) {
      pilotLevels[cell] = random.next(size.levels);
      (random.next(11) == 0 ? pilots : data).add(cell);
    }
    random.shuffle(data);
  }

  /// Gives the radius and the angle of the center of a [cell].
  (double, double) positionOf(int cell) {
    final turn = turnOf[cell];
    final part = (cell - starts[turn] + 0.5) / counts[turn];
    return (dataOuter - (turn + 0.5 + part) * size.pitch, 2 * pi * part);
  }
}
