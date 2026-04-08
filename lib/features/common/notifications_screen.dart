import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // قائمة تجريبية للتنبيهات (سيتم ربطها بـ Firestore لاحقاً)
    final List<Map<String, dynamic>> _mockNotifications = [
      {
        "title": "تم إضافة درس جديد 📚",
        "desc": "تم رفع الدرس الثالث في مادة الفيزياء: قوانين نيوتن.",
        "time": "منذ ساعتين",
        "type": "lesson",
      },
      {
        "title": "تم تفعيل حماية الأمان 🛡️",
        "desc": "تم تحديث نظام الحماية الخاص بك لضمان تجربة تعليمية أكثر أماناً.",
        "time": "أمس",
        "type": "security",
      },
      {
        "title": "مبروك! حصلت على 10 نقاط 🌟",
        "desc": "تقديراً لنجاحك في الاختبار الأخير، تم إضافة 10 نقاط لمحفظتك.",
        "time": "منذ يومين",
        "type": "points",
      },
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('التنبيهات 🔔'),
          centerTitle: true,
        ),
        body: _mockNotifications.isEmpty
            ? const Center(child: Text('لا يوجد تنبيهات حالياً'))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _mockNotifications.length,
                itemBuilder: (context, index) {
                  final note = _mockNotifications[index];
                  return _buildNotificationCard(note, index);
                },
              ),
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> note, int index) {
    IconData icon;
    Color iconColor;

    switch (note['type']) {
      case 'lesson':
        icon = Icons.book_outlined;
        iconColor = AppTheme.primaryColor;
        break;
      case 'security':
        icon = Icons.security_outlined;
        iconColor = Colors.green;
        break;
      case 'points':
        icon = Icons.stars_outlined;
        iconColor = Colors.orange;
        break;
      default:
        icon = Icons.notifications_none;
        iconColor = Colors.grey;
    }

    return Card(
      elevation: 0,
      color: AppTheme.surfaceDark,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: iconColor.withOpacity(0.1)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        title: Text(
          note['title'],
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Text(
          note['desc'],
          style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14),
        ),
        trailing: Text(
          note['time'],
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
      ),
    ).animate().fadeIn(delay: (100 * index).ms).slideX(begin: 0.1, duration: 400.ms);
  }
}
