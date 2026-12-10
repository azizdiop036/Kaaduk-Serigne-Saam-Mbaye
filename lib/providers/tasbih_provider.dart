import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibration/vibration.dart';

import '../core/services/audio_player_service.dart';
import '../core/services/local_store.dart';
import '../core/web/web_click.dart';

const List<String> dhikrPresets = [
  LocalStore.defaultDhikr, // سبحان الله
  'الحمد لله',
  'الله أكبر',
  'لا إله إلا الله',
  'أستغفر الله',
];

const List<int> tasbihGoals = [33, 100, 300, 500, 1000];

final tasbihRevisionProvider = StateProvider<int>((ref) => 0);

final tasbihCountProvider = Provider<int>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.tasbihCountForToday();
});

final tasbihCurrentDhikrProvider = Provider<String>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.currentDhikr();
});

final tasbihGoalProvider = Provider<int>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.currentGoal();
});

final tasbihHistoryProvider = Provider<List<Map>>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.tasbihSessionHistory();
});

final tasbihSoundEnabledProvider = Provider<bool>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.tasbihSoundEnabled();
});

final tasbihVibrationEnabledProvider = Provider<bool>((ref) {
  ref.watch(tasbihRevisionProvider);
  return LocalStore.tasbihVibrationEnabled();
});

/// Pre-loaded players for the tap click.
///
/// Uses `audioplayers` rather than `just_audio` on purpose: a second
/// `just_audio` player would take over the media notification owned by the
/// teachings player. `SystemSound` is not an option either, as it is muted
/// on many Android devices. An [ap.AudioPool] avoids reloading the asset on
/// every tap, which a single re-triggered player cannot do reliably.
final _tasbihClickPoolProvider = FutureProvider<ap.AudioPool>((ref) async {
  // Fast tapping is the normal use case, so keep several voices ready.
  final pool = await ap.AudioPool.create(
    source: ap.AssetSource('sounds/tasbih_click_v2.wav'),
    maxPlayers: 8,
    minPlayers: 6,
    playerMode: ap.PlayerMode.lowLatency,
    // A UI click must not request audio focus: with the default `gain`,
    // each tap ducks the previous one. Android only, since on iOS this
    // would also drop the teachings player from the lock screen.
    audioContext: defaultTargetPlatform == TargetPlatform.android
        ? ap.AudioContextConfig(
            focus: ap.AudioContextConfigFocus.mixWithOthers,
          ).build()
        : null,
  );
  ref.onDispose(pool.dispose);
  return pool;
});

class TasbihController {
  TasbihController(this._ref) {
    if (kIsWeb) {
      // Flutter web serves assets under assets/<asset key>.
      unawaited(WebClick.preload('assets/assets/sounds/tasbih_click_v2.wav'));
      return;
    }
    // Warm up the pool so it is ready before the first tap.
    _ref.read(_tasbihClickPoolProvider);
  }
  final Ref _ref;

  /// Loops a silent clip while the screen is open.
  ///
  /// Android releases the audio output shortly after each short click and
  /// rebuilds it on the next one; when the rebuild is late, the click is
  /// lost. A silent track in the same format as the click keeps the output
  /// open. It loops in low-latency mode (SoundPool), which loops without
  /// stopping the output: MediaPlayer restarts it at each loop on some
  /// devices.
  ap.AudioPlayer? _keepAlive;

