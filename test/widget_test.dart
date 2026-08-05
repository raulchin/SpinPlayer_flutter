import 'package:dj_dev_spinplayer/app/spin_player_app.dart';
import 'package:dj_dev_spinplayer/core/audio/spin_audio_handler.dart';
import 'package:dj_dev_spinplayer/features/player/presentation/providers/audio_player_provider.dart';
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

    expect(find.text('Hola, DJ Dev 🤘'), findsOneWidget);
    expect(find.text('Sin pista activa'), findsOneWidget);
  });
}
