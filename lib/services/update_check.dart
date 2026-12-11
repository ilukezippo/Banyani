import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

const repoUrl = 'https://github.com/ilukezippo/Banyani';
const websiteUrl = 'https://ilukezippo.github.io/';
const _latestApi = 'https://api.github.com/repos/ilukezippo/Banyani/releases/latest';

class UpdateInfo {
  final String version;
  final String downloadUrl;
  const UpdateInfo(this.version, this.downloadUrl);
}

List<int>? _parts(String v) {
  final m = RegExp(r'^v?(\d+(?:\.\d+)*)').firstMatch(v.trim());
  return m?.group(1)!.split('.').map(int.parse).toList();
}

/// True when [tag] (e.g. "v0.7.0") is a higher version than [current].
bool isNewer(String tag, String current) {
  final a = _parts(tag), b = _parts(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

typedef Fetch = Future<String> Function(String url);

Future<String> _httpFetch(String url) async {
  final r = await http
      .get(Uri.parse(url), headers: {'Accept': 'application/vnd.github+json'})
      .timeout(const Duration(seconds: 10));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  return r.body;
}

/// Asks GitHub for the latest release; null when up to date or unreachable.
Future<UpdateInfo?> checkForUpdate(
    {required String currentVersion, Fetch fetch = _httpFetch}) async {
  try {
    final j = jsonDecode(await fetch(_latestApi)) as Map<String, dynamic>;
    final tag = j['tag_name'] as String? ?? '';
    if (!isNewer(tag, currentVersion)) return null;
    final assets = (j['assets'] as List? ?? []).cast<Map<String, dynamic>>();
    final apk = assets
        .where((a) => (a['name'] as String? ?? '').endsWith('.apk'))
        .firstOrNull;
    return UpdateInfo(tag.replaceFirst('v', ''),
        apk?['browser_download_url'] as String? ?? j['html_url'] as String? ?? repoUrl);
  } catch (_) {
    return null;
  }
}

final appVersionProvider = FutureProvider<String>(
    (ref) async => (await PackageInfo.fromPlatform()).version);

/// Checked once per app start.
final updateProvider = FutureProvider<UpdateInfo?>((ref) async {
  final v = await ref.watch(appVersionProvider.future);
  return checkForUpdate(currentVersion: v);
});
