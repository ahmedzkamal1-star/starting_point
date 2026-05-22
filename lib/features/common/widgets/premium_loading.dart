import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'dart:math' as math;

// ═══════════════════════════════════════════════════════════════
// 🎯 PremiumLoading - عالي الفئة مع دعم كامل للمنصة
// ═══════════════════════════════════════════════════════════════

enum LoadingStyle {
  network,  // Lottie Animation (requires internet)
  dots,     // Animated Dots (local)
  bubbles,  // Orbiting Bubbles (local)
  pulse,    // Pulsating Icon (local)
  spinner,  // Modern Ring (local)
  skeleton, // Placeholder Effect (local)
}

class PremiumLoading extends StatefulWidget {
  final String? message;
  final LoadingStyle style;
  final Color? primaryColor;
  final Color? textColor;
  final double size;
  final bool dismissible;
  final VoidCallback? onDismiss;
  final String? animationUrl;
  final Duration duration;
  final bool showMessage;
  final bool? isDarkMode;
  final double textSize;

  const PremiumLoading({
    super.key,
    this.message,
    this.style = LoadingStyle.dots,
    this.primaryColor,
    this.textColor,
    this.size = 60,
    this.dismissible = false,
    this.onDismiss,
    this.animationUrl,
    this.duration = const Duration(milliseconds: 1500),
    this.showMessage = true,
    this.isDarkMode,
    this.textSize = 14,
  });

  @override
  State<PremiumLoading> createState() => _PremiumLoadingState();
}

class _PremiumLoadingState extends State<PremiumLoading> with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDarkMode ?? (Theme.of(context).brightness == Brightness.dark);
    final primaryColor = widget.primaryColor ?? Colors.blueAccent;
    final textColor = widget.textColor ?? (isDark ? Colors.white70 : Colors.grey[700]);
    final backgroundColor = isDark ? const Color(0xFF0F172A) : Colors.white;

    return Semantics(
      label: 'جاري التحميل - ${widget.message ?? ""}',
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: widget.dismissible ? Colors.black45 : backgroundColor,
          child: InkWell(
            onTap: widget.dismissible ? widget.onDismiss : null,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(32),
                constraints: const BoxConstraints(maxWidth: 300),
                decoration: widget.dismissible ? BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20)]
                ) : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLoader(primaryColor, isDark),
                    if (widget.showMessage && widget.message != null) ...[
                      const SizedBox(height: 24),
                      Text(
                        widget.message!,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: widget.textSize,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoader(Color color, bool isDark) {
    switch (widget.style) {
      case LoadingStyle.network:
        return Lottie.network(
          widget.animationUrl ?? 'https://lottie.host/8053c07e-85c1-4b6a-8664-d2e67d98305c/v93f9zX9rZ.json',
          height: widget.size * 2,
          errorBuilder: (_, __, ___) => Icon(Icons.sync, size: widget.size, color: color),
        );
      case LoadingStyle.dots:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) => AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              final val = (_animation.value + i * 0.2) % 1.0;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 10, height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 1 - val)),
              );
            },
          )),
        );
      case LoadingStyle.pulse:
        return AnimatedBuilder(
          animation: _animation,
          builder: (context, child) => Container(
            width: widget.size, height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 1 - _animation.value),
              border: Border.all(color: color, width: 2),
            ),
            child: Icon(Icons.school_rounded, color: color, size: widget.size * 0.5),
          ),
        );
      case LoadingStyle.bubbles:
        return SizedBox(
          width: widget.size, height: widget.size,
          child: Stack(
            children: List.generate(4, (i) => AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                final angle = (_animation.value * 2 * math.pi) + (i * math.pi / 2);
                return Align(
                  alignment: Alignment(math.cos(angle), math.sin(angle)),
                  child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
                );
              },
            )),
          ),
        );
      case LoadingStyle.spinner:
        return RotationTransition(
          turns: _animation,
          child: Container(
            width: widget.size, height: widget.size,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color.withValues(alpha: 0.2), width: 4)),
            child: CircularProgressIndicator(value: 0.25, strokeWidth: 4, color: color),
          ),
        );
      case LoadingStyle.skeleton:
        return Column(
          children: List.generate(3, (i) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            height: 12, width: widget.size * 2 * (1 - i * 0.2),
            decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, borderRadius: BorderRadius.circular(6)),
          )),
        );
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// 📊 Extensions & Helpers
// ═══════════════════════════════════════════════════════════════

extension LoadingContextExt on BuildContext {
  void showPremiumLoading({String? message, LoadingStyle style = LoadingStyle.dots}) {
    showDialog(
      context: this,
      barrierDismissible: false,
      builder: (_) => PremiumLoading(message: message, style: style, dismissible: true, onDismiss: () => Navigator.pop(this)),
    );
  }

  void hidePremiumLoading() => Navigator.of(this, rootNavigator: true).pop();
}

class PremiumLoadingOverlay {
  static OverlayEntry? _overlayEntry;

  static void show({
    required BuildContext context,
    String? message,
    LoadingStyle style = LoadingStyle.dots,
    Color? primaryColor,
    double size = 60,
  }) {
    if (_overlayEntry != null) return;
    _overlayEntry = OverlayEntry(
      builder: (context) => Material(
        color: Colors.black.withValues(alpha: 0.4),
        child: PremiumLoading(
          message: message,
          style: style,
          primaryColor: primaryColor,
          size: size,
        ),
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  static void hide() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }
}
