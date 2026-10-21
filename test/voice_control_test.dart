import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:dj_dev_spinplayer/app/spin_player_app.dart';
import 'package:dj_dev_spinplayer/core/audio/spin_audio_handler.dart';
import 'package:dj_dev_spinplayer/core/voice/voice_platform.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/audio_player_provider.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/driving_mode_provider.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/voice_control_provider.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/local_audio_track.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/user_playlist.dart';
import 'package:dj_dev_spinplayer/features/playlists/presentation/providers/playlists_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _track = LocalAudioTrack(
  title: 'Cancion de prueba',
  artist: 'Artista de prueba',
  path: '/test/voice.mp3',
);

void main() {
  const permissionChannel =
      MethodChannel('flutter.baseflow.com/permissions/methods');
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: true,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
      if (call.method == 'checkPermissionStatus') return 1;
      return <int, int>{};
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, null);
  });

  Future<ProviderContainer> mount(
    WidgetTester tester,
    _VoiceHandler handler,
    _VoicePlatform platform, {
    List<UserPlaylist> playlists = const [],
  }) async {
    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(handler),
        voicePlatformProvider.overrideWithValue(platform),
        playlistsProvider
            .overrideWith((ref) => _VoicePlaylists(ref, playlists)),
      ],
      child: Builder(builder: (context) {
        container = ProviderScope.containerOf(context);
        return const SizedBox.shrink();
      }),
    ));
    return container;
  }

  testWidgets('Voice play and pause are explicit and idempotent',
      (tester) async {
    final handler = _VoiceHandler()..pendingPlay = Completer<void>();
    final platform = _VoicePlatform();
    final container = await mount(tester, handler, platform);
    final voice = container.read(voiceControlProvider.notifier);
    platform.phrase = 'Reproduce musica';
    final first = voice.listen();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(handler.playCalls, 1);
    expect(handler.playbackState.value.playing, isTrue);
    expect(container.read(voiceControlProvider).phase, VoicePhase.idle);
    await first;
    await voice.listen();
    expect(handler.playCalls, 1);
    expect(handler.pendingPlay!.isCompleted, isFalse);
    platform.phrase = 'Pausa la musica';
    await voice.listen();
    await voice.listen();
    expect(handler.pauseCalls, 1);
    expect(container.read(voiceControlProvider).phase, VoicePhase.idle);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Voice transport, shuffle and repeat work without unlocking driving',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform();
    final container = await mount(tester, handler, platform);
    container.read(drivingModeProvider);
    await tester.pump();
    final voice = container.read(voiceControlProvider.notifier);
    for (final phrase in [
      'Siguiente cancion',
      'Cancion anterior',
      'Activa aleatorio',
      'Activa aleatorio',
      'Repite esta cancion',
      'Repite esta cancion',
    ]) {
      platform.phrase = phrase;
      await voice.listen();
    }
    expect(handler.nextCalls, 1);
    expect(handler.previousCalls, 1);
    expect(handler.shuffleCalls, 1);
    expect(handler.shuffleEnabled, isTrue);
    expect(handler.repeatCalls, 1);
    expect(handler.repeatMode, SpinRepeatMode.one);
    expect(container.read(drivingModeProvider), DrivingModeState.active);
  });

  testWidgets(
      'Playlist commands preserve exact queue context and reject ambiguity',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform()..phrase = 'Pon musica romantica';
    final playlist = UserPlaylist(
      id: 'romantic-playlist',
      name: 'Musica Romantica',
      tracks: [_track, _track.copyWith(path: '/test/second.mp3')],
      isPersisted: false,
    );
    final container =
        await mount(tester, handler, platform, playlists: [playlist]);
    final voice = container.read(voiceControlProvider.notifier);
    await voice.listen();
    expect(handler.queueId, playlist.id);
    expect(handler.currentQueue.map((track) => track.path),
        playlist.tracks.map((track) => track.path));
    expect(handler.playTrackCalls, 1);

    (container.read(playlistsProvider.notifier) as _VoicePlaylists).replace([
      playlist,
      playlist.copyWith(name: 'Romantica'),
    ]);
    await voice.listen();
    expect(handler.playTrackCalls, 1);
    expect(platform.spoken.last, contains('varias playlists'));
    platform.phrase = 'Pon musica inexistente';
    await voice.listen();
    expect(handler.playTrackCalls, 1);
    expect(platform.spoken.last, contains('No encontre'));
  });

  testWidgets('Volume uses the platform and current track is spoken',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform();
    final container = await mount(tester, handler, platform);
    final voice = container.read(voiceControlProvider.notifier);
    platform.phrase = 'Sube el volumen';
    await voice.listen();
    platform.phrase = 'Baja el volumen';
    await voice.listen();
    expect(platform.volumeChanges, [true, false]);
    platform.phrase = 'Que cancion suena';
    await voice.listen();
    expect(platform.spoken.last, '${_track.title}, de ${_track.artist}.');
    expect(handler.playCalls, 0);
    expect(handler.playTrackCalls, 0);
  });

  testWidgets(
      'Cancelled recognition cannot execute late results or duplicate work',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform()..pending = Completer<List<String>>();
    final container = await mount(tester, handler, platform);
    final voice = container.read(voiceControlProvider.notifier);
    final operation = voice.listen();
    await tester.pump();
    await voice.listen();
    expect(platform.listenCalls, 1);
    await voice.cancel();
    platform.pending!.complete(['Siguiente cancion']);
    await operation;
    expect(handler.nextCalls, 0);
    expect(platform.spoken, isEmpty);
    expect(platform.cancelCalls, 1);
    expect(container.read(voiceControlProvider).phase, VoicePhase.idle);
  });

  testWidgets(
      'Unavailable recognizer and denied microphone do not execute commands',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform()..isAvailable = false;
    final container = await mount(tester, handler, platform);
    final voice = container.read(voiceControlProvider.notifier);
    await voice.listen();
    expect(container.read(voiceControlProvider).phase, VoicePhase.error);
    expect(platform.listenCalls, 0);
    platform.isAvailable = true;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async => 0);
    await voice.listen();
    expect(container.read(voiceControlProvider).message, contains('Configura'));
    expect(platform.listenCalls, 0);
    expect(handler.playCalls, 0);
  });

  testWidgets('Destructive or unlock requests are not voice commands',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform();
    final container = await mount(tester, handler, platform);
    final voice = container.read(voiceControlProvider.notifier);
    container.read(drivingModeProvider);
    await tester.pump();
    for (final phrase in ['Borra todo', 'Desactiva el modo conduccion']) {
      platform.phrase = phrase;
      await voice.listen();
      expect(platform.spoken.last, contains('No entendi'));
    }
    expect(container.read(drivingModeProvider), DrivingModeState.active);
    expect(handler.playTrackCalls, 0);
    expect(handler.playCalls, 0);
  });

  testWidgets(
      'A cancelled configuration cannot overwrite a new listening session',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform();
    final container = await mount(tester, handler, platform);
    await container
        .read(drivingModeProvider.notifier)
        .disableAfterParkingConfirmation();
    final voice = container.read(voiceControlProvider.notifier);
    final availability = Completer<bool>();
    platform.pendingAvailability = availability;
    final configuration = voice.configure();
    await tester.pump();
    await voice.cancel();

    platform.pendingAvailability = null;
    platform.pending = Completer<List<String>>();
    final listening = voice.listen();
    await tester.pump();
    availability.complete(true);
    await configuration;
    expect(container.read(voiceControlProvider).phase, VoicePhase.listening);
    platform.pending!.complete(['Hola SpinPlayer']);
    await listening;
    expect(platform.listenCalls, 1);
  });

  testWidgets(
      'Playback errors are not announced as successful playlist playback',
      (tester) async {
    final handler = _VoiceHandler()..failLoad = true;
    final platform = _VoicePlatform()..phrase = 'Pon musica romantica';
    final playlist = UserPlaylist(
      id: 'missing-files',
      name: 'Romantica',
      tracks: [_track],
      isPersisted: false,
    );
    final container =
        await mount(tester, handler, platform, playlists: [playlist]);
    await container.read(voiceControlProvider.notifier).listen();
    expect(container.read(voiceControlProvider).phase, VoicePhase.error);
    expect(platform.spoken, isEmpty);
  });

  testWidgets(
      'Leaving the foreground cancels the microphone and ignores late speech',
      (tester) async {
    final handler = _VoiceHandler();
    final platform = _VoicePlatform()..pending = Completer<List<String>>();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(handler),
        voicePlatformProvider.overrideWithValue(platform),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('Comando de voz'));
    await tester.pump();
    expect(platform.listenCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(platform.cancelCalls, 1);
    platform.pending!.complete(['Siguiente cancion']);
    await tester.pump();
    expect(handler.nextCalls, 0);
    expect(platform.spoken, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _VoicePlatform extends VoicePlatform {
  String phrase = 'Hola SpinPlayer';
  bool isAvailable = true;
  int listenCalls = 0;
  int cancelCalls = 0;
  Completer<List<String>>? pending;
  Completer<bool>? pendingAvailability;
  final spoken = <String>[];
  final volumeChanges = <bool>[];

  @override
  Future<bool> get available async =>
      pendingAvailability == null ? isAvailable : pendingAvailability!.future;

  @override
  Future<List<String>> listen() async {
    listenCalls++;
    return pending == null ? [phrase] : pending!.future;
  }

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> cancel() async => cancelCalls++;

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> adjustVolume({required bool increase}) async =>
      volumeChanges.add(increase);
}

class _VoiceHandler extends SpinAudioHandler {
  int playCalls = 0;
  int pauseCalls = 0;
  int nextCalls = 0;
  int previousCalls = 0;
  int shuffleCalls = 0;
  int repeatCalls = 0;
  int playTrackCalls = 0;
  bool _shuffle = false;
  SpinRepeatMode _repeat = SpinRepeatMode.off;
  List<LocalAudioTrack> _queue = [_track];
  String? queueId;
  Completer<void>? pendingPlay;
  bool failLoad = false;

  @override
  LocalAudioTrack get currentTrack => _queue.first;
  @override
  List<LocalAudioTrack> get currentQueue => _queue;
  @override
  bool get hasNext => true;
  @override
  bool get hasPrevious => true;
  @override
  bool get shuffleEnabled => _shuffle;
  @override
  SpinRepeatMode get repeatMode => _repeat;

  @override
  Future<void> play() async {
    playCalls++;
    playbackState.add(playbackState.value.copyWith(playing: true));
    await pendingPlay?.future;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    playbackState.add(playbackState.value.copyWith(playing: false));
    if (pendingPlay != null && !pendingPlay!.isCompleted) {
      pendingPlay!.complete();
    }
  }

  @override
  Future<void> skipToNext() async => nextCalls++;
  @override
  Future<void> skipToPrevious() async => previousCalls++;

  @override
  Future<void> setShuffleEnabled(bool enabled) async {
    shuffleCalls++;
    _shuffle = enabled;
  }

  @override
  Future<void> setSpinRepeatMode(SpinRepeatMode mode) async {
    repeatCalls++;
    _repeat = mode;
  }

  @override
  Future<void> playTrack(LocalAudioTrack track,
      {List<LocalAudioTrack>? queueTracks, String? queueId}) async {
    playTrackCalls++;
    _queue = queueTracks ?? [track];
    this.queueId = queueId;
    mediaItem.add(MediaItem(id: track.path, title: track.title));
    if (failLoad) {
      playbackState.add(playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.error,
      ));
    }
  }
}

class _VoicePlaylists extends PlaylistsController {
  _VoicePlaylists(super.ref, List<UserPlaylist> playlists) {
    state = playlists;
  }

  @override
  Future<void> get ready async {}

  void replace(List<UserPlaylist> playlists) => state = playlists;
}
