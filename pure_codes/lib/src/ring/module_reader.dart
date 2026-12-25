import 'dart:typed_data';

import 'package:pure_codes/src/core/gray_view.dart';
import 'package:pure_codes/src/core/sharpen.dart';
import 'package:pure_codes/src/core/soft_modules.dart';
import 'package:pure_codes/src/ring/module_grid.dart';
import 'package:pure_codes/src/ring/module_positions.dart';
import 'package:pure_codes/src/ring/net_fitter.dart';
import 'package:pure_codes/src/ring/ring_equalizer.dart';

/// The smallest part of the two rings that must have the correct color. The other part can have damage.
const _minRingShare = 0.7;

/// Returns the modules of a code in different forms, with the fastest first.
///
/// There are no forms if the rings are not visible.
///
/// The first forms use the [grid] as it is. If [header] is not `null`, it is almost certainly the correct header, and
/// there are more forms:
///
/// - The function removes the light that each module gets from its neighbors.
/// - The function moves the grid until the modules are clear, because paper is not always flat. This is slow.
Iterable<SoftModules> readModuleForms(ModuleGrid grid, GrayView gray, {required Uint8List? header}) sync* {
  SoftModules soften(Float32List values) => .of(values, size: grid.size, isInverted: grid.isInverted);
  final positions = ModulePositions.of(grid);
  final flat = positions.read(gray);
  final first = soften(flat);
  if (first.ringShare < _minRingShare) return;
  yield first;
  yield soften(sharpen(flat, size: grid.size));
  if (header == null) return;
  yield* equalize(flat, first, header: header).map(soften);

  final moved = positions.read(gray, net: fitNet(positions, gray, first));
  final second = soften(moved);
  yield second;
  yield soften(sharpen(moved, size: grid.size));
  yield* equalize(moved, second, header: header).map(soften);
}
