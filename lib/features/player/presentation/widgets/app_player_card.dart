import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audio/spin_audio_handler.dart';
import '../../../../core/ui/marquee_text.dart';
import '../../../library/presentation/widgets/audio_artwork.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import '../pages/equalizer_page.dart';
import '../providers/audio_player_provider.dart';
import '../providers/player_preferences_provider.dart';

class AppPlayerCard extends ConsumerWidget {
  const AppPlayerCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      audioPlaybackProvider.select(
        (playback) => (
          track: playback.currentTrack,
          playing: playback.playing,
          hasPrevious: playback.hasPrevious,
          hasNext: playback.hasNext,
          shuffle: playback.shuffleEnabled,
          repeat: playback.repeatMode,
          equalizer: playback.equalizerEnabled,
        ),
      ),
    );
    final playback = ref.read(audioPlaybackProvider);
    final visualizerStyle =
        ref.watch(playerPreferencesProvider).visualizerStyle;
    final currentTrack = state.track;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = compact || constraints.maxWidth < 560;
        final veryNarrow = constraints.maxWidth < 330;

        return IconTheme.merge(
          data: const IconThemeData(color: Colors.white),
          child: Container(
            constraints: const BoxConstraints(minHeight: 282),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              gradient: const LinearGradient(
                colors: [Color(0xFF171A1D), Color(0xFF0B0C0F)],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: narrow ? 10 : 16,
                vertical: 16,
              ),
              child: Wrap(
                spacing: 18,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: narrow
                        ? constraints.maxWidth - 22
                        : (constraints.maxWidth - 52) * 5 / 9,
                    height: narrow ? (veryNarrow ? 180 : 150) : 248,
                    child: _AnimatedWaveDeck(
                      isPlaying: state.playing,
                      track: currentTrack,
                      style: visualizerStyle,
                    ),
                  ),
                  SizedBox(
                    width: narrow
                        ? constraints.maxWidth - 22
                        : (constraints.maxWidth - 52) * 4 / 9,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentTrack == null
                              ? 'REPRODUCTOR'
                              : state.playing
                                  ? 'REPRODUCIENDO'
                                  : 'EN PAUSA',
                          style: const TextStyle(
                            color: Color(0xFFFF1124),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        MarqueeText(
                          text: currentTrack?.title ?? 'Sin pista activa',
                          minHeight: 44,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          currentTrack?.artist ??
                              'Selecciona una canción desde Playlists',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.65),
                                  ),
                        ),
                        const SizedBox(height: 8),
                        const _PlaybackProgress(),
                        const SizedBox(height: 16),
                        _PlayerControls(
                          hasTrack: currentTrack != null,
                          playing: state.playing,
                          hasPrevious: state.hasPrevious,
                          hasNext: state.hasNext,
                          shuffleEnabled: state.shuffle,
                          equalizerEnabled: state.equalizer,
                          repeatMode: state.repeat,
                          onShuffle: playback.toggleShuffle,
                          onPrevious: playback.playPrevious,
                          onTogglePlayPause: playback.togglePlayPause,
                          onNext: playback.playNext,
                          onRepeat: playback.cycleRepeatMode,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayerControls extends StatelessWidget {
  const _PlayerControls({
    required this.hasTrack,
    required this.playing,
    required this.hasPrevious,
    required this.hasNext,
    required this.shuffleEnabled,
    required this.equalizerEnabled,
    required this.repeatMode,
    required this.onShuffle,
    required this.onPrevious,
    required this.onTogglePlayPause,
    required this.onNext,
    required this.onRepeat,
  });

  final bool hasTrack;
  final bool playing;
  final bool hasPrevious;
  final bool hasNext;
  final bool shuffleEnabled;
  final bool equalizerEnabled;
  final SpinRepeatMode repeatMode;
  final VoidCallback onShuffle;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onNext;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    final shuffle = _PlayerModeButton(
      tooltip: 'Aleatorio',
      icon: Icons.shuffle_rounded,
      active: shuffleEnabled,
      onPressed: hasTrack ? onShuffle : null,
    );
    final equalizer = _PlayerModeButton(
      tooltip: 'Equalizer',
      icon: Icons.tune_rounded,
      active: equalizerEnabled,
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const EqualizerPage()),
        );
      },
    );
    final previous = IconButton(
      onPressed: hasPrevious ? onPrevious : null,
      icon: const Icon(Icons.skip_previous_rounded, size: 34),
    );
    final play = Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFF1124), width: 3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF1124).withValues(alpha: 0.28),
            blurRadius: 22,
          ),
        ],
      ),
      child: IconButton(
        onPressed: hasTrack ? onTogglePlayPause : null,
        icon: Icon(
          playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 34,
        ),
      ),
    );
    final next = IconButton(
      onPressed: hasNext ? onNext : null,
      icon: const Icon(Icons.skip_next_rounded, size: 34),
    );
    final repeat = _PlayerModeButton(
      tooltip: 'Repetir pista',
      icon: repeatMode == SpinRepeatMode.one
          ? Icons.repeat_one_rounded
          : Icons.repeat_rounded,
      active: repeatMode != SpinRepeatMode.off,
      onPressed: hasTrack ? onRepeat : null,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 320) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [shuffle, equalizer, previous, play, next, repeat],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [shuffle, equalizer, repeat],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                previous,
                const SizedBox(width: 12),
                play,
                const SizedBox(width: 12),
                next,
              ],
            ),
          ],
        );
      },
    );
  }
}

