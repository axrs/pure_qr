package dev.axrs.pure_qr_example

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "pure_qr_example/turn").setStreamHandler(TurnStream(this))
        MethodChannel(messenger, "pure_qr_example/lens").setMethodCallHandler { call, result ->
            if (call.method == "focal") result.success(focalOfBackCamera(this)) else result.notImplemented()
        }
    }
}
