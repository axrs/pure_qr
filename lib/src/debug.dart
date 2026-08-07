import 'dart:developer' as dev;

/// Global flag to enable/disable QR debug logging.
/// This should be turned on by the user in addition to [_kDebugMode].
bool qrDebugEnabled = false;

/// Internal constant to mimic Flutter's kDebugMode for pure Dart.
/// It is true if the code is NOT running in AOT mode.
const bool _kDebugMode = !bool.fromEnvironment('dart.vm.product') && !bool.fromEnvironment('dart.vm.profile');

/// Prints a debug message if [qrDebugEnabled] is true and we are in debug mode.
void qrLog(String Function() message) {
  if (_kDebugMode && qrDebugEnabled) {
    // As a debugging utility, printing is OK
    // ignore: avoid_print
    print('[QR] ${message()}');
  }
}

/// A version of qrLog that uses [dev.log] for more structured logging if preferred.
void qrLogVerbose(String message, {Object? error, StackTrace? stackTrace}) {
  if (_kDebugMode && qrDebugEnabled) {
    dev.log(message, name: 'dart_pmqr', error: error, stackTrace: stackTrace);
  }
}
