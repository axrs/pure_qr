import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pure_qr/pure_qr.dart';

/// Returns the pixels of [image] as RGBA bytes, with no padding.
Uint8List rgbaOf(QrResultImage image) {
  final QrResultImage(:width, :height, :data, :format, :bytesPerRow, :pixelStride) = image;
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * bytesPerRow + x * pixelStride;
      final o = (y * width + x) * 4;
      if (format == QrResultImageFormat.rgba) {
        rgba.setRange(o, o + 3, data, i);
      } else {
        // A binary pixel is 1 for black. A grayscale pixel is its brightness.
        final value = format == QrResultImageFormat.binary ? (data[i] == 0 ? 255 : 0) : data[i];
        rgba.fillRange(o, o + 3, value);
      }
      rgba[o + 3] = 255;
    }
  }
  return rgba;
}

/// Shows the image of a result. The pixels stay sharp when the view is larger than the image.
class ResultImageView extends StatefulWidget {
  /// Creates a view of [image].
  const ResultImageView({required this.image, this.size = 176, this.filterQuality = FilterQuality.none, super.key});

  /// The image of the result.
  final QrResultImage image;

  /// The width and the height of the view, or `null` for the area that the parent gives.
  final double? size;

  /// The quality when the view is smaller or larger than the image.
  final FilterQuality filterQuality;

  @override
  State<ResultImageView> createState() => _ResultImageViewState();
}

class _ResultImageViewState extends State<ResultImageView> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ResultImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _load();
  }

  void _load() {
    final image = widget.image;
    ui.decodeImageFromPixels(rgbaOf(image), image.width, image.height, ui.PixelFormat.rgba8888, (decoded) {
      if (!mounted) return decoded.dispose();
      setState(() {
        _image?.dispose();
        _image = decoded;
      });
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: _image == null
        ? const ColoredBox(color: Colors.white)
        : RawImage(image: _image, fit: BoxFit.contain, filterQuality: widget.filterQuality),
  );
}
