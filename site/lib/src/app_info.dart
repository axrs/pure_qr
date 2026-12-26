import 'dart:convert';

/// The signed APK of the example app that the page offers, with the digests that a person can compare.
final class AppInfo {
  /// Creates the information of an APK.
  const AppInfo({
    required this.file,
    required this.version,
    required this.bytes,
    required this.sha256,
    required this.sha512,
    required this.certificate,
  });

  /// The name of the APK file, next to the page.
  final String file;

  /// The version of the app, for example `1.0.0`.
  final String version;

  /// The size of the file.
  final int bytes;

  /// The SHA-256 digest of the file, in hexadecimal digits.
  final String sha256;

  /// The SHA-512 digest of the file, in hexadecimal digits.
  final String sha512;

  /// The SHA-256 digest of the certificate that signed the app, in hexadecimal digits.
  final String certificate;

  /// Reads the text that [toJson] gives, or returns `null` if it is not valid.
  static AppInfo? parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    return switch (json) {
      {
        'file': final String file,
        'version': final String version,
        'bytes': final int bytes,
        'sha256': final String sha256,
        'sha512': final String sha512,
        'certificate': final String certificate,
      } =>
        AppInfo(file: file, version: version, bytes: bytes, sha256: sha256, sha512: sha512, certificate: certificate),
      _ => null,
    };
  }

  /// Returns the information as JSON text.
  String toJson() => const JsonEncoder.withIndent('  ').convert({
    'file': file,
    'version': version,
    'bytes': bytes,
    'sha256': sha256,
    'sha512': sha512,
    'certificate': certificate,
  });

  /// The size of the file for a person, for example `19.2 MB`.
  String get size => '${(bytes / 1e6).toStringAsFixed(1)} MB';
}

/// Returns the digest of the certificate from the output of `apksigner verify --print-certs`, or `null`.
String? certificateOf(String output) =>
    RegExp('certificate SHA-256 digest: ([0-9a-f]{64})').firstMatch(output)?.group(1);

/// Returns the name of the signer from the output of `apksigner verify --print-certs`, or `null`.
String? signerOf(String output) => RegExp('certificate DN: (.*)').firstMatch(output)?.group(1)?.trim();

/// Returns the digest from the output of `sha256sum`, `sha512sum` or `certutil`, or `null`.
///
/// The first two write a backslash before the digest if the path has one. The last one has the digest on its own line.
String? digestOf(String output) => RegExp(r'^\\?([0-9a-f]{64,128})\s', multiLine: true).firstMatch(output)?.group(1);
