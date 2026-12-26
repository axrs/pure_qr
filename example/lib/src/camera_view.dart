import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import 'scan_controller.dart';

/// The camera preview with the boxes of [painter] on it, or a message if the camera cannot start.
class CameraView extends StatelessWidget {
  /// Creates the view of the camera of [controller].
  const CameraView({required this.controller, required this.painter, super.key});

  /// The controller of the camera.
  final ScanController controller;

  /// Draws on the preview.
  final CustomPainter painter;

  @override
  Widget build(BuildContext context) {
    final camera = controller.camera;
    if (controller.error case final error?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
    final previewSize = camera?.value.previewSize;
    if (camera == null || !camera.value.isInitialized || previewSize == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // The preview size is for the sensor, which is in landscape. The screen is in portrait.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize.height,
          height: previewSize.width,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(camera),
              RepaintBoundary(child: CustomPaint(painter: painter)),
            ],
          ),
        ),
      ),
    );
  }
}
