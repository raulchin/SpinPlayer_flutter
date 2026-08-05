import 'dart:math' as math;

import 'package:flutter/material.dart';

class MarqueeText extends StatefulWidget {
  const MarqueeText({
    required this.text,
    super.key,
    this.style,
    this.minHeight = 38,
    this.gapFactor = 0.35,
    this.speed = 26,
    this.minCharactersToScroll = 24,
  });

  final String text;
  final TextStyle? style;
  final double minHeight;
  final double gapFactor;
  final double speed;
  final int minCharactersToScroll;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = widget.style ?? DefaultTextStyle.of(context).style;
        final textPainter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
        )..layout();
        final textWidth = textPainter.width;
        final textHeight = textPainter.height;
        final height = math.max(widget.minHeight, textHeight + 14);

        if (widget.text.length < widget.minCharactersToScroll ||
            textWidth <= constraints.maxWidth) {
          _controller.stop();
          return SizedBox(
            height: height,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                strutStyle:
                    StrutStyle.fromTextStyle(style, forceStrutHeight: true),
                style: style,
              ),
            ),
          );
        }

        final viewportWidth = constraints.maxWidth;
        final gap = viewportWidth * widget.gapFactor;
        final travel = textWidth + viewportWidth + gap;
        final durationMs = (travel * widget.speed).clamp(6500, 22000).round();
        if (!_controller.isAnimating ||
            _controller.duration?.inMilliseconds != durationMs) {
          _controller.duration = Duration(milliseconds: durationMs);
          _controller.repeat();
        }

        return SizedBox(
          height: height,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final offset = _controller.value * travel;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    _MovingText(
                      offset: Offset(-offset, 0),
                      height: height,
                      text: widget.text,
                      style: style,
                    ),
                    _MovingText(
                      offset: Offset(viewportWidth + gap - offset, 0),
                      height: height,
                      text: widget.text,
                      style: style,
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _MovingText extends StatelessWidget {
  const _MovingText({
    required this.offset,
    required this.height,
    required this.text,
    required this.style,
  });

  final Offset offset;
  final double height;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: offset,
      child: SizedBox(
        height: height,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
            style: style,
          ),
        ),
      ),
    );
  }
}
