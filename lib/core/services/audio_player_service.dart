import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../models/audio_teaching.dart';
import 'download_service.dart';
import 'local_store.dart';

/// App-wide player for teachings: queue navigation, background playback,
/// speed and sleep timer. Listening progress is saved in [LocalStore] so
/// playback resumes where it stopped, even offline.
class AudioPlayerService {
  AudioPlayerService._internal() {
    _listenForRecovery();
  }

  static final AudioPlayerService instance = AudioPlayerService._internal();

  // Larger buffers for weak connections: short drops do not interrupt the
  // teaching, and playback resumes only once enough audio is buffered.
  final AudioPlayer _player = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(minutes: 2),
        maxBufferDuration: Duration(minutes: 5),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 10),
        prioritizeTimeOverSizeThresholds: true,
      ),
      darwinLoadControl: DarwinLoadControl(
        preferredForwardBufferDuration: Duration(minutes: 5),
      ),
    ),
  );

  /// Player for Quran recitation. just_audio_background supports a single
  /// active native player, so each player stops the other before starting.
  final AudioPlayer _versePlayer = AudioPlayer();

  List<AudioTeaching> _queue = [];

  // Load-failure recovery. On a load error the native player skips to the
  // next track on its own, and the error only reaches Dart as an uncaught
  // PlatformException (see main.dart) routed to [handleNativePlaybackError].
  // Playback then stays on the failed track and retries it with a growing
  // delay.
  Timer? _retryTimer;
  int? _retryIndex;
  int _retryAttempt = 0;
  final _waitingController = StreamController<bool>.broadcast();

  /// True while a failed track is waiting to be retried.
  Stream<bool> get waitingForRetryStream => _waitingController.stream;
  bool get isWaitingForRetry => _retryIndex != null;

  Timer? _sleepTimer;
  Timer? _sleepTimerTicker;
  DateTime? _sleepTimerEndsAt;
  final _sleepTimerRemainingController =
      StreamController<Duration?>.broadcast();
  StreamSubscription<Duration>? _positionSub;
  int _loadToken = 0;

  AudioPlayer get player => _player;

  /// Call [prepareVersePlayback] before loading a source into it.
  AudioPlayer get versePlayer => _versePlayer;

  /// Stops the teachings player so the verse player can start. The queue
  /// and position are kept.
  Future<void> prepareVersePlayback() => _player.stop();

  Future<void> _releaseVersePlayer() => _versePlayer.stop();

  /// Returns true when [error] is a load failure of the teachings queue,
  /// which is then retried.
  bool handleNativePlaybackError(Object error) {
    if (error is! PlatformException) return false;
    final details = error.details;
    if (details is! Map || !details.containsKey('index')) return false;
    // The error belongs to the verse player when it is active.
    if (_versePlayer.processingState != ProcessingState.idle) return false;
    // Once waiting, keep the same target: later errors come from tracks the
    // native player skipped through. The index in the error details is not
    // reliable, the player's current index is.
    final index = _retryIndex ?? _player.currentIndex;
    if (index == null || index < 0 || index >= _queue.length) return false;
    _waitFor(index);
    // Stopping, rather than seeking back, prevents further auto-advances.
    // The awaited track is then announced again to the UI.
    unawaited(_player.stop().then((_) {
      if (_retryIndex == index) _trackOverride.add(_queue[index]);
    }));
    // Repeated errors must not reset the pending retry, or the delay would
    // never grow.
    _retryTimer ??= _scheduleRetry(index);
    return true;
  }

  void _waitFor(int index) {
    if (_retryIndex != null) return;
    _retryAttempt = 0;
    _retryIndex = index;
    _waitingController.add(true);
  }

  Timer _scheduleRetry(int index) {
    final token = _loadToken;
    final delay = Duration(seconds: [2, 4, 8, 10][_retryAttempt.clamp(0, 3)]);
    _retryAttempt++;
    return Timer(delay, () async {
      _retryTimer = null;
      // Abandon if a new queue was loaded meanwhile.
      if (token != _loadToken || _retryIndex != index) return;
      try {
        // play() alone does not recover a failed source; reload it.
        await _player.setAudioSource(
          _buildSource(_queue),
          initialIndex: index,
          initialPosition: LocalStore.lastPosition(_queue[index].id),
        );
        unawaited(_player.play());
      } catch (_) {
        // Still failing: wait longer, then try again.
      }
      if (token == _loadToken &&
          _retryIndex == index &&
          _player.processingState != ProcessingState.ready) {
        _retryTimer ??= _scheduleRetry(index);
      }
    });
  }

  ConcatenatingAudioSource _buildSource(List<AudioTeaching> queue) {
    return ConcatenatingAudioSource(
      children: queue.map((audio) {
        final localPath = DownloadService.localPathFor(audio.id);
        return localPath != null
            ? AudioSource.uri(Uri.file(localPath), tag: _mediaTag(audio))
            : AudioSource.uri(Uri.parse(audio.audioUrl), tag: _mediaTag(audio));
      }).toList(),
    );
  }

  void _clearRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (_retryIndex != null) {
      _retryIndex = null;
      _waitingController.add(false);
    }
  }

  void _listenForRecovery() {
    _player.processingStateStream.listen((state) {
      // The retried track finally loaded: back to normal.
      if (state == ProcessingState.ready &&
          _retryIndex != null &&
          _player.currentIndex == _retryIndex) {
        _retryAttempt = 0;
        _clearRetry();
      }
    });
  }

  AudioTeaching? get current {
    final index = _player.currentIndex;
    if (index == null || index < 0 || index >= _queue.length) return null;
    return _queue[index];
  }

  /// The active track, including changes made from the notification or the
  /// lock screen, and the track awaited after a load failure.
  Stream<AudioTeaching?> get currentTrackStream => _trackStream.stream;

  final _trackOverride = StreamController<AudioTeaching?>.broadcast();
  late final StreamController<AudioTeaching?> _trackStream = () {
    final controller = StreamController<AudioTeaching?>.broadcast();
    _player.currentIndexStream.listen((index) {
      // Ignore auto-advances while a failed track is awaited.
      if (_retryIndex != null && index != _retryIndex) return;
      controller.add(index == null || index < 0 || index >= _queue.length
          ? null
          : _queue[index]);
    });
    _trackOverride.stream.listen(controller.add);
    return controller;
  }();

  bool get hasNext => _player.hasNext;
  bool get hasPrevious => _player.hasPrevious;

  /// Loads [queue] and plays it from [startIndex]. When calls overlap, only
  /// the latest one takes effect.
  Future<void> playQueue(List<AudioTeaching> queue,
      {required int startIndex}) async {
    if (queue.isEmpty) return;
    _retryAttempt = 0;
    _clearRetry();
    await _releaseVersePlayer();
    if (_sameQueue(queue) && _player.currentIndex == startIndex) {
      await _player.play();
      return;
    }
    final token = ++_loadToken;
    try {
      final resumeAt = LocalStore.lastPosition(queue[startIndex].id);
      await _player.setAudioSource(
        _buildSource(queue),
        initialIndex: startIndex,
        initialPosition: resumeAt,
      );
      if (token != _loadToken) return;
      _queue = queue;
      _trackProgress();
      await _player.play();
    } catch (_) {
      if (token != _loadToken) return;
      // No connection: keep the track and retry until it plays.
      _queue = queue;
      _trackProgress();
      _waitFor(startIndex);
      _trackOverride.add(queue[startIndex]);
      _retryTimer ??= _scheduleRetry(startIndex);
    }
  }

  /// Plays a single teaching, without a queue.
  Future<void> play(AudioTeaching audio) => playQueue([audio], startIndex: 0);

  bool _sameQueue(List<AudioTeaching> other) {
    if (_queue.length != other.length) return false;
    for (var i = 0; i < _queue.length; i++) {
      if (_queue[i].id != other[i].id) return false;
    }
    return true;
  }

  MediaItem _mediaTag(AudioTeaching audio) => MediaItem(
        id: audio.id,
        album: 'Kaddug Seriñ Saam Mbay',
        title: audio.title,
        artist: 'Kaddug Seriñ Saam Mbay',
        artUri: audio.imageUrl != null ? Uri.parse(audio.imageUrl!) : null,
        duration: audio.duration,
      );

  void _trackProgress() {
    _positionSub?.cancel();
    _positionSub = _player.positionStream.listen((position) {
      // Positions reported during a retry belong to skipped tracks.
      if (_retryIndex != null) return;
      final track = current;
      if (track != null) LocalStore.recordProgress(track.id, position);
    });
  }

  Future<void> pause() {
    _clearRetry();
    return _player.pause();
  }

  Future<void> togglePlayPause() async {
    if (_player.playing || isWaitingForRetry) return pause();
    await _releaseVersePlayer();
    await _player.play();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  // An explicit skip replaces any pending retry.
  Future<void> next() async {
    _retryAttempt = 0;
    _clearRetry();
    if (_player.hasNext) await _player.seekToNext();
  }

  Future<void> previous() async {
    _retryAttempt = 0;
    _clearRetry();
    if (_player.hasPrevious) await _player.seekToPrevious();
  }

  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  Future<void> skipForward([Duration by = const Duration(seconds: 15)]) {
    final target = _player.position + by;
    return _player.seek(target);
  }

  Future<void> skipBackward([Duration by = const Duration(seconds: 15)]) {
    final target = _player.position - by;
    return _player.seek(target < Duration.zero ? Duration.zero : target);
  }

  /// Time left on the sleep timer, every second; `null` when none is set.
  Stream<Duration?> get sleepTimerRemainingStream =>
      _sleepTimerRemainingController.stream;

  void setSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    _sleepTimerTicker?.cancel();
    _sleepTimerEndsAt = DateTime.now().add(duration);
    _sleepTimerRemainingController.add(duration);
    _sleepTimer = Timer(duration, () async {
      await _player.pause();
      _clearSleepTimerState();
    });
    _sleepTimerTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final remaining = _sleepTimerEndsAt!.difference(DateTime.now());
      _sleepTimerRemainingController
          .add(remaining > Duration.zero ? remaining : Duration.zero);
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _clearSleepTimerState();
  }

  void _clearSleepTimerState() {
    _sleepTimerTicker?.cancel();
    _sleepTimerTicker = null;
    _sleepTimerEndsAt = null;
    _sleepTimerRemainingController.add(null);
  }

  bool get hasSleepTimer => _sleepTimer?.isActive ?? false;

  void dispose() {
    _sleepTimer?.cancel();
    _sleepTimerTicker?.cancel();
    _sleepTimerRemainingController.close();
    _positionSub?.cancel();
    _player.dispose();
    _versePlayer.dispose();
  }
}
