import 'package:banyani/services/update_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newer_version_detected', () {
    expect(isNewer('v0.6.2', '0.6.1'), isTrue);
    expect(isNewer('v0.7.0', '0.6.9'), isTrue);
    expect(isNewer('v1.0', '0.9.9'), isTrue);
  });
  test('same_or_older_not_newer', () {
    expect(isNewer('v0.6.1', '0.6.1'), isFalse);
    expect(isNewer('v0.6.0', '0.6.1'), isFalse);
    expect(isNewer('garbage', '0.6.1'), isFalse);
    expect(isNewer('v1.0', '0.6.1'), isTrue);
    expect(isNewer('v1.0', '1.0.0'), isFalse);
  });
  test('parse_latest_release_picks_apk', () async {
    final info = await checkForUpdate(
      currentVersion: '0.6.1',
      fetch: (_) async => '{"tag_name":"v0.7.0","html_url":"https://github.com/ilukezippo/Banyani/releases/tag/v0.7.0",'
          '"assets":[{"name":"Banyani-0.7.0.apk","browser_download_url":"https://x/Banyani-0.7.0.apk"}]}',
    );
    expect(info!.version, '0.7.0');
    expect(info.downloadUrl, 'https://x/Banyani-0.7.0.apk');
  });
  test('no_update_when_current', () async {
    final info = await checkForUpdate(
        currentVersion: '0.7.0',
        fetch: (_) async => '{"tag_name":"v0.7.0","html_url":"h","assets":[]}');
    expect(info, isNull);
  });
  test('network_error_means_no_update', () async {
    final info = await checkForUpdate(
        currentVersion: '0.6.1', fetch: (_) async => throw Exception('offline'));
    expect(info, isNull);
  });
}
