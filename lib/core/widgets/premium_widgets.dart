import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

// 🌌 STARDUST BACKGROUND PAINTER
class StardustBackground extends StatelessWidget {
  const StardustBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _StarPainter(),
      child: Container(),
    );
  }
}

class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    final random = ui.Gradient.radial(
      const Offset(0, 0), 10, [Colors.white, Colors.transparent]
    );

    for (int i = 0; i < 150; i++) {
      // Deterministic random-like positions
      final dx = (size.width * (i * 37.5 % 100) / 100);
      final dy = (size.height * (i * 73.2 % 100) / 100);
      final radius = (i % 3 == 0) ? 1.5 : 0.8;
      
      canvas.drawCircle(Offset(dx, dy), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 🧊 ULTRA GLASS CONTAINER
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final double opacity;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final List<BoxShadow>? boxShadow;
  final Gradient? gradient;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 28,
    this.blur = 18,
    this.opacity = 0.06,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.boxShadow,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseOpacity = isDark ? opacity : (opacity + 0.1).clamp(0.0, 1.0);
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08);
    final shadowColor = isDark ? Colors.black.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.05);

    return Container(
      width: width,
      height: height,
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              gradient: gradient ?? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  (isDark ? Colors.white : Colors.white).withValues(alpha: (baseOpacity + 0.02).clamp(0.0, 1.0)),
                  (isDark ? Colors.white : Colors.white).withValues(alpha: (baseOpacity - 0.02).clamp(0.0, 1.0)),
                ],
              ),
              border: Border.all(
                color: borderColor,
                width: 1,
              ),
              boxShadow: boxShadow ?? [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 25,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// ✨ GLOW CONTAINER (Animated Pulse)
class GlowContainer extends StatelessWidget {
  final Widget child;
  final Color color;
  final double blurRadius;
  final double spreadRadius;
  final double opacity;
  final bool animate;
  final BoxShape shape;
  final double borderRadius;

  const GlowContainer({
    super.key,
    required this.child,
    this.color = Colors.blueAccent,
    this.blurRadius = 40,
    this.spreadRadius = 2,
    this.opacity = 0.5,
    this.animate = true,
    this.shape = BoxShape.circle,
    this.borderRadius = 0,
  });

  @override
  Widget build(BuildContext context) {
    Widget core = Container(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: shape == BoxShape.rectangle ? BorderRadius.circular(borderRadius) : null,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: opacity),
            blurRadius: blurRadius,
            spreadRadius: spreadRadius,
          )
        ],
      ),
      child: child,
    );

    if (!animate) return core;

    return Animate(
      onPlay: (c) => c.repeat(reverse: true),
      effects: [
        FadeEffect(
          duration: 2.seconds,
          begin: 0.6,
          end: 1.0,
        ),
        ScaleEffect(
          duration: 2.seconds,
          begin: const Offset(1.0, 1.0),
          end: const Offset(1.02, 1.02),
        ),
      ],
      child: core,
    );
  }
}

// 🪐 PARALLAX CARD WRAPPER
class ParallaxCard extends StatelessWidget {
  final ScrollController controller;
  final Widget child;
  final double depth; // Higher = slower movement (farther away)
  final bool enableTilt;

  const ParallaxCard({
    super.key,
    required this.controller,
    required this.child,
    this.depth = 1.0,
    this.enableTilt = true,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        double offset = 0;
        if (controller.hasClients) {
          offset = controller.offset / (10 * depth);
        }

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translate(0.0, offset, 0.0)
            ..setEntry(3, 2, 0.001) // 3D Perspective
            ..rotateX(enableTilt ? offset * 0.0001 : 0), // Subtle tilt
          child: Transform.scale(
            scale: 1 - (offset * 0.0003).clamp(0.0, 0.05), // Subtle lift/shrink effect
            child: child,
          ),
        );
      },
    );
  }
}

// ✨ SUBTLE STARDUST (Ultra-Subtle Educational Background)
class SubtleStardust extends StatelessWidget {
  const SubtleStardust({super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SoftStarsPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SoftStarsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.04);

    for (int i = 0; i < 60; i++) {
      final dx = (size.width * ((i * 29) % 100) / 100);
      final dy = (size.height * ((i * 53) % 100) / 100);
      canvas.drawCircle(Offset(dx, dy), 0.8, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 🧊 SMOOTH PARALLAX (Minimal Depth)
class SmoothParallax extends StatelessWidget {
  final Widget child;
  final ScrollController controller;
  final double factor;

  const SmoothParallax({
    super.key,
    required this.child,
    required this.controller,
    this.factor = 0.05,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final offset = controller.hasClients ? controller.offset : 0.0;
        return Transform.translate(
          offset: Offset(0, offset * factor),
          child: child,
        );
      },
    );
  }
}

// 🎬 CINEMATIC SLIVER HEADER (Apple Education Style)
class CinematicSliverHeader extends StatelessWidget {
  final Widget child;
  final double expandedHeight;
  final String title;

  const CinematicSliverHeader({
    super.key,
    required this.child,
    this.expandedHeight = 260,
    this.title = '',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SliverAppBar(
      expandedHeight: expandedHeight,
      floating: false,
      pinned: true,
      stretch: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      elevation: 0,
      leading: const SizedBox.shrink(),
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final double ratio = ((constraints.maxHeight - kToolbarHeight) / (expandedHeight - kToolbarHeight)).clamp(0.0, 1.0);
          
          return Stack(
            fit: StackFit.expand,
            children: [
              // 🧪 Minimalist Glass Overlay
              Positioned.fill(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10 * (1 - ratio), sigmaY: 10 * (1 - ratio)),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark ? [
                          const Color(0xFF1E293B).withValues(alpha: 0.9),
                          const Color(0xFF020617),
                        ] : [
                          Colors.white.withValues(alpha: 0.8),
                          const Color(0xFFF1F5F9),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 📸 Profile Content
              Opacity(
                opacity: ratio.clamp(0.0, 1.0),
                child: Center(child: child),
              ),

              // 🏷️ Clean Sticky Title
              if (ratio < 0.3)
                Center(
                  child: Opacity(
                    opacity: (1 - (ratio / 0.3)).clamp(0.0, 1.0),
                    child: Text(
                      title,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
