import 'package:pure_qr_site/src/app_info.dart';
import 'package:test/test.dart';

void main() {
  final digest = 'ab' * 32;

  test('parse reads the text of toJson', () {
    final info = AppInfo(
      file: 'app.apk',
      version: '1.2.3',
      bytes: 20146034,
      sha256: digest,
      sha512: digest * 2,
      certificate: digest,
    );
    final copy = AppInfo.parse(info.toJson())!;
    expect(copy.toJson(), info.toJson());
    expect(copy.size, '20.1 MB');
  });

  test('parse gives null for a text that is not the information of an app', () {
    expect(AppInfo.parse('<!DOCTYPE html>'), isNull);
    expect(AppInfo.parse('{"file": "app.apk"}'), isNull);
  });

  test('the digests come from the output of the tools', () {
    expect(digestOf('$digest *app.apk\n'), digest);
    expect(digestOf('\\$digest *C:\\\\app.apk\n'), digest);
    expect(digestOf('SHA256 hash of app.apk:\r\n$digest\r\nCertUtil: done.\r\n'), digest);
    expect(digestOf('sha256sum: app.apk: No such file'), isNull);
    final output =
        'Signer #1 certificate DN: CN=Android Debug, O=Android, C=US\r\n'
        'Signer #1 certificate SHA-256 digest: $digest\r\n';
    expect(certificateOf(output), digest);
    expect(signerOf(output), 'CN=Android Debug, O=Android, C=US');
    expect(certificateOf('DOES NOT VERIFY'), isNull);
  });
}
