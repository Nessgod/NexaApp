import 'package:flutter/material.dart';

/// Lightweight shimmer box to use as a skeleton placeholder.
class ShimmerBox extends StatefulWidget {
  final double height;
  final double width;
  final double radius;
  final Color baseColor;
  final Color highlightColor;
  final Duration duration;

  const ShimmerBox({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 8,
    this.baseColor = const Color(0xFFE0E0E0),
    this.highlightColor = const Color(0xFFF5F5F5),
    this.duration = const Duration(milliseconds: 1100),
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fullWidth = widget.width == double.infinity ? constraints.maxWidth : widget.width;
          final bandWidth = (fullWidth * 0.4).clamp(60.0, 240.0);
          return Stack(
            children: [
              Container(height: widget.height, width: fullWidth, color: widget.baseColor),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final t = _controller.value; // 0..1
                  final start = -bandWidth;
                  final end = fullWidth;
                  final left = start + (end - start) * t;
                  return Positioned(
                    left: left,
                    top: 0,
                    height: widget.height,
                    width: bandWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            widget.baseColor.withOpacity(0.0),
                            widget.highlightColor.withOpacity(0.8),
                            widget.baseColor.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class ShimmerCircle extends StatelessWidget {
  final double size;
  final Color baseColor;
  final Color highlightColor;
  const ShimmerCircle({super.key, this.size = 40, this.baseColor = const Color(0xFFE0E0E0), this.highlightColor = const Color(0xFFF5F5F5)});

  @override
  Widget build(BuildContext context) {
    return ShimmerBox(height: size, width: size, radius: size / 2, baseColor: baseColor, highlightColor: highlightColor);
  }
}
