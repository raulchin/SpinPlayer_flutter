import 'package:flutter/material.dart';

enum TrackArtStyle {
  triangle,
  guitar,
  runner,
  beach,
  city,
  dance,
  lofi,
  dj,
  favorite
}

class TrackArt extends StatelessWidget {
  const TrackArt({required this.style, this.showPlay = true, super.key});

  final TrackArtStyle style;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    final colors = switch (style) {
      TrackArtStyle.triangle => (
          const Color(0xFF041B2A),
          const Color(0xFFFF1530)
        ),
      TrackArtStyle.guitar => (
          const Color(0xFF101010),
          const Color(0xFFB8B8B8)
        ),
      TrackArtStyle.runner => (
          const Color(0xFF171A1E),
          const Color(0xFFFF352F)
        ),
      TrackArtStyle.beach => (const Color(0xFF2B160F), const Color(0xFFFFA45F)),
      TrackArtStyle.city => (const Color(0xFF07142A), const Color(0xFFFF1373)),
      TrackArtStyle.dance => (const Color(0xFF160005), const Color(0xFFFF1124)),
      TrackArtStyle.lofi => (const Color(0xFF172029), const Color(0xFFFF6A3D)),
      TrackArtStyle.dj => (const Color(0xFF090914), const Color(0xFFDA1D3A)),
      TrackArtStyle.favorite => (
          const Color(0xFF080000),
          const Color(0xFFFF1124)
        ),
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.$1,
                  colors.$2.withValues(alpha: 0.86),
                  Colors.black
                ],
              ),
            ),
          ),
          Positioned.fill(
              child: CustomPaint(painter: _TrackArtPainter(style, colors.$2))),
          if (showPlay)
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.play_arrow_rounded, size: 30),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackArtPainter extends CustomPainter {
  const _TrackArtPainter(this.style, this.accent);

  final TrackArtStyle style;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = accent.withValues(alpha: 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final red = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;

    switch (style) {
      case TrackArtStyle.triangle:
        final path = Path()
          ..moveTo(size.width * .5, size.height * .18)
          ..lineTo(size.width * .18, size.height * .78)
          ..lineTo(size.width * .82, size.height * .78)
          ..close();
        canvas.drawPath(path, glow);
        canvas.drawPath(path, red);
      case TrackArtStyle.guitar:
        canvas.drawCircle(Offset(size.width * .42, size.height * .62),
            size.width * .16, glow);
        canvas.drawLine(Offset(size.width * .48, size.height * .54),
            Offset(size.width * .78, size.height * .18), line);
        canvas.drawLine(Offset(size.width * .58, size.height * .30),
            Offset(size.width * .86, size.height * .52), line);
      case TrackArtStyle.runner:
        canvas.drawCircle(Offset(size.width * .48, size.height * .24),
            size.width * .07, line);
        canvas.drawLine(Offset(size.width * .48, size.height * .32),
            Offset(size.width * .42, size.height * .55), line);
        canvas.drawLine(Offset(size.width * .42, size.height * .55),
            Offset(size.width * .28, size.height * .80), red);
        canvas.drawLine(Offset(size.width * .43, size.height * .55),
            Offset(size.width * .68, size.height * .76), line);
        canvas.drawLine(Offset(size.width * .44, size.height * .40),
            Offset(size.width * .70, size.height * .34), red);
      case TrackArtStyle.beach:
        canvas.drawCircle(Offset(size.width * .72, size.height * .34),
            size.width * .11, Paint()..color = accent.withValues(alpha: 0.82));
        canvas.drawLine(Offset(0, size.height * .72),
            Offset(size.width, size.height * .58), line);
        canvas.drawLine(Offset(size.width * .24, size.height),
            Offset(size.width * .38, size.height * .36), red);
        canvas.drawArc(
            Rect.fromLTWH(size.width * .18, size.height * .28, size.width * .38,
                size.height * .24),
            3.2,
            2.4,
            false,
            red);
      case TrackArtStyle.city:
        for (var i = 0; i < 8; i++) {
          final left = size.width * (0.08 + i * 0.11);
          final top = size.height * (0.18 + (i % 3) * 0.12);
          canvas.drawRect(
              Rect.fromLTWH(left, top, size.width * 0.07, size.height - top),
              Paint()..color = Colors.black.withValues(alpha: 0.34));
        }
        canvas.drawCircle(
            Offset(size.width * .50, size.height * .62),
            size.width * .17,
            Paint()..color = Colors.black.withValues(alpha: 0.45));
      case TrackArtStyle.dance:
        canvas.drawCircle(Offset(size.width * .35, size.height * .35),
            size.width * .06, line);
        canvas.drawCircle(
            Offset(size.width * .62, size.height * .36), size.width * .06, red);
        canvas.drawLine(Offset(size.width * .35, size.height * .43),
            Offset(size.width * .48, size.height * .68), line);
        canvas.drawLine(Offset(size.width * .62, size.height * .44),
            Offset(size.width * .50, size.height * .70), red);
        canvas.drawLine(Offset(size.width * .47, size.height * .50),
            Offset(size.width * .63, size.height * .48), line);
      case TrackArtStyle.lofi:
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(size.width * .18, size.height * .35,
                    size.width * .64, size.height * .38),
                const Radius.circular(8)),
            line);
        canvas.drawLine(Offset(size.width * .22, size.height * .60),
            Offset(size.width * .78, size.height * .60), red);
        canvas.drawCircle(Offset(size.width * .64, size.height * .48), 4,
            Paint()..color = accent);
      case TrackArtStyle.dj:
        canvas.drawCircle(Offset(size.width * .38, size.height * .62),
            size.width * .18, glow);
        canvas.drawCircle(
            Offset(size.width * .38, size.height * .62), size.width * .18, red);
        canvas.drawCircle(Offset(size.width * .68, size.height * .62),
            size.width * .18, line);
        canvas.drawLine(Offset(size.width * .30, size.height * .28),
            Offset(size.width * .72, size.height * .28), red);
      case TrackArtStyle.favorite:
        final path = Path()
          ..moveTo(size.width * .5, size.height * .78)
          ..cubicTo(size.width * .08, size.height * .48, size.width * .22,
              size.height * .18, size.width * .5, size.height * .36)
          ..cubicTo(size.width * .78, size.height * .18, size.width * .92,
              size.height * .48, size.width * .5, size.height * .78);
        canvas.drawPath(path, glow);
        canvas.drawPath(path, red);
    }
  }

  @override
  bool shouldRepaint(covariant _TrackArtPainter oldDelegate) => false;
}
