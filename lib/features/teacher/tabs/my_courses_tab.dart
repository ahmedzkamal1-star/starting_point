import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class MyCoursesTab extends StatelessWidget {
  const MyCoursesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مكتبة كورساتي')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        itemBuilder: (context, index) {
          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                Container(
                  height: 140,
                  width: double.infinity,
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  child: const Icon(Icons.video_collection_outlined, size: 50, color: AppTheme.primaryColor),
                ),
                ListTile(
                  title: Text('كورس المادة العلمية ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('12 فيديو | 450 طالب مشترك'),
                  trailing: PopupMenuButton<String>(
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Text('تعديل الكورس')),
                      const PopupMenuItem(value: 'stats', child: Text('إحصائيات مفصلة')),
                      const PopupMenuItem(value: 'delete', child: Text('حذف الكورس', style: TextStyle(color: Colors.red))),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
