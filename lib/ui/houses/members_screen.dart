import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import 'houses_screen.dart';

final _houseInvitesProvider = StreamProvider<List<Invite>>((ref) {
  final h = ref.watch(currentHouseProvider);
  final r = ref.watch(inviteRepoProvider);
  return h == null || r == null ? Stream.value(const []) : r.forHouse(h.id);
});

class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final house = ref.watch(currentHouseProvider);
    final me = ref.watch(actorProvider);
    if (house == null || me == null) return const Scaffold(body: Loading());
    final isOwner = house.ownerUid == me.uid;
    final invites = isOwner
        ? ref.watch(_houseInvitesProvider).value ?? const []
        : const <Invite>[];
    final repo = ref.read(housesRepoProvider)!;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('members'))),
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.person_add_alt),
              label: Text(context.t('invite')),
              onPressed: () => _invite(context, ref, house),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final e in house.members.entries)
            Card(
              child: ListTile(
                leading: Icon(e.value == Role.owner
                    ? Icons.verified_user
                    : e.value == Role.editor
                        ? Icons.edit
                        : Icons.visibility),
                title: Text(house.memberEmails[e.key] ?? e.key,
                    textDirection: TextDirection.ltr),
                subtitle: Text(roleLabel(context, e.value)),
                trailing: isOwner && e.value != Role.owner
                    ? PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'remove') {
                            if (await confirm(context, context.t('removeMember'))) {
                              await repo.removeMember(house.id, e.key);
                            }
                          } else {
                            await repo.setRole(house.id, e.key, Role.values.byName(v));
                          }
                        },
                        itemBuilder: (c) => [
                          PopupMenuItem(value: 'editor', child: Text(c.t('editor'))),
                          PopupMenuItem(value: 'viewer', child: Text(c.t('viewer'))),
                          PopupMenuItem(value: 'remove', child: Text(c.t('removeMember'))),
                        ],
                      )
                    : null,
              ),
            ),
          if (invites.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(context.t('pendingInvites'),
                style: Theme.of(context).textTheme.titleMedium),
            for (final i in invites)
              ListTile(
                leading: const Icon(Icons.schedule_send_outlined),
                title: Text(i.email, textDirection: TextDirection.ltr),
                subtitle: Text(roleLabel(context, i.role)),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => ref.read(inviteRepoProvider)!.cancel(i),
                ),
              ),
          ],
          const SizedBox(height: 24),
          if (!isOwner)
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(context.t('leaveHouse')),
              onPressed: () async {
                if (!await confirm(context, context.t('leaveHouse'))) return;
                await repo.leave(house.id);
                ref.read(selectedHouseIdProvider.notifier).select(null);
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
          if (isOwner)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error),
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(context.t('deleteHouse')),
              onPressed: () async {
                if (!await confirm(context, context.t('deleteHouseConfirm'))) return;
                await repo.deleteHouse(house.id);
                ref.read(selectedHouseIdProvider.notifier).select(null);
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _invite(BuildContext context, WidgetRef ref, House house) async {
    final email = TextEditingController();
    var role = Role.editor;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(c.t('invite')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const Key('inviteEmail'),
              controller: email,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: c.t('email')),
            ),
            const SizedBox(height: 12),
            SegmentedButton<Role>(
              segments: [
                ButtonSegment(value: Role.editor, label: Text(c.t('editor'))),
                ButtonSegment(value: Role.viewer, label: Text(c.t('viewer'))),
              ],
              selected: {role},
              onSelectionChanged: (s) => set(() => role = s.first),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(c.t('cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(c, email.text.contains('@')),
                child: Text(c.t('invite'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(inviteRepoProvider)!.send(house, email.text, role);
    if (context.mounted) snack(context, context.t('inviteSent'));
  }
}
