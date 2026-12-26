/// Opens and closes a camera, one operation at a time.
///
/// Android refuses to open a camera that is already open. The dialog for the permission sends the app to the background and
/// back while the camera opens, so two requests can come at the same time. This class remembers only the last request, and
/// completes the operation that runs before it starts the next one.
class CameraSwitch<C extends Object, M extends Object> {
  /// Creates a switch with the function [_open], which opens a camera with a mode, and the function [_close].
  ///
  /// If [_open] cannot open the camera, it must release what it has, and return `null`.
  CameraSwitch({required this._open, required this._close, required this._onChange});

  final Future<C?> Function(M mode) _open;
  final Future<void> Function(C camera) _close;
  final void Function(C? camera) _onChange;

  C? _camera;
  M? _mode;
  M? _wanted;
  Future<void>? _work;

  /// Opens the camera with [mode], or closes it if [mode] is `null`.
  ///
  /// If the camera is open with the same mode, nothing changes. The future completes when the camera agrees with the last
  /// request.
  Future<void> request(M? mode) {
    _wanted = mode;
    return _work ??= _agree().whenComplete(() => _work = null);
  }

  Future<void> _agree() async {
    M? tried;
    while (_mode != _wanted) {
      if (_camera case final camera?) {
        _camera = null;
        _mode = null;
        _onChange(null);
        await _close(camera);
        continue;
      }
      final mode = _wanted;
      // Do not try a mode that failed again, until there is a new request.
      if (mode == null || mode == tried) return;
      tried = mode;
      final camera = await _open(mode);
      if (camera == null) continue;
      _camera = camera;
      _mode = mode;
      if (_wanted == mode) _onChange(camera);
    }
  }
}
