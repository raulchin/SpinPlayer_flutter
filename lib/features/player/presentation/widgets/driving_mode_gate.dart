import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pages/driving_mode_page.dart';
import '../providers/driving_mode_provider.dart';

class DrivingModeGate extends ConsumerWidget {
  const DrivingModeGate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(drivingModeProvider);
    final normal = mode == DrivingModeState.normal;
    ref.listen(drivingModeProvider, (_, next) {
      if (next != DrivingModeState.normal) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
    });

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: !normal,
          child: TickerMode(
            enabled: normal,
            child: ExcludeFocus(excluding: !normal, child: child),
          ),
        ),
        if (mode == DrivingModeState.loading)
          const Material(child: Center(child: CircularProgressIndicator())),
        if (mode == DrivingModeState.active)
          HeroControllerScope.none(
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => const DrivingModePage(),
              ),
            ),
          ),
      ],
    );
  }
}
