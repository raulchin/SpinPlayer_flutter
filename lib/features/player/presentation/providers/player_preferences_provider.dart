import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VisualizerStyle { bars, pulse, off }

class PlayerPreferences {
  const PlayerPreferences({
    this.visualizerStyle = VisualizerStyle.bars,
    this.crossfadeSeconds = 0,
  });

  final VisualizerStyle visualizerStyle;
  final int crossfadeSeconds;

  PlayerPreferences copyWith({
    VisualizerStyle? visualizerStyle,
    int? crossfadeSeconds,
  }) {
    return PlayerPreferences(
      visualizerStyle: visualizerStyle ?? this.visualizerStyle,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
    );
  }
}

final playerPreferencesProvider =
    StateNotifierProvider<PlayerPreferencesController, PlayerPreferences>(
  (ref) => PlayerPreferencesController(),
);

class PlayerPreferencesController extends StateNotifier<PlayerPreferences> {
  PlayerPreferencesController() : super(const PlayerPreferences()) {
    _initialization = _load();
  }

  static const _visualizerKey = 'visualizer_style_v1';
  static const _crossfadeKey = 'crossfade_seconds_v1';
  late final Future<void> _initialization;

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final styleName = preferences.getString(_visualizerKey);
    state = PlayerPreferences(
      visualizerStyle: VisualizerStyle.values.firstWhere(
        (style) => style.name == styleName,
        orElse: () => VisualizerStyle.bars,
      ),
      crossfadeSeconds: preferences.getInt(_crossfadeKey) ?? 0,
    );
  }

  Future<void> setVisualizerStyle(VisualizerStyle style) async {
    await _initialization;
    state = state.copyWith(visualizerStyle: style);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_visualizerKey, style.name);
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    await _initialization;
    state = state.copyWith(crossfadeSeconds: seconds);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_crossfadeKey, seconds);
  }
}
