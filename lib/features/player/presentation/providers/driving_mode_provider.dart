import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DrivingModeState { loading, normal, active }

final drivingModeProvider =
    StateNotifierProvider<DrivingModeController, DrivingModeState>(
  (ref) => DrivingModeController(),
);

void ensureDrivingActionsAllowed(DrivingModeState mode) {
  if (mode != DrivingModeState.normal) {
    throw StateError('Accion bloqueada durante el modo conduccion.');
  }
}

class DrivingModeController extends StateNotifier<DrivingModeState> {
  DrivingModeController() : super(DrivingModeState.loading) {
    _initialization = _load();
  }

  static const preferenceKey = 'driving_mode_enabled_v1';
  late final Future<void> _initialization;

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = preferences.getBool(preferenceKey) == true
          ? DrivingModeState.active
          : DrivingModeState.normal;
    } catch (error) {
      debugPrint('No se pudo restaurar el modo conduccion: $error');
      if (mounted) state = DrivingModeState.active;
    }
  }

  Future<void> enable() => _setEnabled(true);

  Future<void> disableAfterParkingConfirmation() => _setEnabled(false);

  Future<void> _setEnabled(bool enabled) async {
    await _initialization;
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(preferenceKey, enabled)) {
      throw StateError('No se pudo guardar el modo conduccion.');
    }
    if (!mounted) return;
    state = enabled ? DrivingModeState.active : DrivingModeState.normal;
  }
}
