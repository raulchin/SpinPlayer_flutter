import 'package:dj_dev_spinplayer/features/library/presentation/widgets/audio_artwork.dart';
import 'package:dj_dev_spinplayer/features/playlists/domain/entities/local_audio_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Cached artwork is visible on the first frame after remounting',
      (tester) async {
    const channel = MethodChannel('com.lucasjosino.on_audio_query');
    final bytes = await tester.runAsync(() async {
      final asset = await rootBundle.load('assets/images/logo_dj_dev.png');
      return asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
    });
    var queries = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'queryArtwork') {
        queries++;
        return bytes;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    const track = LocalAudioTrack(
      title: 'Caratula en cache',
      path: '/test/cached-artwork.mp3',
      mediaStoreId: 91001,
    );
    const widget = MaterialApp(
      home: Center(
        child:
            SizedBox(width: 40, height: 40, child: AudioArtwork(track: track)),
      ),
    );

    await tester.pumpWidget(widget);
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    final initialBytes =
        (tester.widget<Image>(find.byType(Image)).image as MemoryImage).bytes;

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(widget);
    expect(find.byType(Image), findsOneWidget);
    expect(
      (tester.widget<Image>(find.byType(Image)).image as MemoryImage).bytes,
      same(initialBytes),
    );
    expect(queries, 1);
    expect(tester.takeException(), isNull);
  });
}
