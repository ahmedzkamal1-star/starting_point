import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_theme.dart';

class PremiumDialogs {
  static Future<void> showError(BuildContext context, String message, {String title = 'تنبيه مهم ⚠️', IconData? icon}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => _buildDialog(
        context: context,
        icon: icon ?? Icons.error_outline_rounded,
        iconColor: Colors.redAccent,
        title: title,
        message: message,
        btnText: 'فهمت، سأحاول مجدداً',
        btnColor: Colors.redAccent,
        onTap: () => Navigator.pop(context),
      ).animate().scale(duration: const Duration(milliseconds: 400), curve: Curves.easeOutBack).fadeIn(),
    );
  }

  static Future<void> showSuccess(BuildContext context, String message, {String title = 'تم بنجاح! 🎉'}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => _buildDialog(
        context: context,
        icon: Icons.check_circle_rounded,
        iconColor: Colors.greenAccent,
        title: title,
        message: message,
        btnText: 'رائع!',
        btnColor: Colors.greenAccent.withAlpha(200),
        textColor: Colors.black87,
        onTap: () => Navigator.pop(context),
      ).animate().scale(duration: const Duration(milliseconds: 400), curve: Curves.easeOutBack).fadeIn(),
    );
  }

  static Future<void> showInfo(BuildContext context, String message, {String title = 'تنبيه 💡', String btnText = 'حسناً'}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => _buildDialog(
        context: context,
        icon: Icons.info_outline_rounded,
        iconColor: AppTheme.primaryColor,
        title: title,
        message: message,
        btnText: btnText,
        btnColor: AppTheme.primaryColor,
        onTap: () => Navigator.pop(context),
      ).animate().scale(duration: const Duration(milliseconds: 400), curve: Curves.easeOutBack).fadeIn(),
    );
  }

  static Future<bool?> showAction(BuildContext context, String title, String message, {String btnText = 'تأكيد العملية ✅', Color? btnColor, bool isDestructive = false}) {
    final color = btnColor ?? (isDestructive ? Colors.redAccent : AppTheme.primaryColor);
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 40),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(35),
            border: Border.all(color: color.withValues(alpha: 0.2)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 40)],
          ),
          child: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Colors.grey, height: 1.5)),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(btnText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ).animate().scale(duration: const Duration(milliseconds: 400), curve: Curves.easeOutBack).fadeIn(),
    );
  }

  /// [جديد] إضافة نافذة تحميل أنيقة مع رسالة مخصصة
  static Future<void> showLoadingDialog(BuildContext context, String message) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 40),
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 40)],
          ),
          child: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(strokeWidth: 3),
                const SizedBox(height: 24),
                Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // دالة مساعدة لتقليل تكرار الكود (DRY Principle)
  static Widget _buildDialog({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String message,
    required String btnText,
    required Color btnColor,
    Color textColor = Colors.white,
    required VoidCallback onTap,
  }) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 40),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(35),
          border: Border.all(color: iconColor.withValues(alpha: 0.3), width: 1.5),
          boxShadow: [
            BoxShadow(color: iconColor.withValues(alpha: 0.15), blurRadius: 30, spreadRadius: 5)
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: Icon(icon, color: iconColor, size: 50),
              ).animate().shake(hz: 4, curve: Curves.easeInOut),
              const SizedBox(height: 24),
              Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: iconColor), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(message, style: const TextStyle(fontSize: 14, color: Colors.grey, height: 1.5), textAlign: TextAlign.center),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onTap,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: btnColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                  ),
                  child: Text(btnText, style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
