import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/prufani_theme.dart';
import 'providers/settings_provider.dart';
import 'features/home/presentation/home_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/loading_screen/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(overrides: [
    selectedHomeCategoryProvider.overrideWith((ref) =>
        prefs.getString('prufani.selectedCategory') ?? 'streamers'),
  ], child: const PrufaniApp()));
}

class PrufaniApp extends ConsumerWidget {
  const PrufaniApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(settingsProvider);
    ref.listen<String?>(selectedHomeCategoryProvider, (previous, next) async {
      if (next != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('prufani.selectedCategory', next);
      }
    });
    return MaterialApp(
      title: 'ПРУФАНИ!',
      debugShowCheckedModeBanner: false,
      theme: buildPrufaniTheme(),
      // Keep a fixed visual style independent of device light/dark theme.
      darkTheme: buildPrufaniTheme(),
      themeMode: ThemeMode.light,
      home: const PrufaniStartupGate(),
    );
  }
}
