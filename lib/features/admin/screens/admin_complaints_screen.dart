import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:intl/intl.dart' as intl;

class AdminComplaintsScreen extends ConsumerStatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  ConsumerState<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends ConsumerState<AdminComplaintsScreen> {
  final _sb = Supabase.instance.client;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('الشكاوى والاقتراحات 🤝', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _sb
            .from('complaints')
            .stream(primaryKey: ['id'])
            .order('created_at', ascending: false),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState(isDark);
          }

          final complaints = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: complaints.length,
            itemBuilder: (context, index) {
              final item = complaints[index];
              return _buildComplaintCard(context, item, isDark, index);
            },
          );
        },
      ),
    );
  }

  Widget _buildComplaintCard(BuildContext context, Map<String, dynamic> item, bool isDark, int index) {
    final status = item['status'] ?? 'pending';
    final category = item['category'] ?? 'عام';
    final content = item['content'] ?? '';
    final date = DateTime.tryParse(item['created_at'] ?? '') ?? DateTime.now();

    Color categoryColor = Colors.blue;
    if (category.contains('تقنية')) categoryColor = Colors.orange;
    if (category.contains('شحن')) categoryColor = Colors.green;
    if (category.contains('اقتراح')) categoryColor = Colors.purple;

    Widget card = Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: categoryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.label_important_rounded, color: categoryColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(category, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: categoryColor)),
                      Text(intl.DateFormat('yyyy-MM-dd HH:mm').format(date), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
                if (status == 'pending')
                  const Icon(Icons.mark_email_unread_rounded, color: Colors.redAccent, size: 20)
                else
                  const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('محتوى الرسالة:', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  content,
                  style: TextStyle(fontSize: 15, color: isDark ? Colors.white70 : Colors.black87, height: 1.5),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              children: [
                if (status != 'resolved')
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showReplyDialog(context, item),
                      icon: const Icon(Icons.reply_rounded, size: 18),
                      label: Text(item['admin_reply'] != null ? 'تعديل الرد' : 'رد الآن'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                if (status != 'resolved') const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _markAsResolved(context, item['id']),
                    icon: Icon(status == 'resolved' ? Icons.check_circle_rounded : Icons.done_all_rounded, size: 18),
                    label: Text(status == 'resolved' ? 'تم الحل' : 'إغلاق التذكرة'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: status == 'resolved' ? Colors.green : Colors.grey,
                      side: BorderSide(color: status == 'resolved' ? Colors.green : Colors.grey.shade300),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // تحسين الأداء: تفعيل الحركات لأول 10 عناصر فقط لتجنب الـ Jank في القوائم الطويلة
    if (index < 10) {
      return card.animate().fadeIn(delay: (index * 50).ms).slideY(begin: 0.1);
    }
    return card;
  }

  void _showReplyDialog(BuildContext context, Map<String, dynamic> item) {
    final controller = TextEditingController(text: item['admin_reply']);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('الرد على الطالب 💬'),
          content: TextField(
            controller: controller,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: 'اكتب ردك هنا...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              filled: true,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final reply = controller.text.trim();
                if (reply.isEmpty) return;
                try {
                  await _sb.from('complaints').update({
                    'admin_reply': reply,
                    'status': 'replied',
                  }).eq('id', item['id']);
                  if (context.mounted) {
                    Navigator.pop(context);
                    showSuccessSnackBar(context, 'تم إرسال الرد بنجاح! 🚀');
                  }
                } catch (e) {
                  if (context.mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              child: const Text('إرسال الرد ✅', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _markAsResolved(BuildContext context, String id) async {
    try {
      await _sb.from('complaints').update({
        'status': 'resolved',
      }).eq('id', id);
      
      if (context.mounted) showSuccessSnackBar(context, 'تم تعليم الشكوى كـ "تمت المعالجة" ✅');
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, 'فشل التحديث: $e');
    }
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.feedback_outlined, size: 80, color: Colors.grey.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Text('لا توجد شكاوى أو اقتراحات حالياً', style: TextStyle(color: Colors.grey, fontSize: 16)),
        ],
      ),
    );
  }
}
