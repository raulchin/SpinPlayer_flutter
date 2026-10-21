import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'replay_gain_reader.dart';
import 'queue_reorder.dart';
import '../../features/playlists/domain/entities/local_audio_track.dart';

enum EqualizerProfile { normal, rock, pop, electronic, classic, custom }

enum SpinRepeatMode { off, all, one }

class EqualizerSettings {
  const EqualizerSettings({
    required this.enabled,
    required this.bass,
    required this.mid,
    required this.treble,
    required this.balance,
    required this.profile,
  });

  final bool enabled;
  final double bass;
  final double mid;
  final double treble;
  final double balance;
  final EqualizerProfile profile;
}

class SpinAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  SpinAudioHandler() {
    unawaited(_prepareNotificationArtwork());
    unawaited(_restoreLastTrack());
    _player.playbackEventStream.listen(_broadcastPlaybackState);
    _player.durationStream.listen((duration) {
      final item = mediaItem.value;
      if (item != null) mediaItem.add(item.copyWith(duration: duration));
    });
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        unawaited(_handlePlaybackCompleted());
      }
    });
    _player.currentIndexStream.listen((index) {
      if (index != null) unawaited(_handleCurrentIndexChanged(index));
    });
    _player.positionStream.listen(_maybeStartAutoFade);
  }

  final AndroidEqualizer _equalizer = AndroidEqualizer();
  final ReplayGainReader _replayGainReader = const ReplayGainReader();
  final OnAudioQuery _audioQuery = OnAudioQuery();
  late final AudioPlayer _player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
  );
  static const _lastPathKey = 'last_track_path';
  static const _lastTitleKey = 'last_track_title';
  static const _lastArtistKey = 'last_track_artist';

  List<LocalAudioTrack> _tracks = const [];
  int _currentIndex = -1;
  String? _currentQueueId;
  Uri? _notificationArtworkUri;
  Future<Uri?>? _notificationArtworkFuture;
  final Map<String, double?> _replayGainCache = {};
  final Map<String, Uri> _trackArtworkUris = {};
  final StreamController<LocalAudioTrack> _trackStartedController =
      StreamController.broadcast();
  ConcatenatingAudioSource? _audioPlaylist;
  int _loadRequest = 0;
  bool _equalizerEnabled = false;
  double _bass = 0;
  double _mid = 0;
  double _treble = 0;
  double _balance = 0;
  EqualizerProfile _equalizerProfile = EqualizerProfile.normal;
  SpinRepeatMode _repeatMode = SpinRepeatMode.off;
  bool _shuffleEnabled = false;
  Duration _crossfadeDuration = Duration.zero;
  bool _autoFadeStarted = false;
  bool _queueMutationInProgress = false;
  int _fadeGeneration = 0;
  Future<void> _sourceOperation = Future.value();

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<LocalAudioTrack> get trackStartedStream =>
      _trackStartedController.stream;
  LocalAudioTrack? get currentTrack =>
      _currentIndex >= 0 && _currentIndex < _tracks.length
          ? _tracks[_currentIndex]
          : null;
  List<LocalAudioTrack> get currentQueue => List.unmodifiable(_tracks);
  bool get hasPrevious =>
      _player.audioSource == null ? _currentIndex > 0 : _player.hasPrevious;
  bool get hasNext => _player.audioSource == null
      ? _currentIndex >= 0 && _currentIndex < _tracks.length - 1
      : _player.hasNext;
  bool get repeatOneEnabled => _player.loopMode == LoopMode.one;
  SpinRepeatMode get repeatMode => _repeatMode;
  bool get shuffleEnabled => _shuffleEnabled;
  Duration get crossfadeDuration => _crossfadeDuration;
  bool get equalizerEnabled => _equalizerEnabled;
  EqualizerSettings get equalizerSettings => EqualizerSettings(
        enabled: _equalizerEnabled,
        bass: _bass,
        mid: _mid,
        treble: _treble,
        balance: _balance,
        profile: _equalizerProfile,
      );

  Future<void> playTrack(LocalAudioTrack track,
      {List<LocalAudioTrack>? queueTracks, String? queueId}) {
    final queueSnapshot = queueTracks == null
        ? null
        : List<LocalAudioTrack>.of(queueTracks, growable: false);
    return _serializeSourceOperation(
      () => _playTrack(
        track,
        queueTracks: queueSnapshot,
        queueId: queueId,
      ),
    );
  }

  Future<void> _playTrack(
    LocalAudioTrack track, {
    List<LocalAudioTrack>? queueTracks,
    String? queueId,
  }) async {
    final requestedQueue = queueTracks == null || queueTracks.isEmpty
        ? null
        : List<LocalAudioTrack>.of(queueTracks);
    final requestedIndex = requestedQueue?.indexWhere(
      (item) => item.path == track.path,
    );
    final canReuseQueue = requestedQueue != null &&
        requestedIndex != -1 &&
        _currentQueueId == queueId &&
        _sameTrackPaths(_tracks, requestedQueue) &&
        _audioPlaylist != null &&
        _player.audioSource != null;

    if (canReuseQueue) {
      _tracks = requestedQueue;
      await _playIndex(requestedIndex!);
      return;
    }

    var canReuseExistingSource = false;
    if (queueTracks != null && queueTracks.isNotEmpty) {
      _tracks = requestedQueue!;
      _currentQueueId = queueId;
      _currentIndex = requestedIndex!;
    } else if (_tracks.isEmpty) {
      _tracks = [track];
      _currentQueueId = queueId;
      _currentIndex = 0;
    } else {
      final queueIndex = _tracks.indexWhere((item) => item.path == track.path);
      if (queueIndex != -1) {
        _currentIndex = queueIndex;
        canReuseExistingSource =
            _audioPlaylist != null && _player.audioSource != null;
      } else {
        _tracks = [track];
        _currentQueueId = queueId;
        _currentIndex = 0;
      }
    }

    if (_currentIndex == -1) {
      _tracks = [track];
      _currentQueueId = queueId;
      _currentIndex = 0;
    }

    if (canReuseExistingSource) {
      await _playIndex(_currentIndex);
      return;
    }
    await _loadQueue(_currentIndex);
  }

  Future<void> refreshActiveQueue(
      String queueId, List<LocalAudioTrack> tracks) {
    final tracksSnapshot = List<LocalAudioTrack>.of(tracks, growable: false);
    return _serializeSourceOperation(
      () => _refreshActiveQueue(queueId, tracksSnapshot),
    );
  }

  Future<void> _refreshActiveQueue(
    String queueId,
    List<LocalAudioTrack> tracks,
  ) async {
    if (_currentQueueId != queueId) return;
    final track = currentTrack;
    if (track == null) return;

    final updatedIndex = tracks.indexWhere((item) => item.path == track.path);
    final updatedTracks = updatedIndex == -1
        ? [
            track,
            ...tracks.where((item) => item.path != track.path),
          ]
        : List<LocalAudioTrack>.of(tracks);
    if (_sameTrackPaths(_tracks, updatedTracks)) {
      _tracks = updatedTracks;
      _currentIndex = updatedTracks.indexWhere(
        (item) => item.path == track.path,
      );
      queue.add(_tracks.map(_toMediaItem).toList(growable: false));
      return;
    }

    await _updateQueueIncrementally(updatedTracks, track.path);
  }

  Future<void> _serializeSourceOperation(
    Future<void> Function() operation,
  ) {
    final result = _sourceOperation.then((_) => operation());
    _sourceOperation = result.then<void>(
      (_) {},
      onError: (_, __) {},
    );
    return result;
  }

  Future<void> removeDeletedTrack(String trackPath) async {
    final removedIndex = _tracks.indexWhere((track) => track.path == trackPath);
    if (removedIndex == -1) return;

    final wasCurrent = removedIndex == _currentIndex;
    if (wasCurrent) await _player.stop();
    _tracks = _tracks.where((track) => track.path != trackPath).toList();

    if (_tracks.isEmpty) {
      _currentIndex = -1;
      queue.add(const []);
      mediaItem.add(null);
      _broadcastPlaybackState(_player.playbackEvent);
      return;
    }

    if (wasCurrent) {
      _currentIndex = removedIndex.clamp(0, _tracks.length - 1);
      await _loadQueue(_currentIndex);
      return;
    }

    if (removedIndex < _currentIndex) _currentIndex -= 1;
    await _replaceQueuePreservingPlayback();
  }

  @override
  Future<void> play() async {
    if (_player.audioSource == null && currentTrack != null) {
      await _playIndex(_currentIndex, startPlaying: true);
      return;
    }
    await _restoreCurrentVolume();
    await _player.play();
  }

  @override
  Future<void> pause() async {
    await _cancelFade();
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    await _cancelFade();
    await _player.seek(position);
  }

  Future<void> toggleRepeatOne() async {
    await setSpinRepeatMode(
      repeatOneEnabled ? SpinRepeatMode.off : SpinRepeatMode.one,
    );
  }

  Future<void> cycleRepeatMode() async {
    final next = switch (_repeatMode) {
      SpinRepeatMode.off => SpinRepeatMode.all,
      SpinRepeatMode.all => SpinRepeatMode.one,
      SpinRepeatMode.one => SpinRepeatMode.off,
    };
    await setSpinRepeatMode(next);
  }

  Future<void> setSpinRepeatMode(SpinRepeatMode mode) async {
    _repeatMode = mode;
    await _player.setLoopMode(switch (mode) {
      SpinRepeatMode.off => LoopMode.off,
      SpinRepeatMode.all => LoopMode.all,
      SpinRepeatMode.one => LoopMode.one,
    });
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) {
    return setSpinRepeatMode(switch (repeatMode) {
      AudioServiceRepeatMode.none => SpinRepeatMode.off,
      AudioServiceRepeatMode.one => SpinRepeatMode.one,
      _ => SpinRepeatMode.all,
    });
  }

  Future<void> toggleShuffle() => setShuffleEnabled(!_shuffleEnabled);

  Future<void> setShuffleEnabled(bool enabled) async {
    if (_shuffleEnabled == enabled) return;
    _shuffleEnabled = enabled;
    if (_shuffleEnabled) await _player.shuffle();
    await _player.setShuffleModeEnabled(_shuffleEnabled);
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) {
    return setShuffleEnabled(shuffleMode != AudioServiceShuffleMode.none);
  }

  void setCrossfadeDuration(Duration duration) {
    _crossfadeDuration = duration;
    if (duration <= Duration.zero) unawaited(_cancelFade());
  }

  Future<void> toggleEqualizer() async {
    await setEqualizerEnabled(!_equalizerEnabled);
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    _equalizerEnabled = enabled;
    await _equalizer.setEnabled(enabled);
    if (enabled) await _applyEqualizerGains();
    _broadcastPlaybackState(_player.playbackEvent);
  }

  Future<void> setEqualizerLevels({
    double? bass,
    double? mid,
    double? treble,
  }) async {
    _bass = (bass ?? _bass).clamp(-1, 1);
    _mid = (mid ?? _mid).clamp(-1, 1);
    _treble = (treble ?? _treble).clamp(-1, 1);
    _equalizerProfile = EqualizerProfile.custom;
    await setEqualizerEnabled(true);
  }

  Future<void> setEqualizerProfile(EqualizerProfile profile) async {
    _equalizerProfile = profile;
    final levels = switch (profile) {
      EqualizerProfile.normal => (0.0, 0.0, 0.0),
      EqualizerProfile.rock => (0.65, -0.18, 0.55),
      EqualizerProfile.pop => (0.28, 0.24, 0.38),
      EqualizerProfile.electronic => (0.78, -0.22, 0.46),
      EqualizerProfile.classic => (0.18, 0.44, 0.22),
      EqualizerProfile.custom => (_bass, _mid, _treble),
    };
    _bass = levels.$1;
    _mid = levels.$2;
    _treble = levels.$3;
    await setEqualizerEnabled(true);
  }

  Future<void> setBalance(double balance) async {
    _balance = balance.clamp(-1, 1);
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> skipToPrevious() async {
    if (!hasPrevious) {
      _broadcastPlaybackState(_player.playbackEvent);
      return;
    }
    await _fadeTransition(_player.seekToPrevious);
  }

  @override
  Future<void> skipToNext() async {
    if (!hasNext) {
      _broadcastPlaybackState(_player.playbackEvent);
      return;
    }
    await _fadeTransition(_player.seekToNext);
  }

  Future<void> _handlePlaybackCompleted() async {
    if (!hasNext) {
      await _player.stop();
      return;
    }

    await _player.stop();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    if (_player.audioSource == null || _audioPlaylist == null) {
      await _loadQueue(index);
      return;
    }
    await _fadeTransition(() => _player.seek(Duration.zero, index: index));
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= _tracks.length || oldIndex == newIndex) {
      return;
    }
    final track = _tracks.removeAt(oldIndex);
    _tracks.insert(newIndex, track);
    await _audioPlaylist?.move(oldIndex, newIndex);
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    final wasCurrent = index == _currentIndex;
    if (wasCurrent) _currentIndex = -1;
    _tracks.removeAt(index);
    await _audioPlaylist?.removeAt(index);
    if (_tracks.isEmpty) {
      _currentIndex = -1;
      mediaItem.add(null);
      await _player.stop();
    } else if (wasCurrent) {
      await _handleCurrentIndexChanged(_player.currentIndex ?? 0);
    }
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  Future<void> addToQueue(LocalAudioTrack track) async {
    if (_tracks.any((item) => item.path == track.path)) return;
    _tracks.add(track);
    await _audioPlaylist?.add(AudioSource.file(track.path, tag: track));
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> removeQueueItem(MediaItem mediaItem) async {
    final index = _tracks.indexWhere((track) => track.path == mediaItem.id);
    if (index != -1) await removeQueueItemAt(index);
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    return super.stop();
  }

  MediaItem _toMediaItem(LocalAudioTrack track) {
    return MediaItem(
      id: track.path,
      title: track.title,
      artist: track.artist,
      album: track.album,
      artUri: _trackArtworkUris[track.path] ?? _notificationArtworkUri,
      playable: true,
      duration: track.durationMs > 0
          ? Duration(milliseconds: track.durationMs)
          : null,
      genre: track.genre,
      extras: {
        if (track.year != null) 'year': track.year,
        if (track.trackNumber != null) 'trackNumber': track.trackNumber,
      },
    );
  }

  Future<Uri?> _prepareNotificationArtwork() {
    return _notificationArtworkFuture ??= _copyNotificationArtwork();
  }

  Future<Uri?> _copyNotificationArtwork() async {
    try {
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/spinplayer_notification_art.png');
      if (!await file.exists()) {
        final data = await rootBundle.load('assets/images/logo_dj_dev.png');
        await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
      _notificationArtworkUri = file.uri;
      return _notificationArtworkUri;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadQueue(int index, {bool startPlaying = true}) async {
    if (index < 0 || index >= _tracks.length) return;

    final request = ++_loadRequest;
    _fadeGeneration += 1;
    _autoFadeStarted = false;
    _currentIndex = index;
    final track = _tracks[index];
    final nextItem = _toMediaItem(track);
    mediaItem.add(nextItem);
    _broadcastPlaybackState(_player.playbackEvent);

    try {
      await _applyCachedReplayGainVolume(track);
      final playlist = ConcatenatingAudioSource(
        useLazyPreparation: true,
        children: [
          for (final queueTrack in _tracks)
            AudioSource.file(queueTrack.path, tag: queueTrack),
        ],
      );
      _audioPlaylist = playlist;
      await _player.setAudioSource(playlist, initialIndex: index);
      if (request != _loadRequest) return;
      if (startPlaying) unawaited(_player.play());
      queue.add(_tracks.map(_toMediaItem).toList(growable: false));
      unawaited(_saveLastTrack(track));
      _trackStartedController.add(track);
      unawaited(_prepareTrackArtwork(track));
      if (!_replayGainCache.containsKey(track.path)) {
        unawaited(_readAndApplyReplayGain(track, request));
      }
    } catch (error, stackTrace) {
      if (request != _loadRequest) return;
      debugPrint('Could not play ${track.path}: $error\n$stackTrace');
      playbackState.add(playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        playing: false,
      ));
    }
  }

  Future<void> _playIndex(int index, {bool startPlaying = true}) async {
    if (index < 0 || index >= _tracks.length) return;
    if (_audioPlaylist == null || _player.audioSource == null) {
      await _loadQueue(index, startPlaying: startPlaying);
      return;
    }
    await _player.seek(Duration.zero, index: index);
    if (startPlaying) unawaited(_player.play());
  }

  Future<void> _handleCurrentIndexChanged(int index) async {
    if (_queueMutationInProgress) return;
    if (index < 0 || index >= _tracks.length || index == _currentIndex) return;
    _currentIndex = index;
    _autoFadeStarted = false;
    _fadeGeneration += 1;
    final track = _tracks[index];
    final request = ++_loadRequest;
    mediaItem.add(_toMediaItem(track));
    unawaited(_saveLastTrack(track));
    _trackStartedController.add(track);
    unawaited(_prepareTrackArtwork(track));
    if (_crossfadeDuration > Duration.zero) {
      await _player.setVolume(0);
      await _fadeVolume(0, _targetVolumeFor(track), _crossfadeDuration);
    } else {
      await _applyCachedReplayGainVolume(track);
    }
    if (!_replayGainCache.containsKey(track.path)) {
      unawaited(_readAndApplyReplayGain(track, request));
    }
    _broadcastPlaybackState(_player.playbackEvent);
  }

  Future<void> _fadeTransition(Future<void> Function() transition) async {
    final duration = _crossfadeDuration;
    if (duration > Duration.zero && _player.playing) {
      await _fadeVolume(_player.volume, 0, duration ~/ 2);
    }
    await transition();
    if (!_player.playing) unawaited(_player.play());
  }

  Future<void> _fadeVolume(
    double from,
    double to,
    Duration duration,
  ) async {
    final generation = ++_fadeGeneration;
    if (duration <= Duration.zero) {
      await _player.setVolume(to);
      return;
    }
    const steps = 12;
    final delay = duration ~/ steps;
    for (var step = 1; step <= steps; step++) {
      if (generation != _fadeGeneration) return;
      final value = from + ((to - from) * step / steps);
      await _player.setVolume(value.clamp(0, 1));
      await Future<void>.delayed(delay);
    }
  }

  void _maybeStartAutoFade(Duration position) {
    if (_crossfadeDuration <= Duration.zero ||
        _autoFadeStarted ||
        !_player.playing ||
        _repeatMode == SpinRepeatMode.one ||
        !hasNext) {
      return;
    }
    final duration = _player.duration;
    if (duration == null) return;
    final remaining = duration - position;
    if (remaining > Duration.zero && remaining <= _crossfadeDuration) {
      _autoFadeStarted = true;
      unawaited(_fadeVolume(_player.volume, 0, remaining));
    }
  }

  Future<void> _cancelFade() async {
    _fadeGeneration += 1;
    _autoFadeStarted = false;
    await _restoreCurrentVolume();
  }

  Future<void> _restoreCurrentVolume() async {
    final track = currentTrack;
    await _player.setVolume(track == null ? 1 : _targetVolumeFor(track));
  }

  Future<void> _replaceQueuePreservingPlayback() async {
    if (_tracks.isEmpty) {
      _audioPlaylist = null;
      queue.add(const []);
      await _player.stop();
      return;
    }
    final wasPlaying = _player.playing;
    final position = _player.position;
    final playlist = ConcatenatingAudioSource(
      useLazyPreparation: true,
      children: [
        for (final track in _tracks) AudioSource.file(track.path, tag: track),
      ],
    );
    _audioPlaylist = playlist;
    await _player.setAudioSource(
      playlist,
      initialIndex: _currentIndex.clamp(0, _tracks.length - 1),
      initialPosition: position,
    );
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    if (wasPlaying) unawaited(_player.play());
    _broadcastPlaybackState(_player.playbackEvent);
  }

  Future<void> _updateQueueIncrementally(
    List<LocalAudioTrack> updatedTracks,
    String currentPath,
  ) async {
    final playlist = _audioPlaylist;
    if (playlist == null || _player.audioSource == null) {
      _tracks = updatedTracks;
      _currentIndex = updatedTracks.indexWhere(
        (track) => track.path == currentPath,
      );
      await _replaceQueuePreservingPlayback();
      return;
    }

    final workingTracks = List<LocalAudioTrack>.of(_tracks);
    final singleMove = detectSingleQueueMove(
      workingTracks.map((track) => track.path).toList(growable: false),
      updatedTracks.map((track) => track.path).toList(growable: false),
    );
    _queueMutationInProgress = true;
    try {
      if (singleMove != null) {
        await playlist.move(singleMove.from, singleMove.to);
      } else {
        for (var targetIndex = 0;
            targetIndex < updatedTracks.length;
            targetIndex++) {
          final target = updatedTracks[targetIndex];
          if (targetIndex < workingTracks.length &&
              workingTracks[targetIndex].path == target.path) {
            workingTracks[targetIndex] = target;
            continue;
          }

          final existingIndex = workingTracks.indexWhere(
            (item) => item.path == target.path,
            targetIndex,
          );
          if (existingIndex == -1) {
            workingTracks.insert(targetIndex, target);
            await playlist.insert(
              targetIndex,
              AudioSource.file(target.path, tag: target),
            );
          } else {
            final moved = workingTracks.removeAt(existingIndex);
            workingTracks.insert(targetIndex, moved);
            await playlist.move(existingIndex, targetIndex);
            workingTracks[targetIndex] = target;
          }
        }

        while (workingTracks.length > updatedTracks.length) {
          final lastIndex = workingTracks.length - 1;
          workingTracks.removeAt(lastIndex);
          await playlist.removeAt(lastIndex);
        }
      }
    } finally {
      _queueMutationInProgress = false;
    }

    _tracks = updatedTracks;
    _currentIndex = updatedTracks.indexWhere(
      (track) => track.path == currentPath,
    );
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  bool _sameTrackPaths(
    List<LocalAudioTrack> first,
    List<LocalAudioTrack> second,
  ) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index].path != second[index].path) return false;
    }
    return true;
  }

  Future<void> _prepareTrackArtwork(LocalAudioTrack track) async {
    final mediaStoreId = track.mediaStoreId;
    if (mediaStoreId == null || _trackArtworkUris.containsKey(track.path)) {
      return;
    }
    try {
      final bytes = await _audioQuery.queryArtwork(
        mediaStoreId,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: 600,
        quality: 85,
      );
      if (bytes == null || bytes.isEmpty) return;
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/artwork_$mediaStoreId.jpg');
      await file.writeAsBytes(bytes, flush: true);
      _trackArtworkUris[track.path] = file.uri;
      if (currentTrack?.path == track.path) {
        mediaItem.add(_toMediaItem(track));
      }
    } catch (_) {
      // Embedded artwork is optional; keep the application artwork as fallback.
    }
  }

  Future<void> _restoreLastTrack() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_lastPathKey);
    if (path == null || path.isEmpty) return;
    if (_tracks.isNotEmpty) return;
    if (!await File(path).exists()) {
      await Future.wait([
        prefs.remove(_lastPathKey),
        prefs.remove(_lastTitleKey),
        prefs.remove(_lastArtistKey),
      ]);
      return;
    }

    final track = LocalAudioTrack(
      path: path,
      title: prefs.getString(_lastTitleKey) ?? path.split('/').last,
      artist: prefs.getString(_lastArtistKey) ?? 'Archivo local',
    );

    _tracks = [track];
    _currentIndex = 0;
    queue.add([_toMediaItem(track)]);
    mediaItem.add(_toMediaItem(track));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  Future<void> _saveLastTrack(LocalAudioTrack track) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastPathKey, track.path);
    await prefs.setString(_lastTitleKey, track.title);
    await prefs.setString(_lastArtistKey, track.artist);
  }

  Future<void> _applyCachedReplayGainVolume(LocalAudioTrack track) async {
    await _player.setVolume(_targetVolumeFor(track));
  }

  double _targetVolumeFor(LocalAudioTrack track) {
    final gainDb = _replayGainCache[track.path];
    if (gainDb == null) return 1;
    // ReplayGain is expressed in dB. Keep the player at or below 1.0 to avoid
    // clipping while still reducing tracks mastered too loud.
    return math.pow(10, gainDb / 20).toDouble().clamp(0.35, 1.0);
  }

  Future<void> _readAndApplyReplayGain(
    LocalAudioTrack track,
    int request,
  ) async {
    try {
      final gainDb = await _replayGainReader.readTrackGainDb(track.path);
      _replayGainCache[track.path] = gainDb;
      if (request != _loadRequest || currentTrack?.path != track.path) return;
      await _applyCachedReplayGainVolume(track);
    } catch (error, stackTrace) {
      _replayGainCache[track.path] = null;
      debugPrint(
        'Could not read ReplayGain for ${track.path}: $error\n$stackTrace',
      );
    }
  }

  Future<void> _applyEqualizerGains() async {
    try {
      final parameters = await _equalizer.parameters.timeout(
        const Duration(milliseconds: 900),
      );
      final maxGain = parameters.maxDecibels;
      final minGain = parameters.minDecibels;
      for (final band in parameters.bands) {
        final frequency = band.centerFrequency;
        final level = switch (frequency) {
          < 250 => _bass,
          < 4000 => _mid,
          _ => _treble,
        };
        final gain = level >= 0 ? level * maxGain : level * -minGain;
        await band.setGain(gain.clamp(minGain, maxGain));
      }
    } catch (_) {
      // Some Android devices do not expose equalizer bands until playback starts.
    }
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: _mapProcessingState(_player.processingState),
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _currentIndex >= 0 ? _currentIndex : null,
        repeatMode: switch (_repeatMode) {
          SpinRepeatMode.off => AudioServiceRepeatMode.none,
          SpinRepeatMode.all => AudioServiceRepeatMode.all,
          SpinRepeatMode.one => AudioServiceRepeatMode.one,
        },
        shuffleMode: _shuffleEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  AudioProcessingState _mapProcessingState(ProcessingState state) {
    return switch (state) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
  }
}

Future<SpinAudioHandler> initSpinAudioService() {
  return AudioService.init<SpinAudioHandler>(
    builder: SpinAudioHandler.new,
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.djdev.spinplayer.playback',
      androidNotificationChannelName: 'SpinPlayer',
      androidNotificationIcon: 'mipmap/ic_launcher',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: false,
    ),
  );
}
