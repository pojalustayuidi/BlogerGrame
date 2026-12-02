import 'package:flutter/services.dart';

class PrufaniGameFeedback {
  const PrufaniGameFeedback({this.soundEnabled, this.vibrationEnabled});

  final bool Function()? soundEnabled;
  final bool Function()? vibrationEnabled;

  Future<void> selectedCell() => _vibrate(HapticFeedback.selectionClick);

  Future<void> tappedLetter() async {
    await _sound(SystemSoundType.click);
    await _vibrate(HapticFeedback.selectionClick);
  }

  Future<void> confirmedLetter() => _vibrate(HapticFeedback.lightImpact);

  Future<void> rejectedLetter({required bool lostLife}) async {
    await _sound(SystemSoundType.alert);
    await _vibrate(
        lostLife ? HapticFeedback.heavyImpact : HapticFeedback.mediumImpact);
  }

  Future<void> revealedHint() => _vibrate(HapticFeedback.lightImpact);

  Future<void> _sound(SystemSoundType type) => _quiet(() async {
        if (soundEnabled?.call() ?? true) await SystemSound.play(type);
      });

  Future<void> _vibrate(Future<void> Function() action) => _quiet(() async {
        if (vibrationEnabled?.call() ?? true) await action();
      });

  Future<void> _quiet(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Feedback is optional and must never interrupt a turn.
    }
  }
}
