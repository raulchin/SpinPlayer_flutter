import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../library/presentation/widgets/audio_artwork.dart';
import '../providers/audio_player_provider.dart';
import '../providers/driving_mode_provider.dart';
import '../widgets/voice_control_button.dart';

class DrivingModePage extends ConsumerStatefulWidget {
  const DrivingModePage({super.key});

  @override
  ConsumerState<DrivingModePage> createState() => _DrivingModePageState();
}

class _DrivingModePageState extends ConsumerState<DrivingModePage> {
  double _dragDistance = 0;
  bool _busy = false;
  bool _savingExit = false;

  Future<void> _transport(Future<void> Function() action,
      {bool releaseWhenPlaying = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final started = Completer<void>();
    final subscription = releaseWhenPlaying
        ? ref.listenManual(
            audioPlaybackProvider.select((playback) => playback.playing),
            (_, playing) {
              if (playing && !started.isCompleted) started.complete();
            },
          )
        : null;
    try {
      final operation = action();
      // just_audio.play completes when playback ends, not when it starts.
      await (releaseWhenPlaying
          ? Future.any([operation, started.future])
          : operation);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo completar la reproduccion.')),
      );
    } finally {
      subscription?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exit() async {
    if (_savingExit) return;
    setState(() => _savingExit = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text('Confirma que estas detenido'),
          content: const Text(
            'Sal del modo conduccion solo con el vehiculo detenido. '
            'La aplicacion no comprueba la velocidad.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Seguir conduciendo'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Estoy detenido'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await ref
          .read(drivingModeProvider.notifier)
          .disableAfterParkingConfirmation();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('No se pudo guardar. El modo sigue activo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingExit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioPlaybackProvider.select((playback) => (
          track: playback.currentTrack,
          playing: playback.playing,
          previous: playback.hasPrevious,
          next: playback.hasNext,
        )));
    final playback = ref.read(audioPlaybackProvider);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.drive_eta_rounded, color: colors.primary),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text('Modo conduccion',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 8),
                      const VoiceControlButton(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: LayoutBuilder(builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final compact = constraints.maxHeight < 400;
                      final trackInfo = Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (state.track != null && !compact)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: AudioArtwork(track: state.track!),
                                ),
                              ),
                            ),
                          Text(
                            state.track?.title ?? 'Sin pista activa',
                            textAlign: TextAlign.center,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: compact ? 24 : 32,
                                fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.track?.artist ??
                                'Elige una playlist antes de conducir',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 18, color: colors.onSurfaceVariant),
                          ),
                        ],
                      );
                      final controls = SizedBox(
                        height: wide ? 128 : 96,
                        child: Row(
                          children: [
                            _DrivingButton(
                              label: 'Pista anterior',
                              icon: Icons.skip_previous_rounded,
                              onPressed: state.previous && !_busy
                                  ? () => unawaited(
                                      _transport(playback.playPrevious))
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            _DrivingButton(
                              label: state.playing ? 'Pausar' : 'Reproducir',
                              icon: state.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              primary: true,
                              onPressed: state.track != null && !_busy
                                  ? () => unawaited(_transport(
                                        playback.togglePlayPause,
                                        releaseWhenPlaying: !state.playing,
                                      ))
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            _DrivingButton(
                              label: 'Pista siguiente',
                              icon: Icons.skip_next_rounded,
                              onPressed: state.next && !_busy
                                  ? () =>
                                      unawaited(_transport(playback.playNext))
                                  : null,
                            ),
                          ],
                        ),
                      );
                      final Widget content;
                      if (constraints.maxHeight < 220) {
                        content = SingleChildScrollView(
                          child: Column(children: [
                            trackInfo,
                            const SizedBox(height: 12),
                            controls,
                            const SizedBox(height: 12),
                            const _DrivingProgress(),
                          ]),
                        );
                      } else if (wide) {
                        content = Row(children: [
                          Expanded(child: trackInfo),
                          const SizedBox(width: 32),
                          Expanded(
                            flex: 2,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                controls,
                                const SizedBox(height: 24),
                                const _DrivingProgress(),
                              ],
                            ),
                          ),
                        ]);
                      } else {
                        content = Column(children: [
                          Expanded(child: trackInfo),
                          const SizedBox(height: 16),
                          controls,
                          const SizedBox(height: 16),
                          const _DrivingProgress(),
                        ]);
                      }
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (_) => _dragDistance = 0,
                        onHorizontalDragUpdate: (details) =>
                            _dragDistance += details.delta.dx,
                        onHorizontalDragCancel: () => _dragDistance = 0,
                        onHorizontalDragEnd: (_) {
                          final distance = _dragDistance;
                          _dragDistance = 0;
                          if (_busy) return;
                          if (distance <= -64 && state.next) {
                            unawaited(_transport(playback.playNext));
                          } else if (distance >= 64 && state.previous) {
                            unawaited(_transport(playback.playPrevious));
                          }
                        },
                        child: content,
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: Text(
                        'Bloqueo manual. Sin deteccion de movimiento.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(96, 56),
                      ),
                      onPressed: _savingExit ? null : _exit,
                      icon: const Icon(Icons.local_parking_rounded),
                      label: const Text('Salir'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrivingButton extends StatelessWidget {
  const _DrivingButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: SizedBox.expand(
        child: IconButton.filled(
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon, size: 48),
          style: IconButton.styleFrom(
            backgroundColor:
                primary ? colors.primary : colors.surfaceContainerHighest,
            foregroundColor: primary ? colors.onPrimary : colors.onSurface,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
        ),
      ),
    );
  }
}

class _DrivingProgress extends ConsumerWidget {
  const _DrivingProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(audioPlaybackProvider.select((playback) => (
          position: playback.position.inMilliseconds,
          duration: playback.duration.inMilliseconds,
        )));
    return LinearProgressIndicator(
      minHeight: 6,
      borderRadius: BorderRadius.circular(4),
      semanticsLabel: 'Progreso de reproduccion',
      value: progress.duration > 0
          ? (progress.position / progress.duration).clamp(0, 1)
          : 0,
    );
  }
}
