import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/voice_control_provider.dart';

class VoiceControlButton extends ConsumerStatefulWidget {
  const VoiceControlButton({super.key});

  @override
  ConsumerState<VoiceControlButton> createState() => _VoiceControlButtonState();
}

class _VoiceControlButtonState extends ConsumerState<VoiceControlButton>
    with WidgetsBindingObserver {
  late final VoiceControlController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(voiceControlProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_controller.cancel());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(Future<void>.microtask(_controller.cancel));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(voiceControlProvider);
    ref.listen(voiceControlProvider, (previous, next) {
      if (next.message.isNotEmpty && next.message != previous?.message) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.message)),
        );
      }
    });
    return SizedBox(
      width: 64,
      height: 56,
      child: IconButton.filledTonal(
        tooltip: state.phase == VoicePhase.executing
            ? 'Procesando comando'
            : state.busy
                ? 'Cancelar voz'
                : 'Comando de voz',
        onPressed: state.phase == VoicePhase.executing
            ? null
            : () => unawaited(
                state.busy ? _controller.cancel() : _controller.listen()),
        icon: Icon(
          state.phase == VoicePhase.executing
              ? Icons.hourglass_top_rounded
              : state.busy
                  ? Icons.stop_rounded
                  : Icons.mic_rounded,
          size: 32,
        ),
      ),
    );
  }
}