class _PlaybackProgress extends ConsumerStatefulWidget {
  const _PlaybackProgress();

  @override
  ConsumerState<_PlaybackProgress> createState() => _PlaybackProgressState();
}

class _PlaybackProgressState extends ConsumerState<_PlaybackProgress> {
  double? _dragPositionMs;

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(
      audioPlaybackProvider.select(
        (playback) => (
          position: playback.position,
          duration: playback.duration,
          hasTrack: playback.currentTrack != null,
        ),
      ),
    );
    final playback = ref.read(audioPlaybackProvider);
    final durationMs = progress.duration.inMilliseconds == 0
        ? 1
        : progress.duration.inMilliseconds;
    final positionMs = (_dragPositionMs ??
            progress.position.inMilliseconds.clamp(0, durationMs).toDouble())
        .clamp(0, durationMs.toDouble())
        .toDouble();

    return Row(
      children: [
        Text(
          playback.format(
            Duration(milliseconds: positionMs.round()),
          ),
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Colors.white70),
        ),
        Expanded(
          child: Slider(
            value: positionMs,
            min: 0,
            max: durationMs.toDouble(),
            onChanged: progress.hasTrack
                ? (value) => setState(() => _dragPositionMs = value)
                : null,
            onChangeEnd: progress.hasTrack
                ? (value) {
                    playback.seek(Duration(milliseconds: value.round()));
                    setState(() => _dragPositionMs = null);
                  }
                : null,
          ),
        ),
        Text(
          progress.duration == Duration.zero
              ? '--:--'
              : playback.format(progress.duration),
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Colors.white70),
        ),
      ],
    );
  }
}

class _PlayerModeButton extends StatelessWidget {
  const _PlayerModeButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final activeColor = const Color(0xFFFF1124);
    final color = active ? activeColor : Colors.white.withValues(alpha: 0.72);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: active
                ? activeColor.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.06),
            border: Border.all(
              color: active
                  ? activeColor.withValues(alpha: 0.8)
                  : Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedWaveDeck extends StatefulWidget {
  const _AnimatedWaveDeck({
    required this.isPlaying,
    required this.track,
    required this.style,
  });

  final bool isPlaying;
  final LocalAudioTrack? track;
  final VisualizerStyle style;

  @override
  State<_AnimatedWaveDeck> createState() => _AnimatedWaveDeckState();
}

class _AnimatedWaveDeckState extends State<_AnimatedWaveDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying && widget.style != VisualizerStyle.off) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedWaveDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying == oldWidget.isPlaying &&
        widget.style == oldWidget.style) {
      return;
    }
    if (widget.isPlaying && widget.style != VisualizerStyle.off) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171A1D), Color(0xFF060708)],
        ),
        border:
            Border.all(color: const Color(0xFFFF1124).withValues(alpha: 0.3)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.style == VisualizerStyle.bars)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: _WaveBars(
                  animation: _controller,
                  isPlaying: widget.isPlaying,
                ),
              ),
            ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final pulse =
                  widget.style == VisualizerStyle.pulse && widget.isPlaying
                      ? 0.92 + (_controller.value * 0.08)
                      : 1.0;
              return Transform.scale(scale: pulse, child: child);
            },
            child: Container(
              width: 118,
              height: 118,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.68),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF1124).withValues(alpha: 0.24),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: ClipOval(
                child: widget.track == null
                    ? Image.asset('assets/images/logo_dj_dev.png')
                    : AudioArtwork(track: widget.track!),
              ),
            ),
          ),
          if (widget.style == VisualizerStyle.bars)
            Positioned(
              left: 24,
              right: 24,
              bottom: 18,
              child: SizedBox(
                height: 32,
                child: _WaveBars(
                  animation: _controller,
                  isPlaying: widget.isPlaying,
                  compact: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WaveBars extends StatelessWidget {
  const _WaveBars({
    required this.animation,
    required this.isPlaying,
    this.compact = false,
  });

  final Animation<double> animation;
  final bool isPlaying;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const bars = <double>[
      0.30,
      0.70,
      0.48,
      0.86,
      0.36,
      0.62,
      0.92,
      0.44,
      0.76,
      0.52,
      0.68,
      0.38
    ];

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < bars.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
                  child: FractionallySizedBox(
                    heightFactor: _heightFor(i, bars[i]),
                    alignment: Alignment.center,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black, Color(0xFFFF1124)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  double _heightFor(int index, double base) {
    if (!isPlaying) return (base * 0.35).clamp(0.12, 0.5);
    final wave = (math.sin((animation.value * math.pi * 2) + index) + 1) / 2;
    return (0.16 + (base * wave)).clamp(0.14, 1.0);
  }
}
