import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'settings_provider.g.dart';

class SettingsData {
  final bool soundEnabled;
  final bool musicEnabled;
  final bool vibrationEnabled;

  SettingsData({
    required this.soundEnabled,
    required this.musicEnabled,
    this.vibrationEnabled = true,
  });

  SettingsData copyWith({
    bool? soundEnabled,
    bool? musicEnabled,
    bool? vibrationEnabled,
  }) {
    return SettingsData(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    );
  }
}

@riverpod
class Settings extends _$Settings {
  @override
  Future<SettingsData> build() async {
    final prefs = await SharedPreferences.getInstance();

    return SettingsData(
      soundEnabled: prefs.getBool('soundEnabled') ?? true,
      musicEnabled: prefs.getBool('musicEnabled') ?? true,
      vibrationEnabled: prefs.getBool('vibrationEnabled') ?? true,
    );
  }

  Future<void> toggleSound() async {
    final current = state.valueOrNull;
    if (current == null) return;

    final newValue = !current.soundEnabled;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool('soundEnabled', newValue)) {
      throw StateError('Sound preference was not saved');
    }

    state = AsyncValue.data(current.copyWith(soundEnabled: newValue));
  }

  Future<void> toggleMusic() async {
    final current = state.valueOrNull;
    if (current == null) return;

    final newValue = !current.musicEnabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musicEnabled', newValue);

    state = AsyncValue.data(current.copyWith(musicEnabled: newValue));
  }

  Future<void> toggleVibration() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final enabled = !current.vibrationEnabled;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool('vibrationEnabled', enabled)) {
      throw StateError('Vibration preference was not saved');
    }
    state = AsyncValue.data(current.copyWith(vibrationEnabled: enabled));
  }
}
