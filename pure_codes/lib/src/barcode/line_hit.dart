import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/core/image_point.dart';

/// A code on one line, or one row of a stacked code, from its first bar to its last bar.
typedef LineHit = ({BarcodeFormat format, String text, ImagePoint from, ImagePoint to});

/// Returns the middle of a hit.
ImagePoint middleOf(LineHit hit) => (x: (hit.from.x + hit.to.x) / 2, y: (hit.from.y + hit.to.y) / 2);

/// Returns [hit] with its two ends in the opposite order.
LineHit turned(LineHit hit) => (format: hit.format, text: hit.text, from: hit.to, to: hit.from);
