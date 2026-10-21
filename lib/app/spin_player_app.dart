import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/player/presentation/pages/spin_player_shell.dart';
import '../features/player/presentation/widgets/driving_mode_gate.dart';
import 'theme_mode_provider.dart';

class SpinPlayerApp extends ConsumerWidget {
  const SpinPlayerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const neonRed = Color(0xFFFF1124);
    const deepBlack = Color(0xFF030406);
    const panelBlack = Color(0xFF14171A);

    final darkColorScheme = ColorScheme.fromSeed(
      seedColor: neonRed,
      brightness: Brightness.dark,
      primary: neonRed,
      secondary: const Color(0xFFFF3B54),
      surface: panelBlack,
    );
    final lightColorScheme = ColorScheme.fromSeed(
      seedColor: neonRed,
      brightness: Brightness.light,
      primary: const Color(0xFFCC0014),
      secondary: const Color(0xFFB51D31),
      surface: const Color(0xFFF7F7F8),
    );

    return MaterialApp(
      title: 'SpinPlayer',
      debugShowCheckedModeBanner: false,
      themeMode: ref.watch(themeModeProvider),
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: lightColorScheme,
        scaffoldBackgroundColor: const Color(0xFFF1F2F4),
        fontFamily: 'Roboto',
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: neonRed,
            foregroundColor: Colors.white,
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: darkColorScheme,
        scaffoldBackgroundColor: deepBlack,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          color: panelBlack,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        textTheme: ThemeData.dark().textTheme.apply(
              bodyColor: Colors.white,
              displayColor: Colors.white,
            ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: neonRed,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: neonRed,
          inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
          thumbColor: neonRed,
          overlayColor: neonRed.withValues(alpha: 0.16),
          trackHeight: 4,
        ),
      ),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: mediaQuery.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.0,
            ),
          ),
          child: DrivingModeGate(child: child ?? const SizedBox.shrink()),
        );
      },
      home: const SpinPlayerShell(),
    );
  }
}
