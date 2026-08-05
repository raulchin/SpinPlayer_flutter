import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/audio/spin_audio_handler.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';

final spinAudioHandlerProvider = Provider<SpinAudioHandler>((ref) {
  throw UnimplementedError(
      'SpinAudioHandler must be overridden at app startup.');
});

final audioPlaybackProvider =
    ChangeNotifierProvider<AudioPlaybackController>((ref) {
  final controller =
      AudioPlaybackController(ref.watch(spinAudioHandlerProvider));
  return controller;
});

class AudioPlaybackController extends ChangeNotifier {
  AudioPlaybackController(this._handler) {
    _handler.playbackState.listen((state) {
      _playing = state.playing;
      notifyListeners();
    });
    _handler.positionStream.listen((position) {
      _position = position;
      notifyListeners();
    });
    _handler.durationStream.listen((duration) {
      _duration = duration ?? Duration.zero;
      notifyListeners();
    });
    _handler.mediaItem.listen((_) => notifyListeners());
  }

  final SpinAudioHandler _handler;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;

  LocalAudioTrack? get currentTrack => _handler.currentTrack;
  List<LocalAudioTrack> get currentQueue => _handler.currentQueue;
  bool get hasPrevious => _handler.hasPrevious;
  bool get hasNext => _handler.hasNext;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get playing => _playing;
  bool get repeatOneEnabled => _handler.repeatOneEnabled;
  bool get equalizerEnabled => _handler.equalizerEnabled;
  EqualizerSettings get equalizerSettings => _handler.equalizerSettings;

  Future<void> playTrack(LocalAudioTrack track,
      {List<LocalAudioTrack>? queue, String? queueId}) async {
    await _ensureNotificationPermission();
    return _handler.playTrack(track, queueTracks: queue, queueId: queueId);
  }

  Future<void> refreshActiveQueue(
      String queueId, List<LocalAudioTrack> queue) async {
    await _handler.refreshActiveQueue(queueId, queue);
    notifyListeners();
  }

  Future<void> playPrevious() => _handler.skipToPrevious();

  Future<void> playNext() => _handler.skipToNext();

  Future<void> togglePlayPause() =>
      _playing ? _handler.pause() : _handler.play();

  Future<void> seek(Duration position) => _handler.seek(position);

  Future<void> toggleRepeatOne() async {
    await _handler.toggleRepeatOne();
    notifyListeners();
  }

  Future<void> toggleEqualizer() async {
    await _handler.toggleEqualizer();
    notifyListeners();
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    await _handler.setEqualizerEnabled(enabled);
    notifyListeners();
  }

  Future<void> setEqualizerLevels({
    double? bass,
    double? mid,
    double? treble,
  }) async {
    await _handler.setEqualizerLevels(bass: bass, mid: mid, treble: treble);
    notifyListeners();
  }

  Future<void> setEqualizerProfile(EqualizerProfile profile) async {
    await _handler.setEqualizerProfile(profile);
    notifyListeners();
  }

  Future<void> setBalance(double balance) async {
    await _handler.setBalance(balance);
    notifyListeners();
  }

  Future<void> _ensureNotificationPermission() async {
    final status = await Permission.notification.status;
    if (status.isDenied) await Permission.notification.request();
  }

  String format(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString();
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
