import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../desktop/desktop_menu_bar.dart';

class AdaptiveLayout extends StatelessWidget {
  final Widget child;
  
  const AdaptiveLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // إذا كان ويب أو موبايل، نرجع التصميم كما هو
    if (kIsWeb || !Platform.isWindows) {
      return child;
    }

    // إزالة شريط القوائم الافتراضي (الملف - عرض) لأنه يشوه التصميم الزجاجي للديسكتوب
    return Scaffold(
      backgroundColor: Colors.transparent, // للحفاظ على الشفافية
      body: child,
    );
  }
}
