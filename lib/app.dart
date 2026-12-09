import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/providers.dart';
import 'ui/auth/auth_screen.dart';
import 'ui/houses/houses_screen.dart';
import 'ui/shell.dart';

// Palette: warm sand + deep slate, a nod to concrete and blueprints.
const _seed = Color(0xFFB4683A);

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

class BanyaniApp extends ConsumerWidget {
  const BanyaniApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Banyani',
      debugShowCheckedModeBanner: false,
      locale: settings.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: settings.themeMode,
      home: const RootGate(),
    );
  }
}

/// Signed out → auth; no house selected → houses; else the main shell.
class RootGate extends ConsumerWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authUserProvider);
    if (user.isLoading && !user.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (user.value == null) return const AuthScreen();
    final houses = ref.watch(myHousesProvider);
    if (!houses.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final house = ref.watch(currentHouseProvider);
    if (house == null) return const HousesScreen();
    return const Shell();
  }
}
