import 'package:flutter/material.dart';

import '../features/player/presentation/pages/spin_player_shell.dart';

class SpinPlayerApp extends StatelessWidget {
  const SpinPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    const neonRed = Color(0xFFFF1124);
    const deepBlack = Color(0xFF030406);
    const panelBlack = Color(0xFF14171A);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: neonRed,
      brightness: Brightness.dark,
      primary: neonRed,
      secondary: const Color(0xFFFF3B54),
      surface: panelBlack,
    );

    return MaterialApp(
      title: 'Dj-Dev SpinPlayer',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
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
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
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
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const SpinPlayerShell(),
    );
  }
}
