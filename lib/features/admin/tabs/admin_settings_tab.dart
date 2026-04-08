import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screens/coupon_management_screen.dart';
import '../../../core/providers/theme_provider.dart';
import '../../auth/login_screen.dart';
import '../../auth/providers/auth_provider.dart';

class AdminSettingsTab extends ConsumerStatefulWidget {
  const AdminSettingsTab({super.key});

  @override
  ConsumerState<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<AdminSettingsTab> {
  bool isMaintenanceMode = false;
  bool allowNewRegistrations = true;
  bool requireCourseApproval = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تحكم النظام الخطير')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionHeader(context, 'حالة المنصة (أوامر فورية)'),
          Card(
            child: SwitchListTile(
              title: const Text('الوضع المظلم (Dark Mode) 🌙', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('تبديل ألوان التطبيق إلى اللون الأسود المريح للعين.'),
              value: ref.watch(themeProvider) == ThemeMode.dark,
              onChanged: (val) {
                ref.read(themeProvider.notifier).toggleTheme();
              },
            ),
          ),
          Card(
            color: isMaintenanceMode ? Colors.redAccent.withOpacity(0.1) : null,
            child: SwitchListTile(
              title: const Text('وضع الصيانة (Maintenance Mode) 🛑', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('يمنع دخول الطلاب ويعرض رسالة "المنصة تحت الصيانة".'),
              value: isMaintenanceMode,
              activeColor: Colors.redAccent,
              onChanged: (val) => setState(() => isMaintenanceMode = val),
            ),
          ),
          Card(
            child: SwitchListTile(
              title: const Text('السماح بالتسجيل الجديد'),
              subtitle: const Text('فتح أو إغلاق إنشاء الحسابات للطلاب الجدد.'),
              value: allowNewRegistrations,
              onChanged: (val) => setState(() => allowNewRegistrations = val),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'إدارة الكورسات والمدرسين'),
          Card(
            child: SwitchListTile(
              title: const Text('موافقة الإدارة قبل النشر'),
              subtitle: const Text('إلزام مراجعة الكورسات المرفوعة قبل نشرها للطلاب.'),
              value: requireCourseApproval,
              onChanged: (val) => setState(() => requireCourseApproval = val),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'إدارة تحديثات التطبيق 🚀'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.update, color: Colors.blueAccent),
              title: const Text('إصدار جديد متاح أونلاين'),
              subtitle: const Text('تغيير رقم الإصدار ورابط التحميل للطلاب.'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => _showUpdateControlDialog(context),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'إجراءات ونظام وتنبيهات'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.campaign, color: Colors.orange),
              title: const Text('إرسال إشعار عام (للجميع)'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => _showNotificationDialog(context),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_offer, color: Colors.blue),
              title: const Text('الكوبونات والتخفيضات'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CouponManagementScreen()),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'صيانة متقدمة 🛑'),
          Card(
            color: Colors.red.withOpacity(0.05),
            child: ListTile(
              leading: const Icon(Icons.delete_sweep, color: Colors.red),
              title: const Text('تنظيف قاعدة البيانات (Reset)', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              subtitle: const Text('حذف كافة البيانات الوهمية والمستخدمين (إجراء خطير).'),
              onTap: () => _showResetDialog(context),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: () {
                ref.read(authControllerProvider.notifier).logout();
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showResetDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحذير نهائي! 🛑'),
        content: const Text('هذا الإجراء سيقوم بحذف كافة المستخدمين المسجلين في Firestore. هل أنت متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final users = await FirebaseFirestore.instance.collection('users').get();
              for (var doc in users.docs) {
                await doc.reference.delete();
              }
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تنظيف قاعدة البيانات بنجاح!')));
              }
            },
            child: const Text('حذف الآن', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }


  void _showUpdateControlDialog(BuildContext context) {
    final versionController = TextEditingController(text: '1.0.1');
    final urlController = TextEditingController(text: 'https://example.com/app.apk');
    bool isForced = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('إطلاق تحديث جديد 🚀'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: versionController,
                decoration: const InputDecoration(labelText: 'رقم الإصدار الجديد (e.g. 1.0.1)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlController,
                decoration: const InputDecoration(labelText: 'رابط تحميل الـ APK'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('تحديث إجباري؟ 🛑'),
                value: isForced,
                onChanged: (val) => setDialogState(() => isForced = val),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                await FirebaseFirestore.instance.collection('app_config').doc('version').set({
                  'latest_version': versionController.text.trim(),
                  'download_url': urlController.text.trim(),
                  'is_forced': isForced,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إطلاق التحديث الجديد بنجاح! 🚀')));
                }
              },
              child: const Text('حفظ ونشر الآن'),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إرسال إشعار للجميع 📢'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TextField(
              decoration: InputDecoration(labelText: 'عنوان التنبيه'),
            ),
            const SizedBox(height: 12),
            const TextField(
              decoration: InputDecoration(labelText: 'نص الرسالة'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم إرسال الإشعار لجميع الطلاب بنجاح!')),
              );
            },
            child: const Text('إرسال الآن'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, right: 4, top: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.grey),
      ),
    );
  }
}
