import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'package:google_fonts/google_fonts.dart';

class ThreeDArrowLogo extends StatefulWidget {
  final double size;
  final bool showText;
  final Color? textColor;
  final bool isCircular;

  const ThreeDArrowLogo({
    super.key, 
    this.size = 100,
    this.showText = false,
    this.textColor,
    this.isCircular = false,
  });

  @override
  State<ThreeDArrowLogo> createState() => _ThreeDArrowLogoState();
}

class _ThreeDArrowLogoState extends State<ThreeDArrowLogo> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final double imageSize = widget.size;

    // فقاعة اللوجو المنفصلة عن النص
    Widget logoWithGlow = Stack(
      alignment: Alignment.center,
      children: [
        // Premium Pulsating Glow Effect
        if (isDark)
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              width: imageSize,
              height: imageSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.15),
                    blurRadius: 40,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),

        // The Logo Image
        Image.asset(
          'assets/images/logo.png',
          width: imageSize,
          height: imageSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.rocket_launch_rounded,
              size: imageSize * 0.6,
              color: AppTheme.primaryColor,
            );
          },
        ),
      ],
    );

    // إذا كان دائرياً، نلف اللوجو فقط في الحاوية الدائرية
    if (widget.isCircular) {
      logoWithGlow = Container(
        padding: EdgeInsets.all(imageSize * 0.15),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.1 : 0.05),
              blurRadius: 30,
              spreadRadius: 5,
            ),
          ],
        ),
        child: logoWithGlow,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logoWithGlow,
        if (widget.showText) ...[
          const SizedBox(height: 16),
          Text(
            'ابدأ رحلتك التعليمية بأمان ✨',
            textAlign: TextAlign.center,
            style: GoogleFonts.tajawal(
              fontSize: (imageSize * 0.15).clamp(12.0, 20.0),
              fontWeight: FontWeight.bold,
              color: widget.textColor ?? (isDark ? Colors.white.withValues(alpha: 0.8) : const Color(0xFF1E293B)),
              letterSpacing: 0.5,
            ),
          ),
        ],
      ],
    );
  }
}
