import 'package:pure_qr/src/code_frame.dart';
import 'package:pure_qr/src/code_reader.dart';
import 'package:pure_qr/src/debug.dart';
import 'package:pure_qr/src/decode_options.dart';
import 'package:pure_qr/src/decode_result.dart';
import 'package:pure_qr/src/decoder_state.dart';
import 'package:pure_qr/src/detector.dart';
import 'package:pure_qr/src/image.dart';
import 'package:pure_qr/src/pattern.dart';
import 'package:pure_qr/src/trio_search.dart';
import 'package:pure_qr/src/variants.dart';

/// Finds all the codes of one image.
///
/// The scanner reads the image in different forms, because a code can be clear in one form and not in another.
final class FrameScanner {
  /// Creates a scanner for one image. The scan writes to the buffers of a state.
  FrameScanner(this._image, {required this._options, required this._state});

  final QrImage _image;
  final QrDecodeOptions _options;
  final QrDecoderState _state;

  /// The positions of the codes that the scanner found.
  final List<CodeFrame> _frames = [];

  /// Finds the codes one after the other. The scanner looks for the next code only when the caller needs it.
  Iterable<QrDecodeResult> scan() sync* {
    for (final variant in variantsOf(_image, state: _state)) {
      for (final trio in searchTrios(variant.bitmap, isFree: (pattern) => _isFree(pattern.scaledBy(variant.scale)))) {
        final result = _tryRead(variant, trio);
        if (result != null) yield result;
      }
    }
  }

  /// Returns `true` if [pattern] is not in a code that the scanner found.
  bool _isFree(Pattern pattern) => !_frames.any((frame) => frame.contains((x: pattern.x, y: pattern.y)));

  QrDecodeResult? _tryRead(Variant variant, FinderPoints trio) {
    for (final sample in sampleTrio(variant.bitmap, trio, buffers: buffersOf(_state))) {
      final points = [for (final point in sample.points) point.scaledBy(variant.scale)];
      final result = _tryReadCode((bits: sample.bits, points: points));
      if (result != null) return result;
    }
    return null;
  }

  QrDecodeResult? _tryReadCode(DetectedCode code) {
    try {
      final result = readCode(_image, _options, code);
      _frames.add(CodeFrame.of(code));
      return result;
    } on Exception catch (error) {
      // The three patterns are not one code, or the code has too many errors.
      qrLog(() => 'FrameScanner: skipping undecodable trio ($error)');
      return null;
    }
  }
}
