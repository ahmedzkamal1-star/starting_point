import 'package:flutter/material.dart';

class ProfileFrameWidget extends StatelessWidget {
  final Widget child;
  final String? frameType;
  final double radius;

  const ProfileFrameWidget({
    super.key,
    required this.child,
    this.frameType,
    this.radius = 40.0,
  });

  @override
  Widget build(BuildContext context) {
    if (frameType == null || frameType!.isEmpty) {
      return child;
    }

    return Container(
      padding: EdgeInsets.all(radius * 0.15),
      decoration: _getDecoration(frameType!),
      child: child,
    );
  }

  BoxDecoration _getDecoration(String type) {
    switch (type) {
      case 'fire':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Colors.yellow, Colors.orange, Colors.red, Colors.deepOrange],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.red.withValues(alpha: 0.6), blurRadius: radius * 0.3, spreadRadius: 2)],
        );
      case 'gold':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFFFDF00), Color(0xFFD4AF37), Color(0xFF996515), Color(0xFFD4AF37)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
          boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.5), blurRadius: radius * 0.25)],
        );
      case 'diamond':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Colors.white, Colors.cyanAccent, Colors.lightBlueAccent, Colors.cyan],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.cyanAccent.withValues(alpha: 0.6), blurRadius: radius * 0.4, spreadRadius: 1)],
        );
      case 'neon':
        return BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.purpleAccent, width: radius * 0.08),
          boxShadow: [
            BoxShadow(color: Colors.purpleAccent.withValues(alpha: 0.8), blurRadius: radius * 0.4, spreadRadius: 2),
            BoxShadow(color: Colors.blueAccent.withValues(alpha: 0.6), blurRadius: radius * 0.6, spreadRadius: 0),
          ],
        );
      // === الإطارات الجديدة ===
      case 'emerald':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF00C853), Color(0xFF1B5E20), Color(0xFF4CAF50)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.greenAccent.withValues(alpha: 0.5), blurRadius: radius * 0.35, spreadRadius: 2)],
        );
      case 'galaxy':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF1A237E), Color(0xFF6A1B9A), Color(0xFFE040FB), Color(0xFF00BCD4)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.deepPurple.withValues(alpha: 0.7), blurRadius: radius * 0.5, spreadRadius: 1)],
        );
      case 'rainbow':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Colors.red, Colors.orange, Colors.yellow, Colors.green, Colors.blue, Colors.purple],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.pinkAccent.withValues(alpha: 0.4), blurRadius: radius * 0.3, spreadRadius: 2)],
        );
      case 'ice':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFE3F2FD), Color(0xFF90CAF9), Color(0xFF42A5F5), Color(0xFF1565C0)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
          boxShadow: [BoxShadow(color: Colors.lightBlue.withValues(alpha: 0.5), blurRadius: radius * 0.35, spreadRadius: 1)],
        );
      case 'royal':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF4A148C), Color(0xFF7B1FA2), Color(0xFFFFD700)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.purple.withValues(alpha: 0.6), blurRadius: radius * 0.4, spreadRadius: 2)],
        );
      case 'nature':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF2E7D32), Color(0xFF81C784), Color(0xFF388E3C)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
          boxShadow: [BoxShadow(color: Colors.green.withValues(alpha: 0.5), blurRadius: radius * 0.3, spreadRadius: 1)],
        );
      case 'sun':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFFF9800), Color(0xFFFFEB3B), Color(0xFFFF5722)],
            begin: Alignment.centerLeft, end: Alignment.centerRight,
          ),
          boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: 0.7), blurRadius: radius * 0.4, spreadRadius: 2)],
        );
      case 'shadow':
        return BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFF212121), Color(0xFF424242), Color(0xFFB71C1C)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: Colors.red.withValues(alpha: 0.3), blurRadius: radius * 0.5, spreadRadius: 2)],
        );
      default:
        return const BoxDecoration(shape: BoxShape.circle);
    }
  }

  static String getFrameName(String type) {
    switch (type) {
      case 'fire': return 'إطار النار 🔥';
      case 'gold': return 'إطار ذهبي 👑';
      case 'diamond': return 'إطار الماسة 💎';
      case 'neon': return 'إطار نيون ✨';
      case 'emerald': return 'الزمردة 💚';
      case 'galaxy': return 'إطار المجرة 🌌';
      case 'rainbow': return 'قوس قزح 🌈';
      case 'ice': return 'إطار الجليد 🧊';
      case 'royal': return 'الإطار الملكي 💜';
      case 'nature': return 'إطار الطبيعة 🌿';
      case 'sun': return 'إطار الشمس ☀️';
      case 'shadow': return 'إطار الظلال 🌑';
      default: return 'إطار عادي';
    }
  }

  static int getFrameCost(String type) {
    switch (type) {
      case 'fire': return 300;
      case 'neon': return 500;
      case 'gold': return 1000;
      case 'diamond': return 1500;
      case 'emerald': return 700;
      case 'galaxy': return 2000;
      case 'rainbow': return 1200;
      case 'ice': return 800;
      case 'royal': return 2500;
      case 'nature': return 600;
      case 'sun': return 900;
      case 'shadow': return 1800;
      default: return 0;
    }
  }
}
