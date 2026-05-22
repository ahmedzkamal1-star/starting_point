import 'package:flutter/material.dart';

class AppTransitions {
  /// حركة Slide من اليمين مع Zoom خفيف (مناسبة لإنشاء حساب)
  static Route slideZoomRoute(Widget page, {Duration duration = const Duration(milliseconds: 500)}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOutCubic;

        var slideAnimation = Tween(begin: begin, end: end).animate(
          CurvedAnimation(parent: animation, curve: curve),
        );
        
        var scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: curve),
        );

        return SlideTransition(
          position: slideAnimation,
          child: ScaleTransition(
            scale: scaleAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: duration,
    );
  }

  /// حركة Slide من الأسفل للأعلى (مناسبة لنسيت كلمة المرور أو رفع الشاشات)
  static Route slideUpRoute(Widget page, {Duration duration = const Duration(milliseconds: 600)}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0);
        const end = Offset.zero;
        const curve = Curves.easeOutBack;

        var tween = Tween(begin: begin, end: end).animate(
          CurvedAnimation(parent: animation, curve: curve),
        );

        return SlideTransition(
          position: tween,
          child: child,
        );
      },
      transitionDuration: duration,
    );
  }

  /// حركة Fade مع Scale (مناسبة لشاشة البداية / Splash Screen)
  static Route fadeScaleRoute(Widget page, {Duration duration = const Duration(milliseconds: 800)}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        var fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeIn),
        );
        
        var scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.elasticOut),
        );

        return FadeTransition(
          opacity: fadeAnimation,
          child: ScaleTransition(
            scale: scaleAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: duration,
    );
  }

  /// حركة ناعمة جداً تجمع بين التلاشي والزحزحة الأفقية البسيطة (مثل الويب الحديث)
  static Route premiumSmoothRoute(Widget page, {Duration duration = const Duration(milliseconds: 600)}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const curve = Curves.easeInOutCubic;
        
        var slideAnimation = Tween<Offset>(
          begin: const Offset(0.05, 0), // زحزحة بسيطة جداً
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: curve));

        var fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: const Interval(0.0, 0.6, curve: curve)),
        );

        var scaleAnimation = Tween<double>(begin: 0.98, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: curve),
        );

        return FadeTransition(
          opacity: fadeAnimation,
          child: SlideTransition(
            position: slideAnimation,
            child: ScaleTransition(
              scale: scaleAnimation,
              child: child,
            ),
          ),
        );
      },
      transitionDuration: duration,
    );
  }
}
