import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/marquee_text.dart';
import '../pages/equalizer_page.dart';
import '../providers/audio_player_provider.dart';

class AppPlayerCard extends ConsumerWidget {
  const AppPlayerCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(audioPlaybackProvider);
    final currentTrack = playback.currentTrack;
    final durationMs = playback.duration.inMilliseconds == 0
        ? 1
        : playback.duration.inMilliseconds;
    final positionMs =
        playback.position.inMilliseconds.clamp(0, durationMs).toDouble();

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = compact || constraints.maxWidth < 560;

        return Container(
          height: narrow ? 430 : 282,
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
            child: Flex(
              direction: narrow ? Axis.vertical : Axis.horizontal,
              children: [
                Expanded(
                  flex: narrow ? 5 : 5,
                  child: _AnimatedWaveDeck(isPlaying: playback.playing),
                ),
                SizedBox(width: narrow ? 0 : 18, height: narrow ? 16 : 0),
                Expanded(
                  flex: narrow ? 6 : 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentTrack == null
                            ? 'REPRODUCTOR'
                            : playback.playing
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
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        currentTrack?.artist ??
                            'Selecciona una canción desde Playlists',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            playback.format(playback.position),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Expanded(
                            child: Slider(
                              value: positionMs,
                              min: 0,
                              max: durationMs.toDouble(),
                              onChanged: currentTrack == null
                                  ? null
                                  : (value) => playback.seek(
                                        Duration(milliseconds: value.round()),
                                      ),
                            ),
                          ),
                          Text(
                            playback.duration == Duration.zero
                                ? '--:--'
                                : playback.format(playback.duration),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _PlayerModeButton(
                            tooltip: 'Equalizer',
                            icon: Icons.tune_rounded,
                            active: playback.equalizerEnabled,
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const EqualizerPage(),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            onPressed: playback.hasPrevious
                                ? playback.playPrevious
                                : null,
                            icon: const Icon(Icons.skip_previous_rounded,
                                size: 34),
                          ),
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: const Color(0xFFFF1124), width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFF1124)
                                      .withValues(alpha: 0.28),
                                  blurRadius: 22,
                                ),
                              ],
                            ),
                            child: IconButton(
                              onPressed: currentTrack == null
                                  ? null
                                  : playback.togglePlayPause,
                              icon: Icon(
                                playback.playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 34,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed:
                                playback.hasNext ? playback.playNext : null,
                            icon: const Icon(Icons.skip_next_rounded, size: 34),
                          ),
                          _PlayerModeButton(
                            tooltip: 'Repetir pista',
                            icon: Icons.repeat_one_rounded,
                            active: playback.repeatOneEnabled,
                            onPressed: currentTrack == null
                                ? null
                                : playback.toggleRepeatOne,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
          height: 34,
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
  const _AnimatedWaveDeck({required this.isPlaying});

  final bool isPlaying;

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
    )..repeat(reverse: true);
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
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: _WaveBars(
                animation: _controller,
                isPlaying: widget.isPlaying,
              ),
            ),
          ),
          Container(
            width: 108,
            height: 108,
            padding: const EdgeInsets.all(12),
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
            child: Image.asset('assets/images/logo_dj_dev.png'),
          ),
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
