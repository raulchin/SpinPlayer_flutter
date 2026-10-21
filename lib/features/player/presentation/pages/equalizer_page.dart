import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audio/spin_audio_handler.dart';
import '../providers/audio_player_provider.dart';

const _accentRed = Color(0xFFFF1124);

class EqualizerPage extends ConsumerWidget {
  const EqualizerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(
      audioPlaybackProvider.select((playback) {
        final settings = playback.equalizerSettings;
        return (
          enabled: settings.enabled,
          bass: settings.bass,
          mid: settings.mid,
          treble: settings.treble,
          balance: settings.balance,
          profile: settings.profile,
        );
      }),
    );
    final playback = ref.read(audioPlaybackProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF070909),
      appBar: AppBar(
        title: const Text('Equalizer'),
        backgroundColor: const Color(0xFF0E1111),
        actions: [
          Switch(
            value: settings.enabled,
            activeThumbColor: _accentRed,
            onChanged: playback.setEqualizerEnabled,
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF171A1A), Color(0xFF080909)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final equalizerPanel = Column(
                children: [
                  Container(
                    height: wide ? 270 : 300,
                    padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF202424),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Row(
                      children: [
                        _EqSlider(
                          label: 'Graves',
                          frequency: '60Hz',
                          value: settings.bass,
                          onChanged: (value) =>
                              playback.setEqualizerLevels(bass: value),
                        ),
                        _EqSlider(
                          label: 'Medios',
                          frequency: '910Hz',
                          value: settings.mid,
                          onChanged: (value) =>
                              playback.setEqualizerLevels(mid: value),
                        ),
                        _EqSlider(
                          label: 'Agudos',
                          frequency: '14KHz',
                          value: settings.treble,
                          onChanged: (value) =>
                              playback.setEqualizerLevels(treble: value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _ResetButton(
                      label: 'Reset equalizador',
                      onPressed: () => playback.setEqualizerProfile(
                        EqualizerProfile.normal,
                      ),
                    ),
                  ),
                ],
              );
              final balancePanel = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _BalanceControl(
                    value: settings.balance,
                    onChanged: playback.setBalance,
                    onReset: () => playback.setBalance(0),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Graves, medios, agudos y perfiles aplican al ecualizador Android del reproductor. El balance L/R queda como control visual porque just_audio no expone paneo estéreo nativo.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.54),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
              );

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileSelector(
                          value: settings.profile,
                          onChanged: playback.setEqualizerProfile,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _PresetSaveButton(enabled: settings.enabled),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: equalizerPanel),
                        const SizedBox(width: 24),
                        Expanded(child: balancePanel),
                      ],
                    )
                  else ...[
                    equalizerPanel,
                    const SizedBox(height: 24),
                    balancePanel,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ProfileSelector extends StatelessWidget {
  const _ProfileSelector({required this.value, required this.onChanged});

  final EqualizerProfile value;
  final ValueChanged<EqualizerProfile> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF202424),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<EqualizerProfile>(
          value: value,
          dropdownColor: const Color(0xFF202424),
          iconEnabledColor: Colors.white,
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          items: const [
            DropdownMenuItem(
                value: EqualizerProfile.normal, child: Text('Normal')),
            DropdownMenuItem(value: EqualizerProfile.rock, child: Text('Rock')),
            DropdownMenuItem(value: EqualizerProfile.pop, child: Text('Pop')),
            DropdownMenuItem(
                value: EqualizerProfile.electronic, child: Text('Electrónica')),
            DropdownMenuItem(
                value: EqualizerProfile.classic, child: Text('Clásica')),
            DropdownMenuItem(
                value: EqualizerProfile.custom, child: Text('Custom')),
          ],
          onChanged: (profile) {
            if (profile != null) onChanged(profile);
          },
        ),
      ),
    );
  }
}

class _PresetSaveButton extends StatelessWidget {
  const _PresetSaveButton({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      width: 66,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF202424),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Icon(
        Icons.save_rounded,
        color: enabled ? _accentRed : Colors.white54,
      ),
    );
  }
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.restart_alt_rounded, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: _accentRed,
        textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
      ),
    );
  }
}

class _EqSlider extends StatelessWidget {
  const _EqSlider({
    required this.label,
    required this.frequency,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String frequency;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          Expanded(
            child: RotatedBox(
              quarterTurns: -1,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: _accentRed,
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.18),
                  thumbColor: const Color(0xFFC9CFD0),
                  overlayColor: _accentRed.withValues(alpha: 0.14),
                  trackHeight: 8,
                ),
                child: Slider(
                  value: value,
                  min: -1,
                  max: 1,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
          Text(
            frequency,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text('${(value * 100).round()}%',
              style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

class _BalanceControl extends StatelessWidget {
  const _BalanceControl({
    required this.value,
    required this.onChanged,
    required this.onReset,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF202424),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Balance izquierdo / derecho',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
              _ResetButton(label: 'Reset', onPressed: onReset),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('L', style: TextStyle(fontWeight: FontWeight.w900)),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _accentRed,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.18),
                    thumbColor: const Color(0xFFC9CFD0),
                  ),
                  child: Slider(
                      value: value, min: -1, max: 1, onChanged: onChanged),
                ),
              ),
              const Text('R', style: TextStyle(fontWeight: FontWeight.w900)),
            ],
          ),
          Center(
            child: CustomPaint(
              size: const Size(118, 118),
              painter: _BalanceDialPainter(value),
              child: SizedBox(
                width: 118,
                height: 118,
                child: Center(
                  child: Text(
                    value == 0
                        ? 'Centro'
                        : value < 0
                            ? '${(-value * 100).round()}% L'
                            : '${(value * 100).round()}% R',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceDialPainter extends CustomPainter {
  const _BalanceDialPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final base = Paint()
      ..color = Colors.black.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;
    final active = Paint()
      ..color = _accentRed
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8;
    canvas.drawCircle(center, radius, base);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      value * math.pi,
      false,
      active,
    );
  }

  @override
  bool shouldRepaint(covariant _BalanceDialPainter oldDelegate) {
    return oldDelegate.value != value;
  }
}
