import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/prufani_theme.dart';
import '../../../providers/settings_provider.dart';

class PrufaniSettingsScreen extends ConsumerStatefulWidget {
  const PrufaniSettingsScreen({super.key});

  @override
  ConsumerState<PrufaniSettingsScreen> createState() =>
      _PrufaniSettingsScreenState();
}

class _PrufaniSettingsScreenState extends ConsumerState<PrufaniSettingsScreen> {
  bool _saving = false;

  Future<void> _save(Future<void> Function() change) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await change();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить настройку.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      backgroundColor: PrufaniColors.cream,
      appBar: AppBar(title: const Text('Настройки')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: settings.when(
              loading: () => const CircularProgressIndicator(),
              error: (_, __) => FilledButton(
                onPressed: () => ref.invalidate(settingsProvider),
                child: const Text('Повторить загрузку'),
              ),
              data: (data) {
                final controls = ref.read(settingsProvider.notifier);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Card(
                      color: PrufaniColors.lavender,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(children: [
                          Image.asset(PrufaniAssets.bulb, width: 52, height: 52),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text('Звук и вибрация',
                                style: Theme.of(context).textTheme.titleLarge),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      color: Colors.white,
                      child: Column(children: [
                        SwitchListTile(
                          secondary: Icon(data.soundEnabled
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded),
                          title: const Text('Звуки игры'),
                          subtitle: const Text('Нажатия и ошибки'),
                          value: data.soundEnabled,
                          onChanged: _saving
                              ? null
                              : (_) => _save(controls.toggleSound),
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        SwitchListTile(
                          secondary: const Icon(Icons.vibration_rounded),
                          title: const Text('Вибрация'),
                          subtitle: const Text('Клетки, буквы и подсказки'),
                          value: data.vibrationEnabled,
                          onChanged: _saving
                              ? null
                              : (_) => _save(controls.toggleVibration),
                        ),
                      ]),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
