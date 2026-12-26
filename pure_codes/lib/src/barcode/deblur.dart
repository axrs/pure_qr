import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pure_codes/src/barcode/line_elements.dart';

/// The size of the average element of a barcode, in modules.
const _averageElement = 1.8;

/// The part of the signal that is noise. A larger value gives less noise, but it removes less blur.
const _noise = 0.004;

/// The number of steps of the frequency from 0 to half of a cycle for each pixel.
const _frequencies = 48;

/// Removes blur with the shape of a bell curve from the [values] of a line.
///
/// The standard deviation of the blur is [sigma], in pixels. The filter is that of Wiener. It makes
/// each frequency as strong as it was before the blur. It does not do this for a frequency that is weaker than the noise.
Float64List deblur(Float64List values, {required double sigma}) {
  final kernel = _kernelOf(sigma);
  final reach = kernel.length - 1;
  // With copies of the first and the last value at the ends, the loop needs no conditions.
  final wide = Float64List(values.length + 2 * reach)
    ..fillRange(0, reach, values.first)
    ..setRange(reach, reach + values.length, values)
    ..fillRange(reach + values.length, values.length + 2 * reach, values.last);
  final sharp = Float64List(values.length);
  for (var i = 0; i < sharp.length; i++) {
    final middle = i + reach;
    var sum = kernel[0] * wide[middle];
    for (var k = 1; k <= reach; k++) {
      sum += kernel[k] * (wide[middle - k] + wide[middle + k]);
    }
    sharp[i] = sum;
  }
  return sharp;
}

/// Returns the middle and the right half of the filter. The sum of the full filter is 1.
Float64List _kernelOf(double sigma) {
  final kernel = Float64List((6 * sigma).ceil() + 2);
  for (var step = 0; step <= _frequencies; step++) {
    final angle = math.pi * step / _frequencies;
    final blur = math.exp(-angle * angle * sigma * sigma / 2);
    final gain = blur / (blur * blur + _noise);
    for (var k = 0; k < kernel.length; k++) {
      kernel[k] += gain * math.cos(angle * k) * (step == 0 || step == _frequencies ? 0.5 : 1);
    }
  }
  final sum = kernel[0] + 2 * kernel.skip(1).fold(0.0, (total, value) => total + value);
  for (var k = 0; k < kernel.length; k++) {
    kernel[k] /= sum;
  }
  return kernel;
}

/// Returns the approximate size of a module in pixels, if most of the [elements] are a barcode.
double moduleOf(LineElements elements) {
  final widths = [for (var i = 1; i < elements.length - 1; i++) elements.widthOf(i)]..sort();
  // The areas around the code are much wider than its elements.
  final limit = 4 * widths[widths.length ~/ 2];
  final inside = widths.where((width) => width <= limit);
  final average = inside.fold(0.0, (sum, width) => sum + width) / inside.length;
  return math.max(1, average / _averageElement);
}
