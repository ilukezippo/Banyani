import 'package:banyani/services/update_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('update_banner_when_newer_release', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h, update: const UpdateInfo('0.7.0', 'https://x/Banyani-0.7.0.apk'));
    expect(find.byKey(const Key('updateBanner')), findsOneWidget);
    expect(find.textContaining('0.7.0'), findsOneWidget);
  });

  testWidgets('no_banner_when_up_to_date', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    expect(find.byKey(const Key('updateBanner')), findsNothing);
  });

  testWidgets('settings_about_shows_version_and_links', (t) async {
    final h = await setUpHarness();
    await pumpApp(t, h);
    await tapText(t, 'الإعدادات');
    final list = find.byType(Scrollable).last;
    for (final k in ['aboutVersion', 'checkUpdates', 'aboutGithub', 'aboutWebsite']) {
      await t.scrollUntilVisible(find.byKey(Key(k)), 150, scrollable: list);
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    expect(find.textContaining('0.6.1'), findsOneWidget);
  });
}
