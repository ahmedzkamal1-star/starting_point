import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/system_state_config.dart';

class SystemStateScreen extends StatelessWidget {
  final SystemStateConfig config;
  
  const SystemStateScreen({super.key, required this.config});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: Stack(
        children: [
          // Cinematic Background Blobs (Optimized)
          _buildBlob(top: -100, right: -100, color: config.primaryColor.withValues(alpha: 0.15)),
          _buildBlob(bottom: -100, left: -100, color: Colors.blueAccent.withValues(alpha: 0.1)),

          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animated Icon with Lifecycle Control
                  _buildAnimatedIcon(),

                  const SizedBox(height: 40),

                  // Glassmorphic Info Card (Performance Optimized)
                  _buildInfoCard(context),
                  
                  const SizedBox(height: 56),

                  // Action Button
                  _buildActionButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedIcon() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: config.primaryColor.withValues(alpha: 0.05),
        shape: BoxShape.circle,
        border: Border.all(color: config.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Icon(
        config.icon,
        size: 80,
        color: config.primaryColor.withValues(alpha: 0.8),
      ),
    )
    .animate(onPlay: (c) => c.repeat(reverse: true))
    .scale(duration: 2.seconds, begin: const Offset(0.95, 0.95), end: const Offset(1.05, 1.05))
    .shimmer(duration: 3.seconds, color: Colors.white12);
  }

  Widget _buildInfoCard(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        // [PERFORMANCE] تقليل الـ Sigma لزيادة الـ FPS على الأجهزة الضعيفة
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            children: [
              Text(
                config.title,
                textAlign: TextAlign.center,
                style: GoogleFonts.tajawal(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),
              
              const SizedBox(height: 16),
              
              Text(
                config.description,
                textAlign: TextAlign.center,
                style: GoogleFonts.tajawal(
                  color: Colors.white60,
                  fontSize: 14,
                  height: 1.6,
                ),
              ).animate().fadeIn(delay: 400.ms),

              if (config.details != null) ...[
                const SizedBox(height: 24),
                const Divider(height: 1, color: Colors.white10),
                const SizedBox(height: 24),
                ...config.details!.map((detail) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: config.primaryColor, size: 16),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          detail,
                          style: GoogleFonts.tajawal(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )),
              ],
            ],
          ),
        ),
      ),
    ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildActionButton() {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [config.primaryColor, config.primaryColor.withValues(alpha: 0.7)],
        ),
        boxShadow: [
          BoxShadow(
            color: config.primaryColor.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: ElevatedButton(
        onPressed: config.onAction,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        child: Text(
          config.actionLabel,
          style: GoogleFonts.tajawal(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white),
        ),
      ),
    ).animate(onPlay: (c) => c.repeat(reverse: true))
     .shimmer(duration: 3.seconds, color: Colors.white24);
  }

  Widget _buildBlob({double? top, double? right, double? left, double? bottom, required Color color}) {
    return Positioned(
      top: top, right: right, left: left, bottom: bottom,
      child: Container(
        width: 400,
        height: 400,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)],
        ),
      ),
    );
  }
}
