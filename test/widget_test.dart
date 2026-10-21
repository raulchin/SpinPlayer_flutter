import 'dart:async';

import 'package:dj_dev_spinplayer/app/spin_player_app.dart';
import 'package:dj_dev_spinplayer/core/audio/spin_audio_handler.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/pages/equalizer_page.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/pages/player_page.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/pages/queue_page.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/audio_player_provider.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/driving_mode_provider.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/widgets/app_player_card.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/widgets/mini_now_playing_bar.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/local_audio_track.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/user_playlist.dart';
import 'package:dj_dev_spinplayer/features/playlists/presentation/pages/playlist_detail_page.dart';
import 'package:dj_dev_spinplayer/features/playlists/presentation/pages/playlists_page.dart';
import 'package:dj_dev_spinplayer/features/playlists/presentation/providers/playlists_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('SpinPlayer renders main screen', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(SpinAudioHandler())
        ],
        child: const SpinPlayerApp(),
      ),
    );

    await tester.pump();
    expect(find.text('Hola, DJ Dev 🤘'), findsOneWidget);
    expect(find.text('Sin pista activa'), findsOneWidget);
  });

  testWidgets('SpinPlayer renders on a 1024x600 radio display', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(SpinAudioHandler())
        ],
        child: const SpinPlayerApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Hola, DJ Dev 🤘'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings switches to the light theme', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(SpinAudioHandler())
        ],
        child: const SpinPlayerApp(),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claro'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);

    await tester.scrollUntilVisible(
      find.text('Versión 0.5.1 (6)'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Versión 0.5.1 (6)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Main tabs render without overflow on a small phone',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(SpinAudioHandler())
        ],
        child: const SpinPlayerApp(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    for (final tab in ['Playlists', 'Explorar', 'Ajustes', 'Inicio']) {
      await tester.tap(find.text(tab));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'Overflow en $tab');
    }
  });

  testWidgets('Mini player renders an active track without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(_ActiveTrackHandler())
        ],
        child: const MaterialApp(
          home: Scaffold(bottomNavigationBar: MiniNowPlayingBar()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(_testTrack.title), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('New playlist dialog scrolls above a small keyboard',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 480);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(SpinAudioHandler())
        ],
        child: const SpinPlayerApp(),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva playlist'));
    await tester.pumpAndSettle();

    expect(find.text('Nueva Playlist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(320, 1600), Size(1024, 900)]) {
    testWidgets('Playlist reorder keeps header and row layout stable at $size',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      const artworkChannel = MethodChannel('com.lucasjosino.on_audio_query');
      final artworkBytes = await tester.runAsync(() async {
        final asset = await rootBundle.load('assets/images/logo_dj_dev.png');
        return asset.buffer
            .asUint8List(asset.offsetInBytes, asset.lengthInBytes);
      });
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(artworkChannel, (call) async {
        return call.method == 'queryArtwork' ? artworkBytes : null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(artworkChannel, null));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tracks = [
        for (var index = 0; index < 3; index++)
          _testTrack.copyWith(
            title: 'Pista $index',
            path: '/test/$index.mp3',
            mediaStoreId: 92000 + index,
          ),
      ];
      final playlist = _testPlaylist.copyWith(tracks: tracks);
      final completion = Completer<void>();
      late _TestPlaylistsController controller;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          spinAudioHandlerProvider.overrideWithValue(_ActiveTrackHandler()),
          playlistsProvider.overrideWith((ref) => controller =
              _TestPlaylistsController(ref,
                  playlist: playlist, reorderCompletion: completion)),
        ],
        child: MaterialApp(
          home: PlaylistDetailPage(initialPlaylist: playlist),
        ),
      ));
      await tester.pump();

      ProviderScope.containerOf(tester.element(find.byType(PlaylistDetailPage)))
          .read(drivingModeProvider);
      await tester.pump();

      final header = tester.widget(find.text(playlist.name).first);
      final trackHeader = find
          .ancestor(
            of: find.text('Agregar pistas'),
            matching: find.byType(Row),
          )
          .last;
      final firstRow = find.byKey(ValueKey(tracks.first.path));
      expect(
        tester.getTopLeft(firstRow).dy - tester.getBottomLeft(trackHeader).dy,
        closeTo(12, 0.1),
      );
      expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
      final titleX = tester.getTopLeft(find.text('Pista 0')).dx;
      final imagesBeforeReorder = {
        for (final track in tracks)
          track.path: (tester
                  .widget<Image>(find.descendant(
                    of: find.byKey(ValueKey(track.path)),
                    matching: find.byType(Image),
                  ))
                  .image as MemoryImage)
              .bytes,
      };

      tester
          .widget<SliverReorderableList>(find.byType(SliverReorderableList))
          .onReorder(0, 2);
      await tester.pump();
      for (final track in tracks) {
        final image = find.descendant(
          of: find.byKey(ValueKey(track.path)),
          matching: find.byType(Image),
        );
        expect(image, findsOneWidget);
        expect((tester.widget<Image>(image).image as MemoryImage).bytes,
            same(imagesBeforeReorder[track.path]));
      }
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.tracks.map((track) => track.path),
          [tracks[1].path, tracks[0].path, tracks[2].path]);
      expect(tester.widget(find.text(playlist.name).first), same(header));
      expect(find.byType(ReorderableDragStartListener), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.text('Pista 0')).dx,
        titleX,
      );
      expect(
        tester
            .widgetList<ReorderableDragStartListener>(
                find.byType(ReorderableDragStartListener))
            .every((listener) => !listener.enabled),
        isTrue,
      );

      completion.complete();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(tester.widget(find.text(playlist.name).first), same(header));
      expect(
        tester
            .widgetList<ReorderableDragStartListener>(
                find.byType(ReorderableDragStartListener))
            .every((listener) => listener.enabled),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    for (final size in const [
      Size(320, 568),
      Size(360, 640),
      Size(380, 640),
      Size(600, 360),
      Size(800, 480),
      Size(1024, 600),
    ]) {
      testWidgets('Active layouts fit $size in $brightness', (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final screens = <Widget>[
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(18),
              child: AppPlayerCard(),
            ),
            bottomNavigationBar: MiniNowPlayingBar(),
          ),
          const Scaffold(body: PlaylistsPage()),
          PlayerPage(
            track: _testTrack,
            playlist: _testPlaylist,
            startPlayback: false,
          ),
          PlaylistDetailPage(initialPlaylist: _testPlaylist),
          const EqualizerPage(),
          const QueuePage(),
        ];
        for (final screen in screens) {
          await tester.pumpWidget(ProviderScope(
            overrides: [
              spinAudioHandlerProvider.overrideWithValue(_ActiveTrackHandler()),
              playlistsProvider.overrideWith(_TestPlaylistsController.new),
            ],
            child: MaterialApp(
              theme: ThemeData(brightness: brightness, useMaterial3: true),
              home: screen,
            ),
          ));
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull,
              reason: '${screen.runtimeType} at $size in $brightness');
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }
}

