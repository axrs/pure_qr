import 'package:pure_codes/src/aruco/aruco_format.dart';
import 'package:pure_codes/src/aruco/aruco_scanner.dart';
import 'package:pure_codes/src/aztec/aztec_scanner.dart';
import 'package:pure_codes/src/barcode/barcode_format.dart';
import 'package:pure_codes/src/barcode/barcode_scanner.dart';
import 'package:pure_codes/src/code_format.dart';
import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_scanner.dart';
import 'package:pure_codes/src/maxicode/maxi_code_scanner.dart';
import 'package:pure_codes/src/pdf417/pdf417_scanner.dart';
import 'package:pure_codes/src/ring/ring_scanner.dart';
import 'package:pure_codes/src/scanned_code.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads codes of different kinds from the pixels of an image.
abstract final class CodeDecoder {
  /// Reads all the codes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The decoder looks only for the [formats]. Without them, it looks for all the kinds. See [CodeFormat] for the effect
  /// on the time.
  ///
  /// ```dart
  /// CodeDecoder.decode(image, formats: {.ean13, .upcA});
  /// CodeDecoder.decode(image, formats: CodeFormat.allExcept({.ring}));
  /// ```
  ///
  /// The list is empty if the image has no code that the decoder can read, or if there are no [formats]. The result is
  /// a [CodeFailure] with [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<ScannedCode>> decode(
    CodeImage image, {
    Set<CodeFormat> formats = CodeFormat.all,
    bool stopAtFirst = false,
  }) {
    if (failureOfImage<List<ScannedCode>>(image) case final failure?) return failure;
    final codes = _scan(image, formats, stopAtFirst: stopAtFirst);
    return CodeSuccess([...stopAtFirst ? codes.take(1) : codes]);
  }

  /// Finds the codes. The next search runs only when the caller needs more codes.
  ///
  /// All the searches use the same [SharedImage], so each form of the image is made only one time. The fast searches are
  /// first. Thus the slow ones do not run if the caller needs only one code, and a fast search finds it.
  static Iterable<ScannedCode> _scan(CodeImage image, Set<CodeFormat> formats, {required bool stopAtFirst}) sync* {
    final shared = SharedImage(image);
    final barcodes = BarcodeScanner(formats.whereType<BarcodeFormat>().toSet());
    final clear = barcodes.scanClear(shared, stopAtFirst: stopAtFirst);
    yield* clear;
    if (formats.contains(CodeFormat.aztec)) yield* AztecScanner().scan(shared);
    if (formats.contains(CodeFormat.maxiCode)) yield* MaxiCodeScanner().scan(shared);
    if (formats.contains(CodeFormat.pdf417)) yield* Pdf417Scanner().scan(shared);
    final markers = formats.whereType<ArucoFormat>().toSet();
    if (markers.isNotEmpty) yield* ArucoScanner(markers).scan(shared);
    if (formats.contains(CodeFormat.dataMatrix)) yield* DataMatrixScanner().scan(shared);
    if (clear.isEmpty) yield* barcodes.scanBlurred(shared, stopAtFirst: stopAtFirst);
    if (formats.contains(CodeFormat.ring)) yield* RingScanner().scan(shared);
  }
}
