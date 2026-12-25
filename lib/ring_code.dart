/// Generates and reads Ring Codes: an experimental code that is easier to find and to repair than a QR code.
///
/// A Ring Code is not a QR code. Only this package can read it. The format can still change.
library;

export 'src/image.dart';
export 'src/info.dart' show ErrorCorrection;
export 'src/result.dart';
export 'src/ring/encode_ring.dart';
export 'src/ring/ring_decoder.dart';
export 'src/ring/ring_opts.dart';
export 'src/ring/ring_result.dart';
export 'src/ring/ring_symbol.dart';
