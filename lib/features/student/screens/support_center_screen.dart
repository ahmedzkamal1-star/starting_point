import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';

class SupportCenterScreen extends ConsumerStatefulWidget {
  const SupportCenterScreen({super.key});

  @override
  ConsumerState<SupportCenterScreen> createState() => _SupportCenterScreenState();
}

class _SupportCenterScreenState extends ConsumerState<SupportCenterScreen> {
  final _sb = Supabase.instance.client;
  final _messageController = TextEditingController();
  final _titleController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _messageController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _sendComplaint() async {
    if (_titleController.text.trim().isEmpty || _messageController.text.trim().isEmpty) {
      showErrorSnackBar(context, 'يرجى ملء جميع الحقول 📝');
      return;
    }

    setState(() => _isSending = true);
    try {
      final user = _sb.auth.currentUser;
      if (user == null) return;

      final userData = await _sb.from('profiles').select('name').eq('id', user.id).maybeSingle();
      final userName = userData?['name'] ?? 'طالب مجهول';

      await _sb.from('complaints').insert({
        'user_id': user.id,
        'category': _titleController.text.trim(),
        'content': '${_messageController.text.trim()}\n\n(مرسل بواسطة: $userName)',
        'status': 'pending',
      });

      _titleController.clear();
      _messageController.clear();
      if (mounted) {
        PremiumDialogs.showSuccess(context, 'تم إرسال رسالتك بنجاح! سيرد عليك فريق الدعم في أقرب وقت. 🚀');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _launchWhatsApp() async {
    const phone = "+201012345678"; // 👈 استبدله برقم واتساب الدعم الخاص بك
    final url = "https://wa.me/$phone?text=${Uri.encodeComponent('مرحباً، أحتاج مساعدة في تطبيق ون بيكسل ✨')}";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } else {
      if (mounted) showErrorSnackBar(context, 'لا يمكن فتح واتساب حالياً 📱');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('مركز الدعم الفني 🎧', style: TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: SizedBox(
          width: MediaQuery.of(context).size.width > 900 ? 800 : MediaQuery.of(context).size.width,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildQuickContactCard(isDark),
                const SizedBox(height: 32),
                const Text('أرسل رسالة للإدارة 📝', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                _buildMessageForm(isDark),
                const SizedBox(height: 32),
                const Text('رسائلك السابقة 🕒', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                _buildComplaintsList(isDark),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickContactCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.7)]),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تحتاج مساعدة فورية؟', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                SizedBox(height: 8),
                Text('تواصل معنا عبر واتساب مباشرة وسنرد عليك في أسرع وقت.', style: TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton(
            onPressed: _launchWhatsApp,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: const Icon(Icons.chat_rounded, size: 28),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: 0.2);
  }

  Widget _buildMessageForm(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              hintText: 'موضوع الرسالة (مثلاً: مشكلة في الدفع)',
              prefixIcon: const Icon(Icons.label_important_outline_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              filled: true,
              fillColor: isDark ? Colors.black26 : Colors.grey.shade100,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _messageController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'اكتب تفاصيل مشكلتك أو استفسارك هنا...',
              prefixIcon: const Icon(Icons.chat_bubble_outline_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
              filled: true,
              fillColor: isDark ? Colors.black26 : Colors.grey.shade100,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _isSending ? null : _sendComplaint,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              child: _isSending 
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('إرسال الرسالة الآن 🚀', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplaintsList(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _sb
          .from('complaints')
          .stream(primaryKey: ['id'])
          .eq('user_id', _sb.auth.currentUser?.id ?? '')
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 32),
                  const SizedBox(height: 12),
                  Text('تعذر تحميل الرسائل: ${snapshot.error}', 
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () => setState(() {}), 
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 60),
              child: Column(
                children: [
                  const SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(strokeWidth: 3, color: AppTheme.primaryColor),
                  ),
                  const SizedBox(height: 20),
                  Text('جاري جلب رسائلك...', style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        }

        final items = snapshot.data ?? [];
        
        if (items.isEmpty) {
          return Center(
            child: Column(
              children: [
                const SizedBox(height: 20),
                Icon(Icons.history_rounded, size: 48, color: Colors.grey.withValues(alpha: 0.3)),
                const SizedBox(height: 12),
                const Text('لا توجد رسائل سابقة', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final status = item['status'];
            Color statusColor = Colors.orange;
            String statusText = 'قيد الانتظار ⏳';
            
            if (status == 'replied') {
              statusColor = Colors.green;
              statusText = 'تم الرد ✅';
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
              ),
              child: ExpansionTile(
                title: Text(item['category'] ?? 'عام', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(statusText, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.bold)),
                childrenPadding: const EdgeInsets.all(16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('رسالتك:', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(item['content'] ?? ''),
                  if (item['admin_reply'] != null) ...[
                    const Divider(height: 24),
                    const Text('رد الإدارة:', style: TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(item['admin_reply'], style: const TextStyle(fontStyle: FontStyle.italic)),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
