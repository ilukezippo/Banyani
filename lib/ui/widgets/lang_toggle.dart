import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';

class LangToggle extends ConsumerWidget {
  const LangToggle({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(settingsProvider).locale.languageCode;
    return TextButton(
      onPressed: () => ref
          .read(settingsProvider.notifier)
          .setLang(lang == 'ar' ? 'en' : 'ar'),
      child: Text(lang == 'ar' ? 'English' : 'عربي'),
    );
  }
}
