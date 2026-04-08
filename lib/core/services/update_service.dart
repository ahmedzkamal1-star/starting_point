import 'package:package_info_plus/package_info_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

class UpdateService {
  static final _firestore = FirebaseFirestore.instance;

  /// فحص إذا كان هناك تحديث جديد متاح
  static Future<Map<String, dynamic>?> checkForUpdate() async {
    try {
      // 1. الحصول على معلومات الإصدار الحالي للجهاز
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      String currentVersion = packageInfo.version;

      // 2. جلب معلومات الإصدار من Firestore
      DocumentSnapshot doc = await _firestore.collection('app_config').doc('version').get();
      
      if (!doc.exists) return null;

      final data = doc.data() as Map<String, dynamic>;
      String latestVersion = data['latest_version'] ?? '1.0.0';
      String downloadUrl = data['download_url'] ?? '';
      bool isForced = data['is_forced'] ?? false;

      // 3. مقارنة الإصدارات
      if (_isNewerVersion(latestVersion, currentVersion)) {
        return {
          'latestVersion': latestVersion,
          'downloadUrl': downloadUrl,
          'isForced': isForced,
        };
      }
    } catch (e) {
      debugPrint("Error checking for update: $e");
    }
    return null;
  }

  /// مقارنة بسيطة لإصدارات (e.g. 1.1.0 > 1.0.0)
  static bool _isNewerVersion(String latest, String current) {
    List<int> latestParts = latest.split('.').map(int.parse).toList();
    List<int> currentParts = current.split('.').map(int.parse).toList();

    for (int i = 0; i < latestParts.length; i++) {
      if (i >= currentParts.length) return true;
      if (latestParts[i] > currentParts[i]) return true;
      if (latestParts[i] < currentParts[i]) return false;
    }
    return false;
  }

  /// إظهار نافذة التحديث
  static void showUpdateDialog(BuildContext context, Map<String, dynamic> updateInfo) {
    showDialog(
      context: context,
      barrierDismissible: !updateInfo['isForced'],
      builder: (context) => WillPopScope(
        onWillPop: () async => !updateInfo['isForced'],
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.system_update_rounded, color: Colors.blueAccent),
              const SizedBox(width: 10),
              const Text('تحديث جديد متاح! 🚀'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'يتوفر إصدار جديد (${updateInfo['latestVersion']}) من تطبيق "نقطة البداية". يرجى التحديث للحصول على أحدث الميزات وتحسينات الأمان.',
                style: const TextStyle(height: 1.5),
              ),
              if (updateInfo['isForced'])
                const Padding(
                  padding: EdgeInsets.only(top: 12.0),
                  child: Text(
                    'هذا التحديث إجباري للاستمرار في استخدام المنصة 🛡️',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          actions: [
            if (!updateInfo['isForced'])
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('لاحقاً', style: TextStyle(color: Colors.grey)),
              ),
            ElevatedButton(
              onPressed: () async {
                final url = Uri.parse(updateInfo['downloadUrl']);
                if (await canLaunchUrl(url)) {
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('تحديث الآن', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
