import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/scan_controller.dart';
import 'src/scanner_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PureQrExampleApp());
}

/// An app that reads QR codes from the camera with pure_qr.
class PureQrExampleApp extends StatefulWidget {
  /// Creates the app.
  const PureQrExampleApp({super.key});

  @override
  State<PureQrExampleApp> createState() => _PureQrExampleAppState();
}

class _PureQrExampleAppState extends State<PureQrExampleApp> with WidgetsBindingObserver {
  final ScanController _controller = ScanController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android stops the camera of an app in the background, so close it and open it again.
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        unawaited(_controller.pause());
      case AppLifecycleState.detached || AppLifecycleState.hidden:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'pure_qr',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4285F4), brightness: Brightness.dark),
    ),
    home: ScannerPage(controller: _controller),
  );
}
