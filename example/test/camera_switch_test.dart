import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_qr_example/src/camera_switch.dart';

void main() {
  late List<String> log;
  late List<Completer<bool>> opens;
  late CameraSwitch<String, int> camera;

  setUp(() {
    log = [];
    opens = [];
    camera = CameraSwitch(
      open: (mode) async {
        log.add('open $mode');
        opens.add(Completer());
        return await opens.last.future ? 'camera $mode' : null;
      },
      close: (camera) async => log.add('close $camera'),
      onChange: (camera) => log.add('now $camera'),
    );
  });

  test('a pause and a resume during the open do not open a second camera', () async {
    // The dialog for the permission does this on the first start of the app.
    final start = camera.request(720);
    unawaited(camera.request(null));
    unawaited(camera.request(720));
    opens.single.complete(true);
    await start;
    expect(log, ['open 720', 'now camera 720']);
  });

  test('a pause during the open closes the camera after the open', () async {
    final start = camera.request(720);
    unawaited(camera.request(null));
    opens.single.complete(true);
    await start;
    expect(log, ['open 720', 'now null', 'close camera 720']);
  });

  test('a different mode closes the camera before it opens again', () async {
    final start = camera.request(720);
    opens.last.complete(true);
    await start;
    final change = camera.request(1080);
    await pumpEventQueue();
    opens.last.complete(true);
    await change;
    expect(log, ['open 720', 'now camera 720', 'now null', 'close camera 720', 'open 1080', 'now camera 1080']);
  });

  test('a camera that does not open is tried again only after a new request', () async {
    final start = camera.request(720);
    opens.last.complete(false);
    await start;
    expect(log, ['open 720']);
    final again = camera.request(720);
    opens.last.complete(true);
    await again;
    expect(log, ['open 720', 'open 720', 'now camera 720']);
  });
}