const _testTrack = LocalAudioTrack(
  title: 'Pista activa con un titulo largo para probar el reproductor',
  artist: 'Artista de prueba con nombre largo',
  path: '/test/track.mp3',
);

final _testPlaylist = UserPlaylist(
  id: 'test-playlist',
  name: 'Playlist con un nombre largo de prueba',
  description: 'Descripcion larga de la playlist para validar el layout',
  tracks: [_testTrack],
  isPersisted: false,
);

class _ActiveTrackHandler extends SpinAudioHandler {
  @override
  LocalAudioTrack get currentTrack => _testTrack;

  @override
  List<LocalAudioTrack> get currentQueue => [_testTrack];
}

class _TestPlaylistsController extends PlaylistsController {
  _TestPlaylistsController(super.ref,
      {UserPlaylist? playlist, this.reorderCompletion}) {
    state = [playlist ?? _testPlaylist];
  }

  final Completer<void>? reorderCompletion;

  List<LocalAudioTrack> get tracks => state.single.tracks;

  @override
  Future<List<LocalAudioTrack>?> reorderTrack(
      String playlistId, int oldIndex, int newIndex) async {
    final tracks = await super.reorderTrack(playlistId, oldIndex, newIndex);
    if (tracks != null && reorderCompletion != null) {
      await reorderCompletion!.future;
    }
    return tracks;
  }
}
