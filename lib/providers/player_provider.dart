import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../core/services/audio_player_service.dart';
import '../core/services/local_store.dart';
import '../core/services/supabase_service.dart';
import '../core/utils/error_messages.dart';
import '../models/audio_teaching.dart';
import 'history_provider.dart';

final audioPlayerServiceProvider =
    Provider((ref) => AudioPlayerService.instance);

final playerStateStreamProvider = StreamProvider<PlayerState>((ref) {
  return ref.watch(audioPlayerServiceProvider).player.playerStateStream;
});

final positionStreamProvider = StreamProvider<Duration>((ref) {
  return ref.watch(audioPlayerServiceProvider).player.positionStream;
});

final currentTrackProvider = StateProvider<AudioTeaching?>((ref) => null);

/// True while a track that failed to load is waiting to be retried.
final waitingForRetryProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioPlayerServiceProvider).waitingForRetryStream;
});

final playbackSpeedProvider = StateProvider<double>((ref) => 1.0);

final sleepTimerRemainingStreamProvider = StreamProvider<Duration?>((ref) {
  return ref.watch(audioPlayerServiceProvider).sleepTimerRemainingStream;
});

class PlayerController {
  PlayerController(this._ref);
  final Ref _ref;

  AudioPlayerService get _service => _ref.read(audioPlayerServiceProvider);

  bool get hasNext => _service.hasNext;
  bool get hasPrevious => _service.hasPrevious;

  /// Plays [queue] from [startIndex]; next/previous move through it.
  Future<void> playQueueFrom(List<AudioTeaching> queue, int startIndex) async {
    final audio = queue[startIndex];
    // Set before loading so the player screen can show it immediately.
    _ref.read(currentTrackProvider.notifier).state = audio;
    await _service.playQueue(queue, startIndex: startIndex);
    // Play counts are recorded by PlayerQueueSyncController.
  }

  /// Plays a single teaching, without a queue.
  Future<void> playTeaching(AudioTeaching audio) => playQueueFrom([audio], 0);

  Future<void> next() => _service.next();

  Future<void> previous() => _service.previous();

  Future<void> togglePlayPause() => _service.togglePlayPause();

  Future<void> seek(Duration position) => _service.seek(position);

  Future<void> skipForward() => _service.skipForward();

  Future<void> skipBackward() => _service.skipBackward();

  Future<void> setSpeed(double speed) async {
    await _service.setSpeed(speed);
    _ref.read(playbackSpeedProvider.notifier).state = speed;
  }

  void setSleepTimer(Duration duration) => _service.setSleepTimer(duration);

  void cancelSleepTimer() => _service.cancelSleepTimer();
}

final playerControllerProvider = Provider((ref) => PlayerController(ref));

/// Keeps [currentTrackProvider] in sync with the player, including track
/// changes made from the lock screen. Watched once at the app root.
///
/// Also records play counts: once per track and per device
/// ([LocalStore.hasCountedPlay]), while [_lastCountedId] filters repeated
/// events within a session.
class PlayerQueueSyncController {
  PlayerQueueSyncController(this._ref) {
    _sub = _ref
        .read(audioPlayerServiceProvider)
        .currentTrackStream
        .listen((track) {
      if (track == null || track.id == _lastCountedId) return;
      _lastCountedId = track.id;
      _ref.read(currentTrackProvider.notifier).state = track;
      // Refreshes the history screen.
      _ref.read(historyRevisionProvider.notifier).state++;
      if (!LocalStore.hasCountedPlay(track.id)) {
        // Not awaited: the counter must never delay playback.
        unawaited(LocalStore.markPlayCounted(track.id));
        unawaited(SupabaseService.incrementPlayCount(track.id));
      }
    });
  }

  final Ref _ref;
  StreamSubscription<AudioTeaching?>? _sub;
  String? _lastCountedId;

  void dispose() => _sub?.cancel();
}

final playerQueueSyncControllerProvider =
    Provider<PlayerQueueSyncController>((ref) {
  final controller = PlayerQueueSyncController(ref);
  ref.onDispose(controller.dispose);
  return controller;
});

/// Plays [audio] and opens the player screen without waiting for playback
/// to start. [queue] is the list on screen, used for next/previous; errors
/// are reported in a SnackBar.
Future<void> playAndOpen(
  BuildContext context,
  PlayerController controller,
  AudioTeaching audio, {
  List<AudioTeaching>? queue,
}) async {
  final list = queue ?? [audio];
  final index = list.indexWhere((a) => a.id == audio.id);
  final loadFuture = controller.playQueueFrom(list, index < 0 ? 0 : index);
  if (context.mounted) context.push('/player');
  try {
    await loadFuture;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e))),
      );
    }
  }
}
