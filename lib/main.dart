import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/spin_player_app.dart';
import 'core/audio/spin_audio_handler.dart';
import 'features/player/presentation/providers/audio_player_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  late final SpinAudioHandler audioHandler;

  try {
    audioHandler = await initSpinAudioService();
  } catch (_) {
    audioHandler = SpinAudioHandler();
  }

  runApp(
    ProviderScope(
      overrides: [spinAudioHandlerProvider.overrideWithValue(audioHandler)],
      child: const SpinPlayerApp(),
    ),
  );
}
