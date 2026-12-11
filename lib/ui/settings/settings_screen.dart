import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/house_repo.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/providers.dart';
import '../../domain/export_xlsx.dart';
import '../../services/share_service.dart';
import '../../services/update_check.dart';
import '../../domain/models.dart';
import '../../l10n/strings.dart';
import '../common.dart';
import '../houses/houses_screen.dart';
import '../houses/members_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final house = ref.watch(currentHouseProvider);
    final me = ref.watch(actorProvider);
    final role = ref.watch(myRoleProvider);
    final isOwner = house != null && me != null && house.ownerUid == me.uid;
    final n = ref.read(settingsProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        _header(context, context.t('house')),
        ListTile(
          leading: const Icon(Icons.home_outlined),
          title: Text(house?.name ?? ''),
          subtitle: role == null ? null : Text(roleLabel(context, role)),
          trailing: isOwner ? const Icon(Icons.edit_outlined) : null,
          onTap: isOwner
              ? () async {
                  final name = await askText(context, context.t('rename'),
                      initial: house.name);
                  if (name != null) {
                    await ref.read(housesRepoProvider)!.rename(house.id, name);
                  }
                }
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.group_outlined),
          title: Text(context.t('members')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const MembersScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.category_outlined),
          title: Text(context.t('categories')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
        ListTile(
          key: const Key('exportExcel'),
          leading: const Icon(Icons.table_view_outlined),
          title: Text(context.t('exportExcel')),
          subtitle: Text(context.t('exportHint')),
          onTap: () async {
            final data = ref.read(houseDataProvider);
            if (data == null || house == null) return;
            final lang = S.of(context).lang;
            final bytes = buildExportXlsx(data, houseName: house.name, lang: lang);
            final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
            final safe = house.name.replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '');
            await guarded(context, () => ref.read(shareFileProvider)(bytes, '$safe $stamp.xlsx'));
          },
        ),
        ListTile(
          leading: const Icon(Icons.history),
          title: Text(context.t('auditLog')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AuditScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.swap_horiz),
          title: Text(context.t('switchHouse')),
          onTap: () => ref.read(selectedHouseIdProvider.notifier).select(null),
        ),
        _header(context, context.t('settings')),
        SwitchListTile(
          key: const Key('remindersSwitch'),
          secondary: const Icon(Icons.notifications_outlined),
          title: Text(context.t('reminders')),
          subtitle: Text(context.t('remindersHint')),
          value: ref.watch(remindersEnabledProvider),
          onChanged: (v) => ref.read(remindersEnabledProvider.notifier).set(v),
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(context.t('language')),
          trailing: SegmentedButton<String>(
            key: const Key('langSwitch'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'ar', label: Text('عربي')),
              ButtonSegment(value: 'en', label: Text('EN')),
            ],
            selected: {settings.locale.languageCode},
            onSelectionChanged: (s) => n.setLang(s.first),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.dark_mode_outlined),
          title: Text(context.t('theme')),
          subtitle: SegmentedButton<ThemeMode>(
            key: const Key('themeSwitch'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.light, label: Text(context.t('light'))),
              ButtonSegment(value: ThemeMode.dark, label: Text(context.t('dark'))),
              ButtonSegment(value: ThemeMode.system, label: Text(context.t('system'))),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (s) => n.setTheme(s.first),
          ),
        ),
        _header(context, context.t('about')),
        ListTile(
          key: const Key('aboutVersion'),
          leading: const Icon(Icons.info_outline),
          title: Text(context.t('appName')),
          subtitle: Text('${context.t('version')} ${ref.watch(appVersionProvider).value ?? ''}'),
        ),
        ListTile(
          key: const Key('checkUpdates'),
          leading: const Icon(Icons.system_update_outlined),
          title: Text(context.t('checkUpdates')),
          onTap: () async {
            ref.invalidate(updateProvider);
            final u = await ref.read(updateProvider.future);
            if (!context.mounted) return;
            if (u == null) {
              snack(context, context.t('upToDate'));
            } else {
              await openLink(u.downloadUrl);
            }
          },
        ),
        ListTile(
          key: const Key('aboutGithub'),
          leading: const Icon(Icons.code),
          title: Text(context.t('sourceCode')),
          onTap: () => openLink(repoUrl),
        ),
        ListTile(
          key: const Key('aboutWebsite'),
          leading: const Icon(Icons.apps),
          title: Text(context.t('moreApps')),
          subtitle: const Text('ilukezippo.github.io', textDirection: TextDirection.ltr),
          onTap: () => openLink(websiteUrl),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: Text(context.t('signOut')),
          subtitle: Text(me?.email ?? '', textDirection: TextDirection.ltr),
          onTap: () async {
            ref.read(selectedHouseIdProvider.notifier).select(null);
            await ref.read(authRepoProvider).signOut();
          },
        ),
      ],
    );
  }

  Widget _header(BuildContext context, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(t,
            style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold)),
      );
}

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider).value ?? const [];
    final canWrite = ref.watch(canWriteProvider);
    final repo = ref.read(houseRepoProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('categories'))),
      floatingActionButton: canWrite
          ? FloatingActionButton(
              key: const Key('addCategory'),
              onPressed: () async {
                final name = await askText(context, context.t('newCategory'));
                if (name != null) {
                  await repo!.saveCategory(Category(id: newId(), name: name));
                }
              },
              child: const Icon(Icons.add))
          : null,
      body: ListView(children: [
        for (final c in cats)
          ListTile(
            title: Text(c.name),
            onTap: canWrite
                ? () async {
                    final name =
                        await askText(context, context.t('rename'), initial: c.name);
                    if (name != null) {
                      await repo!.saveCategory(Category(id: c.id, name: name));
                    }
                  }
                : null,
            trailing: canWrite
                ? IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (!await confirm(context, context.t('deleteConfirm'))) return;
                      if (context.mounted) {
                        await guarded(context, () => repo!.deleteCategory(c.id),
                            errors: {'category-in-use': 'categoryInUse'});
                      }
                    })
                : null,
          ),
      ]),
    );
  }
}

class AuditScreen extends ConsumerWidget {
  const AuditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(auditProvider).value ?? const [];
    final house = ref.watch(currentHouseProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('auditLog'))),
      body: ListView.separated(
        itemCount: entries.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final e = entries[i];
          final who = (house?.memberEmails[e.uid] ?? e.userEmail).split('@').first;
          return ListTile(
            leading: Icon(switch (e.action) {
              'create' => Icons.add_circle_outline,
              'delete' => Icons.remove_circle_outline,
              _ => Icons.edit_outlined,
            }),
            title: Text(e.summary),
            subtitle: Text('$who · ${fmtDate(context, e.at)}'),
          );
        },
      ),
    );
  }
}
