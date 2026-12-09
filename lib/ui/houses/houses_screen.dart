import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../widgets/lang_toggle.dart';

String roleLabel(BuildContext c, Role r) => c.t(r.name);

Future<String?> askText(BuildContext context, String title,
    {String? initial}) async {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: Text(c.t('cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(
                c, ctl.text.trim().isEmpty ? null : ctl.text.trim()),
            child: Text(c.t('save'))),
      ],
    ),
  );
}

class HousesScreen extends ConsumerWidget {
  const HousesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final houses = ref.watch(myHousesProvider).value ?? const [];
    final invites = ref.watch(myInvitesProvider).value ?? const [];
    final selected = ref.watch(selectedHouseIdProvider);
    final actor = ref.watch(actorProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('myHouses')),
        actions: [
          const LangToggle(),
          IconButton(
            tooltip: context.t('signOut'),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepoProvider).signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_home_outlined),
        label: Text(context.t('newHouse')),
        onPressed: () async {
          final name = await askText(context, context.t('houseName'));
          if (name == null) return;
          final id = await ref.read(housesRepoProvider)!.createHouse(name);
          ref.read(selectedHouseIdProvider.notifier).select(id);
        },
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (actor != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(actor.email,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          if (!ref.watch(emailVerifiedProvider))
            Card(
              key: const Key('verifyBanner'),
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.mark_email_unread_outlined),
                    const SizedBox(width: 8),
                    Expanded(child: Text(context.t('verifyEmail'))),
                  ]),
                  Wrap(spacing: 8, children: [
                    TextButton(
                      onPressed: () async {
                        await guarded(context,
                            () => ref.read(authRepoProvider).resendVerification());
                        if (context.mounted) snack(context, context.t('sent'));
                      },
                      child: Text(context.t('resend')),
                    ),
                    FilledButton.tonal(
                      onPressed: () async {
                        final ok = await ref.read(authRepoProvider).refreshVerified();
                        if (!ok && context.mounted) {
                          snack(context, context.t('notVerifiedYet'));
                        }
                      },
                      child: Text(context.t('iVerified')),
                    ),
                  ]),
                ]),
              ),
            ),
          if (invites.isNotEmpty) ...[
            Text(context.t('invites'),
                style: Theme.of(context).textTheme.titleMedium),
            for (final i in invites)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(i.houseName),
                  subtitle: Text(roleLabel(context, i.role)),
                  trailing: Wrap(spacing: 4, children: [
                    TextButton(
                        onPressed: () => ref.read(inviteRepoProvider)!.decline(i),
                        child: Text(context.t('decline'))),
                    FilledButton(
                        onPressed: () async {
                          await ref.read(inviteRepoProvider)!.accept(i);
                          ref
                              .read(selectedHouseIdProvider.notifier)
                              .select(i.houseId);
                        },
                        child: Text(context.t('accept'))),
                  ]),
                ),
              ),
            const SizedBox(height: 16),
          ],
          if (houses.isEmpty && invites.isEmpty)
            EmptyState(icon: Icons.home_work_outlined, text: context.t('noHouses')),
          for (final h in houses)
            Card(
              child: ListTile(
                leading: Icon(h.id == selected ? Icons.home : Icons.home_outlined),
                title: Text(h.name),
                subtitle: Text(roleLabel(context, h.roleOf(actor?.uid ?? '') ?? Role.viewer)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    ref.read(selectedHouseIdProvider.notifier).select(h.id),
              ),
            ),
        ],
      ),
    );
  }
}