  Future<void> startKeepAlive() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _keepAlive != null ||
        !LocalStore.tasbihSoundEnabled()) {
      return;
    }
    final player = ap.AudioPlayer();
    _keepAlive = player;
    try {
      await player.setAudioContext(ap.AudioContextConfig(
        focus: ap.AudioContextConfigFocus.mixWithOthers,
      ).build());
      await player.setReleaseMode(ap.ReleaseMode.loop);
      await player.play(
        ap.AssetSource('sounds/tasbih_keepalive_silence.wav'),
        mode: ap.PlayerMode.lowLatency,
      );
    } catch (_) {
      // Best effort: clicks still play without it, only less reliably.
    }
  }

  Future<void> stopKeepAlive() async {
    final player = _keepAlive;
    _keepAlive = null;
    if (player == null) return;
    try {
      await player.stop();
      await player.dispose();
    } catch (_) {}
  }

  // Vibration capabilities do not change at runtime; query them once.
  Future<bool>? _hasVibrator;
  Future<bool>? _hasAmplitudeControl;

  // Taps are not debounced, so increments can overlap. Chaining them keeps
  // the read-modify-write of the counter sequential and no tap is lost.
  Future<void> _writeQueue = Future.value();

  Future<void> increment() async {
    // The click plays first, outside the queue, so it never lags behind the
    // tap. It is skipped while a teaching is playing.
    final teachingPlaying = AudioPlayerService.instance.player.playing;
    if (kIsWeb) {
      if (LocalStore.tasbihSoundEnabled() && !teachingPlaying) WebClick.play();
    } else if (LocalStore.tasbihSoundEnabled() && !teachingPlaying) {
      try {
        // Awaited so that taps made while the pool loads still click.
        final ap.AudioPool pool =
            await _ref.read(_tasbihClickPoolProvider.future);
        // In low-latency mode the pool does not reclaim players by itself:
        // stop() must be called once the clip ends, otherwise each tap
        // creates a new player and the click drifts behind the taps.
        unawaited(
          pool.start(volume: 1.0).then((stop) {
            Future.delayed(const Duration(milliseconds: 150), stop);
          }),
        );
      } catch (_) {
        // The counter must keep working even if the sound fails.
      }
    }
    final previous = _writeQueue;
    final completer = Completer<void>();
    _writeQueue = completer.future;
    await previous;
    try {
      await _doIncrement();
    } finally {
      completer.complete();
    }
  }

  Future<void> _doIncrement() async {
    await LocalStore.incrementTasbih();
    if (LocalStore.tasbihVibrationEnabled()) {
      final count = LocalStore.tasbihCountForToday();
      final goal = LocalStore.currentGoal();
      final remaining = goal - count;
      // Stronger vibration over the last 5 taps before the goal.
      final nearGoal = goal > 0 && remaining >= 0 && remaining < 5;
      if (kIsWeb) {
        // Shorter pulses are not felt on some phones.
        WebClick.vibrate(nearGoal ? 350 : 70);
      } else if (nearGoal) {
        await _vibrate(duration: 350, amplitude: 255);
      } else {
        await _vibrate(duration: 60, amplitude: 180);
      }
    }
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  /// Drives the vibration motor directly. HapticFeedback depends on the
  /// system touch-feedback settings and is barely noticeable, or silent, on
  /// many Samsung devices.
  Future<void> _vibrate({required int duration, required int amplitude}) async {
    try {
      _hasVibrator ??= Vibration.hasVibrator();
      if (await _hasVibrator!) {
        _hasAmplitudeControl ??= Vibration.hasAmplitudeControl();
        final hasAmplitude = await _hasAmplitudeControl!;
        unawaited(Vibration.vibrate(
          duration: duration,
          amplitude: hasAmplitude ? amplitude : -1,
        ));
        return;
      }
    } catch (_) {
      // Falls back to the system haptics below.
    }
    HapticFeedback.mediumImpact();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    await LocalStore.setTasbihSoundEnabled(enabled);
    enabled ? await startKeepAlive() : await stopKeepAlive();
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  Future<void> setVibrationEnabled(bool enabled) async {
    await LocalStore.setTasbihVibrationEnabled(enabled);
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  Future<void> undo() async {
    await LocalStore.undoTasbih();
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  Future<void> reset() async {
    await LocalStore.resetTasbihToday();
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  Future<void> setDhikr(String dhikr) async {
    await LocalStore.setCurrentDhikr(dhikr);
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }

  Future<void> setGoal(int goal) async {
    await LocalStore.setCurrentGoal(goal);
    _ref.read(tasbihRevisionProvider.notifier).state++;
  }
}

final tasbihControllerProvider = Provider((ref) => TasbihController(ref));
