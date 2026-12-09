import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  Future<void> seedInvite(Harness h) => h.db.doc('invites/x_me@x.com').set({
        'houseId': 'x', 'houseName': 'بيت أخوي', 'email': 'me@x.com',
        'role': 'editor', 'invitedBy': 'u9', 'status': 'pending',
      });

  testWidgets('unverified_user_sees_verify_banner_not_invites', (t) async {
    final h = await setUpHarness(verified: false, withHouse: false);
    await seedInvite(h);
    await pumpApp(t, h);
    expect(find.byKey(const Key('verifyBanner')), findsOneWidget);
    expect(find.text('بيت أخوي'), findsNothing);
  });

  testWidgets('verified_user_sees_invites', (t) async {
    final h = await setUpHarness(verified: true, withHouse: false);
    await seedInvite(h);
    await pumpApp(t, h);
    expect(find.byKey(const Key('verifyBanner')), findsNothing);
    expect(find.text('بيت أخوي'), findsOneWidget);
  });
}
