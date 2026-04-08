import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_theme.dart';

class AdminViolationsTab extends StatelessWidget {
  const AdminViolationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل التعديات والأمان 🛡️🚨'),
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('violations')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 80, color: Colors.grey.withOpacity(0.3)),
                  const SizedBox(height: 16),
                  const Text('لا توجد تعديات مسجلة حالياً', style: TextStyle(color: Colors.grey)),
                  const Text('نظام الحماية يعمل بكفاءة 💯', style: TextStyle(color: AppTheme.primaryColor)),
                ],
              ),
            );
          }

          final violations = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: violations.length,
            itemBuilder: (context, index) {
              final data = violations[index].data() as Map<String, dynamic>;
              return _buildViolationCard(data, index);
            },
          );
        },
      ),
    );
  }

  Widget _buildViolationCard(Map<String, dynamic> data, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.redAccent, width: 0.5),
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Colors.redAccent,
          child: Icon(Icons.warning_amber_rounded, color: Colors.white),
        ),
        title: Text(data['userName'] ?? 'طالب مجهول', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('النوع: ${data['type'] ?? 'محاولة تصوير شاشة'}'),
            Text('الوقت: ${data['timestamp']?.toDate()?.toString().split('.')[0] ?? 'غير معروف'}'),
          ],
        ),
        trailing: TextButton(
          onPressed: () {
            // منطق تجميد الحساب فوراً
          },
          child: const Text('تجميد الحساب', style: TextStyle(color: Colors.redAccent)),
        ),
      ),
    ).animate().shake(delay: (200 * index).ms);
  }
}
