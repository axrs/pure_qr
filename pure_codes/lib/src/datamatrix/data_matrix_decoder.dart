import 'package:pure_codes/src/core/image.dart';
import 'package:pure_codes/src/core/image_check.dart';
import 'package:pure_codes/src/core/result.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_result.dart';
import 'package:pure_codes/src/datamatrix/data_matrix_scanner.dart';
import 'package:pure_codes/src/shared_image.dart';

/// Reads Data Matrix codes from the pixels of an image.
abstract final class DataMatrixDecoder {
  /// Reads all the Data Matrix codes in [image], or only the first one if [stopAtFirst] is `true`.
  ///
  /// The list is empty if the image has no code that the decoder can read. The result is a [CodeFailure] with
  /// [CodeFailureReason.invalidImage] if the data of the image is too short, and with
  /// [CodeFailureReason.imageTooSmall] if the image is too small.
  static CodeResult<List<DataMatrixResult>> decode(CodeImage image, {bool stopAtFirst = false}) {
    if (failureOfImage<List<DataMatrixResult>>(image) case final failure?) return failure;
    final codes = DataMatrixScanner().scan(SharedImage(image));
    return CodeSuccess([...stopAtFirst ? codes.take(1) : codes]);
  }
}
