import 'dart:async';

import 'package:dj_dev_spinplayer/app/spin_player_app.dart';
import 'package:dj_dev_spinplayer/core/audio/spin_audio_handler.dart';
import 'package:dj_dev_spinplayer/core/share/share_audio_track.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/pages/driving_mode_page.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/audio_player_provider.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/driving_mode_provider.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/local_audio_track.dart';
import 'package:dj_dev_spinplayer/features/playlists/presentation/providers/playlists_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _track = LocalAudioTrack(
  title: 'Una pista con un titulo muy largo para la pantalla de conduccion',
  artist: 'Artista con nombre largo para probar los limites',
  path: '/test/driving.mp3',
);

void main() {
  setUpAll(FilePickerIO.registerWith);

  test('Driving mode persists and restores before enabling normal actions',
      () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    final controller = container.read(drivingModeProvider.notifier);
    expect(container.read(drivingModeProvider), DrivingModeState.loading);
    expect(
        () => ensureDrivingActionsAllowed(container.read(drivingModeProvider)),
        throwsStateError);
    await controller.enable();
    expect(container.read(drivingModeProvider), DrivingModeState.active);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(DrivingModeController.preferenceKey), isTrue);
    container.dispose();

    final restoredContainer = ProviderContainer();
    final restored = restoredContainer.read(drivingModeProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    expect(
        restoredContainer.read(drivingModeProvider), DrivingModeState.active);
    await restored.disableAfterParkingConfirmation();
    expect(
        restoredContainer.read(drivingModeProvider), DrivingModeState.normal);
    expect(preferences.getBool(DrivingModeController.preferenceKey), isFalse);
    restoredContainer.dispose();
  });

  for (final brightness in Brightness.values) {
    for (final size in const [
      Size(320, 480),
      Size(360, 640),
      Size(568, 320),
      Size(1024, 600),
    ]) {
      testWidgets('Driving controls fit $size in $brightness', (tester) async {
        SharedPreferences.setMockInitialValues({
          DrivingModeController.preferenceKey: true,
          'theme_mode': brightness == Brightness.light ? 'light' : 'dark',
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final handler = _DrivingHandler();
        await tester.pumpWidget(ProviderScope(
          overrides: [spinAudioHandlerProvider.overrideWithValue(handler)],
          child: const SpinPlayerApp(),
        ));
        expect(find.text('Ajustes'), findsNothing,
            reason:
                'Normal navigation must stay hidden during preference load');
        await tester.pump();
        await tester.pump();

        expect(find.byType(DrivingModePage), findsOneWidget);
        expect(find.text('Ajustes'), findsNothing);
        expect(find.byType(TextField), findsNothing);
        for (final tooltip in [
          'Pista anterior',
          'Reproducir',
          'Pista siguiente'
        ]) {
          final button = find.byTooltip(tooltip);
          expect(button, findsOneWidget);
          expect(tester.getSize(button).width, greaterThanOrEqualTo(72));
          expect(tester.getSize(button).height, greaterThanOrEqualTo(96));
        }
        expect(handler.nextCalls, 0);
        expect(handler.previousCalls, 0);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Gestures change one track and serialize pending transport',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: true,
    });
    final handler = _DrivingHandler();
    await tester.pumpWidget(ProviderScope(
      overrides: [spinAudioHandlerProvider.overrideWithValue(handler)],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.pump();

    await tester.drag(find.text(_track.title), const Offset(-120, 0));
    await tester.pump();
    expect(handler.nextCalls, 1);
    await tester.drag(find.text(_track.title), const Offset(120, 0));
    await tester.pump();
    expect(handler.previousCalls, 1);
    await tester.drag(find.text(_track.title), const Offset(30, 0));
    await tester.pump();
    expect(handler.previousCalls, 1);

    handler.pendingTransport = Completer<void>();
    await tester.tap(find.byTooltip('Pista siguiente'));
    await tester.pump();
    await tester.drag(find.text(_track.title), const Offset(-150, 0));
    await tester.pump();
    expect(handler.nextCalls, 2);
    handler.pendingTransport!.complete();
    await tester.pump();
    await tester.tap(find.byTooltip('Reproducir'));
    await tester.pump();
    expect(handler.playCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Normal routes stay inaccessible until parking confirmation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(_DrivingHandler()),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Activar modo conduccion'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Activar modo conduccion')),
      alignment: 0.4,
    );
    await tester.pump();
    await tester.tap(find.text('Activar modo conduccion'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(DrivingModePage), findsOneWidget);
    expect(find.text('Activar modo conduccion'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(DrivingModePage), findsOneWidget);
    await tester.tap(find.text('Salir'));
    await tester.pump();
    expect(find.text('Estoy detenido'), findsOneWidget);
    await tester.tap(find.text('Seguir conduciendo'));
    await tester.pumpAndSettle();
    expect(find.byType(DrivingModePage), findsOneWidget);
    await tester.tap(find.text('Salir'));
    await tester.pump();
    await tester.tap(find.text('Estoy detenido'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(DrivingModePage), findsNothing);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Resuming a long track does not lock pause or next',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: true,
    });
    final handler = _DrivingHandler()..pendingPlay = Completer<void>();
    await tester.pumpWidget(ProviderScope(
      overrides: [spinAudioHandlerProvider.overrideWithValue(handler)],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('Reproducir'));
    await tester.pump();
    await tester.pump();
    expect(handler.pendingPlay!.isCompleted, isFalse);
    await tester.tap(find.byTooltip('Pista siguiente'));
    await tester.pump();
    expect(handler.nextCalls, 1);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(handler.pauseCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A failed preference read keeps normal navigation locked',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: 'invalid stored boolean',
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(_DrivingHandler()),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    expect(find.byType(DrivingModePage), findsOneWidget);
    expect(find.text('Ajustes'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('An empty queue keeps driving mode usable without transport',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: true,
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider
            .overrideWithValue(_DrivingHandler(empty: true)),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    expect(find.text('Sin pista activa'), findsOneWidget);
    for (final icon in [
      Icons.skip_previous_rounded,
      Icons.play_arrow_rounded,
      Icons.skip_next_rounded,
    ]) {
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, icon))
            .onPressed,
        isNull,
      );
    }
    await tester.tap(find.text('Salir'));
    await tester.pump();
    expect(find.text('Estoy detenido'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gate hides an open editor and removes its keyboard focus',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(_DrivingHandler()),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.tap(find.text('Playlists'));
    await tester.pump();
    await tester.tap(find.text('Nueva playlist'));
    await tester.pumpAndSettle();
    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.focusNode.hasFocus, isTrue);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(SpinPlayerApp)));
    await container.read(drivingModeProvider.notifier).enable();
    await tester.pump();
    expect(editor.focusNode.hasFocus, isFalse);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Nueva Playlist'), findsNothing);
    expect(find.byType(DrivingModePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('An external selector cannot commit after driving mode activates',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final originalPicker = FilePicker.platform;
    final picker = _PendingPicker();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(_DrivingHandler()),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(SpinPlayerApp)));
    final operation = container
        .read(playlistsProvider.notifier)
        .pickFilesAndAddMp3('test-playlist');
    await container.read(drivingModeProvider.notifier).enable();
    final blocked = expectLater(operation, throwsStateError);
    picker.result.complete(FilePickerResult([
      PlatformFile(name: 'track.mp3', path: '/test/track.mp3', size: 1),
    ]));
    await blocked;
    await tester.pump();
    expect(container.read(playlistsProvider), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Driving policy blocks mutation entry points before platform calls',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      DrivingModeController.preferenceKey: true,
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        spinAudioHandlerProvider.overrideWithValue(_DrivingHandler()),
      ],
      child: const SpinPlayerApp(),
    ));
    await tester.pump();
    await tester.pump();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(DrivingModePage)));
    final playlists = container.read(playlistsProvider.notifier);
    final playback = container.read(audioPlaybackProvider);
    for (final action in <Future<dynamic> Function()>[
      () => playlists.createPlaylist('Bloqueada'),
      () => playlists.updatePlaylist('1', 'Nombre', 'Descripcion'),
      () => playlists.deletePlaylist('1'),
      () => playlists.addTracksToPlaylist('1', [_track]),
      () => playlists.removeTrack('1', _track.path),
      () => playlists.reorderTrack('1', 0, 1),
      () => playlists.deleteTrackFromDevice(_track.path),
      () => playlists.pickFilesAndAddMp3('1'),
      () => playback.addToQueue(_track),
      () => playback.removeQueueItem(0),
      () => playback.reorderQueue(0, 1),
      () => playback.setEqualizerEnabled(true),
    ]) {
      await expectLater(action(), throwsStateError);
    }
    expect(
      () => shareAudioTrack(_track, mode: DrivingModeState.active),
      throwsStateError,
    );
    expect(tester.takeException(), isNull);
  });
}

class _DrivingHandler extends SpinAudioHandler {
  _DrivingHandler({this.empty = false});

  final bool empty;
  int nextCalls = 0;
  int previousCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  Completer<void>? pendingTransport;
  Completer<void>? pendingPlay;

  @override
  LocalAudioTrack? get currentTrack => empty ? null : _track;

  @override
  bool get hasPrevious => !empty;

  @override
  bool get hasNext => !empty;

  @override
  Future<void> skipToNext() async {
    nextCalls++;
    await pendingTransport?.future;
  }

  @override
  Future<void> skipToPrevious() async {
    previousCalls++;
  }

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
}

class _PendingPicker extends FilePicker {
  final result = Completer<FilePickerResult?>();

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) {
    return result.future;
  }
}
