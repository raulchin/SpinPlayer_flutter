import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/playlists/domain/entities/local_audio_track.dart';

enum EqualizerProfile { normal, rock, pop, electronic, classic, custom }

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
    _restoreLastTrack();
    _player.playbackEventStream.listen(_broadcastPlaybackState);
    _player.durationStream.listen((duration) {
      final item = mediaItem.value;
      if (item != null) mediaItem.add(item.copyWith(duration: duration));
    });
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) skipToNext();
    });
  }

  final AndroidEqualizer _equalizer = AndroidEqualizer();
  late final AudioPlayer _player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
  );
  static const _lastPathKey = 'last_track_path';
  static const _lastTitleKey = 'last_track_title';
  static const _lastArtistKey = 'last_track_artist';

  List<LocalAudioTrack> _tracks = const [];
  int _currentIndex = -1;
  String? _currentQueueId;
  bool _equalizerEnabled = false;
  double _bass = 0;
  double _mid = 0;
  double _treble = 0;
  double _balance = 0;
  EqualizerProfile _equalizerProfile = EqualizerProfile.normal;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  LocalAudioTrack? get currentTrack =>
      _currentIndex >= 0 && _currentIndex < _tracks.length
          ? _tracks[_currentIndex]
          : null;
  List<LocalAudioTrack> get currentQueue => List.unmodifiable(_tracks);
  bool get hasPrevious => _currentIndex > 0;
  bool get hasNext => _currentIndex >= 0 && _currentIndex < _tracks.length - 1;
  bool get repeatOneEnabled => _player.loopMode == LoopMode.one;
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
      {List<LocalAudioTrack>? queueTracks, String? queueId}) async {
    if (queueTracks != null && queueTracks.isNotEmpty) {
      _tracks = queueTracks;
      _currentQueueId = queueId;
      _currentIndex = _tracks.indexWhere((item) => item.path == track.path);
    } else if (_tracks.isEmpty) {
      _tracks = [track];
      _currentQueueId = queueId;
      _currentIndex = 0;
    } else {
      final queueIndex = _tracks.indexWhere((item) => item.path == track.path);
      if (queueIndex != -1) _currentIndex = queueIndex;
    }

    if (_currentIndex == -1) {
      _tracks = [track];
      _currentQueueId = queueId;
      _currentIndex = 0;
    }

    await _playIndex(_currentIndex);
  }

  Future<void> refreshActiveQueue(
      String queueId, List<LocalAudioTrack> tracks) async {
    if (_currentQueueId != queueId || tracks.isEmpty) return;
    final track = currentTrack;
    if (track == null) return;

    final updatedIndex = tracks.indexWhere((item) => item.path == track.path);
    if (updatedIndex == -1) return;

    _tracks = tracks;
    _currentIndex = updatedIndex;
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    _broadcastPlaybackState(_player.playbackEvent);
  }

  @override
  Future<void> play() async {
    if (_player.audioSource == null && currentTrack != null) {
      await _playIndex(_currentIndex, startPlaying: true);
      return;
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> toggleRepeatOne() async {
    await _player.setLoopMode(repeatOneEnabled ? LoopMode.off : LoopMode.one);
    _broadcastPlaybackState(_player.playbackEvent);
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
    await _playIndex(_currentIndex - 1);
  }

  @override
  Future<void> skipToNext() async {
    if (!hasNext) {
      _broadcastPlaybackState(_player.playbackEvent);
      return;
    }
    await _playIndex(_currentIndex + 1);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    await _playIndex(index);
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
      album: 'Dj-Dev SpinPlayer',
      playable: true,
    );
  }

  Future<void> _playIndex(int index, {bool startPlaying = true}) async {
    if (index < 0 || index >= _tracks.length) return;

    _currentIndex = index;
    final nextItem = _toMediaItem(_tracks[_currentIndex]);
    await _saveLastTrack(_tracks[_currentIndex]);
    queue.add(_tracks.map(_toMediaItem).toList(growable: false));
    mediaItem.add(nextItem);
    _broadcastPlaybackState(_player.playbackEvent);

    try {
      await _player.setFilePath(_tracks[_currentIndex].path);
      if (startPlaying) await _player.play();
    } catch (_) {
      playbackState.add(playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        playing: false,
      ));
    }
  }

  Future<void> _restoreLastTrack() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_lastPathKey);
    if (path == null || path.isEmpty) return;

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
      androidNotificationChannelName: 'Dj-Dev SpinPlayer',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: false,
    ),
  );
}
