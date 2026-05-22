import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/services/support_service.dart';
import '../../auth/providers/auth_provider.dart';

class ComplaintsAssistantScreen extends ConsumerStatefulWidget {
  const ComplaintsAssistantScreen({super.key});

  @override
  ConsumerState<ComplaintsAssistantScreen> createState() => _ComplaintsAssistantScreenState();
}

class _ComplaintsAssistantScreenState extends ConsumerState<ComplaintsAssistantScreen> {
  final _complaintController = TextEditingController();
  String _selectedCategory = 'مشكلة تقنية';
  bool _isSending = false;

  @override
  void dispose() {
    _complaintController.dispose();
    super.dispose();
  }

  Future<void> _submitComplaint() async {
    final text = _complaintController.text.trim();
    if (text.isEmpty) {
      showErrorSnackBar(context, 'يرجى كتابة تفاصيل الشكوى أولاً');
      return;
    }

    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    setState(() => _isSending = true);
    try {
      await ref.read(supportServiceProvider).submitComplaint(
        userId: user.uid,
        category: _selectedCategory,
        content: text,
      );

      if (mounted) {
        showSuccessSnackBar(context, 'تم إرسال بلاغك بنجاح! سيتم الرد عليك قريباً ✅');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الإرسال: تأكد من اتصال الإنترنت');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('المساعد والشكاوى 🤝', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAssistantHeader(isDark),
              const SizedBox(height: 32),
              const Text('إرسال شكوى أو اقتراح', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildCategorySelector(isDark),
              const SizedBox(height: 16),
              _buildTextField(isDark),
              const SizedBox(height: 24),
              _buildSubmitButton(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAssistantHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: const Icon(Icons.support_agent_rounded, color: AppTheme.primaryColor, size: 40),
          ),
          const SizedBox(width: 20),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تحتاج مساعدة؟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text('فريقنا جاهز للرد على استفساراتك وحل مشاكلك في أسرع وقت.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideX(begin: 0.1);
  }

  Widget _buildCategorySelector(bool isDark) {
    final categories = ['مشكلة تقنية', 'شكوى كورس', 'اقتراح تطوير', 'شحن المحفظة', 'أخرى'];
    return Wrap(
      spacing: 10, runSpacing: 10,
      children: categories.map((cat) {
        final isSelected = _selectedCategory == cat;
        return GestureDetector(
          onTap: () => setState(() => _selectedCategory = cat),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(cat, style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.black87))),
          ),
        );
      }).toList(),
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildTextField(bool isDark) {
    return TextField(
      controller: _complaintController,
      maxLines: 5,
      decoration: InputDecoration(
        hintText: 'اكتب تفاصيل الشكوى هنا...',
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.all(20),
      ),
    ).animate().fadeIn(delay: 400.ms);
  }

  Widget _buildSubmitButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton(
        onPressed: _isSending ? null : _submitComplaint,
        style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
        child: _isSending ? const CircularProgressIndicator(color: Colors.white) : const Text('إرسال الآن 🚀', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    ).animate().fadeIn(delay: 600.ms).scale();
  }
}
