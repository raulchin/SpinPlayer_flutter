import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/audio/spin_audio_handler.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import 'driving_mode_provider.dart';
import 'player_preferences_provider.dart';

final spinAudioHandlerProvider = Provider<SpinAudioHandler>((ref) {
  throw UnimplementedError(
      'SpinAudioHandler must be overridden at app startup.');
});

final audioPlaybackProvider =
    ChangeNotifierProvider<AudioPlaybackController>((ref) {
  final controller =
      AudioPlaybackController(ref.watch(spinAudioHandlerProvider), ref);
  controller.setCrossfadeDuration(
    Duration(
      seconds: ref.read(playerPreferencesProvider).crossfadeSeconds,
    ),
  );
  ref.listen<PlayerPreferences>(playerPreferencesProvider, (_, next) {
    controller.setCrossfadeDuration(
      Duration(seconds: next.crossfadeSeconds),
    );
  });
  return controller;
});

class AudioPlaybackController extends ChangeNotifier {
  AudioPlaybackController(this._handler, this._ref) {
    unawaited(_ensureNotificationPermission());
    _subscriptions.add(_handler.playbackState.listen((state) {
      if (_playing == state.playing) return;
      _playing = state.playing;
      notifyListeners();
    }));
    _subscriptions.add(_handler.positionStream.listen((position) {
      if (_position == position) return;
      _position = position;
      notifyListeners();
    }));
    _subscriptions.add(_handler.durationStream.listen((duration) {
      final updatedDuration = duration ?? Duration.zero;
      if (_duration == updatedDuration) return;
      _duration = updatedDuration;
      notifyListeners();
    }));
    _subscriptions.add(_handler.mediaItem.listen((_) => notifyListeners()));
    _subscriptions.add(_handler.trackStartedStream.listen((track) {
      unawaited(_ref.read(libraryProvider.notifier).recordPlayback(track));
    }));
  }

  final SpinAudioHandler _handler;
  final Ref _ref;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  int _queueVersion = 0;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  LocalAudioTrack? get currentTrack => _handler.currentTrack;
  List<LocalAudioTrack> get currentQueue => _handler.currentQueue;
  bool get hasPrevious => _handler.hasPrevious;
  bool get hasNext => _handler.hasNext;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get playing => _playing;
  int get queueVersion => _queueVersion;
  bool get repeatOneEnabled => _handler.repeatOneEnabled;
  SpinRepeatMode get repeatMode => _handler.repeatMode;
  bool get shuffleEnabled => _handler.shuffleEnabled;
  Duration get crossfadeDuration => _handler.crossfadeDuration;
  bool get equalizerEnabled => _handler.equalizerEnabled;
  EqualizerSettings get equalizerSettings => _handler.equalizerSettings;

  Future<void> playTrack(LocalAudioTrack track,
      {List<LocalAudioTrack>? queue, String? queueId}) async {
    await _handler.playTrack(track, queueTracks: queue, queueId: queueId);
    _queueVersion += 1;
    notifyListeners();
  }

  Future<void> refreshActiveQueue(
      String queueId, List<LocalAudioTrack> queue) async {
    await _handler.refreshActiveQueue(queueId, queue);
    _queueVersion += 1;
    notifyListeners();
  }

  Future<void> removeDeletedTrack(String trackPath) async {
    await _handler.removeDeletedTrack(trackPath);
    _queueVersion += 1;
    notifyListeners();
  }

  Future<void> playPrevious() => _handler.skipToPrevious();

  Future<void> playNext() => _handler.skipToNext();

  Future<void> play() async {
    if (_playing || _handler.playbackState.value.playing) return;
    final started = Completer<void>();
    final subscription = _handler.playbackState.listen((state) {
      if (state.playing && !started.isCompleted) started.complete();
    });
    try {
      unawaited(Future<void>.sync(_handler.play).then<void>((_) {
        if (!started.isCompleted) started.complete();
      }, onError: (Object error, StackTrace stackTrace) {
        if (!started.isCompleted) {
          started.completeError(error, stackTrace);
        } else {
          debugPrint('Playback failed after starting: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
      }));
      await started.future;
    } finally {
      unawaited(subscription.cancel());
    }
  }

  Future<void> pause() async {
    if (!_playing && !_handler.playbackState.value.playing) return;
    await _handler.pause();
  }

  Future<void> togglePlayPause() =>
      _playing ? _handler.pause() : _handler.play();

  Future<void> seek(Duration position) => _handler.seek(position);

  Future<void> toggleRepeatOne() async {
    await _handler.toggleRepeatOne();
    notifyListeners();
  }

  Future<void> cycleRepeatMode() async {
    await _handler.cycleRepeatMode();
    notifyListeners();
  }

  Future<void> setRepeatMode(SpinRepeatMode mode) async {
    if (repeatMode == mode) return;
    await _handler.setSpinRepeatMode(mode);
    notifyListeners();
  }

  Future<void> setShuffleEnabled(bool enabled) async {
    if (shuffleEnabled == enabled) return;
    await _handler.setShuffleEnabled(enabled);
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    await _handler.toggleShuffle();
    notifyListeners();
  }

  void setCrossfadeDuration(Duration duration) {
    _handler.setCrossfadeDuration(duration);
    notifyListeners();
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    final operation = _handler.reorderQueue(oldIndex, newIndex);
    _queueVersion += 1;
    notifyListeners();
    await operation;
    notifyListeners();
  }

  Future<void> removeQueueItem(int index) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    final operation = _handler.removeQueueItemAt(index);
    _queueVersion += 1;
    notifyListeners();
    await operation;
    notifyListeners();
  }

  Future<void> addToQueue(LocalAudioTrack track) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.addToQueue(track);
    _queueVersion += 1;
    notifyListeners();
  }

  Future<void> playQueueItem(int index) => _handler.skipToQueueItem(index);

  Future<void> toggleEqualizer() async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.toggleEqualizer();
    notifyListeners();
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.setEqualizerEnabled(enabled);
    notifyListeners();
  }

  Future<void> setEqualizerLevels({
    double? bass,
    double? mid,
    double? treble,
  }) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.setEqualizerLevels(bass: bass, mid: mid, treble: treble);
    notifyListeners();
  }

  Future<void> setEqualizerProfile(EqualizerProfile profile) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.setEqualizerProfile(profile);
    notifyListeners();
  }

  Future<void> setBalance(double balance) async {
    ensureDrivingActionsAllowed(_ref.read(drivingModeProvider));
    await _handler.setBalance(balance);
    notifyListeners();
  }

  Future<void> _ensureNotificationPermission() async {
    final status = await Permission.notification.status;
    if (status.isDenied) await Permission.notification.request();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  String format(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString();
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
