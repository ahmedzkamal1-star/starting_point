import 'package:flutter/material.dart';

enum SystemStateType {
  security,
  offline,
  maintenance,
  error,
}

class SystemStateConfig {
  final SystemStateType type;
  final String title;
  final String description;
  final IconData icon;
  final Color primaryColor;
  final String actionLabel;
  final VoidCallback onAction;
  final List<String>? details;

  SystemStateConfig({
    required this.type,
    required this.title,
    required this.description,
    required this.icon,
    required this.primaryColor,
    required this.actionLabel,
    required this.onAction,
    this.details,
  });

  /// [V2 Architecture] إعدادات شاشة الأمان (Lockout)
  factory SystemStateConfig.security({required VoidCallback onExit}) {
    return SystemStateConfig(
      type: SystemStateType.security,
      title: 'بيئة غير آمنة ⚠️',
      description: 'عذراً، تطبيق "ون بيكسل" لا يعمل على الأجهزة المخترقة أو المحاكيات غير المصرح بها لحماية خصوصيتك وأمان المحتوى.',
      icon: Icons.gpp_bad_rounded,
      primaryColor: Colors.redAccent,
      actionLabel: 'إغلاق التطبيق آمنياً',
      onAction: onExit,
      details: [
        'تم اكتشاف Root/Jailbreak أو محاكي',
        'تم تقييد الوصول مؤقتاً لغرض الأمان',
      ],
    );
  }

  /// [V2 Architecture] إعدادات شاشة عدم الاتصال (Offline)
  factory SystemStateConfig.offline({required VoidCallback onRetry}) {
    return SystemStateConfig(
      type: SystemStateType.offline,
      title: 'فقدنا الاتصال بالمجرة 🚀',
      description: 'يبدو أنك خارج نطاق التغطية حالياً. تأكد من اتصالك بالإنترنت لنعيدك إلى عالم التميز.',
      icon: Icons.wifi_off_rounded,
      primaryColor: Colors.indigoAccent,
      actionLabel: 'محاولة الاتصال مجدداً',
      onAction: onRetry,
    );
  }
}
