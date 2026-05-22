import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/services/support_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../auth/providers/auth_provider.dart';

class SupportComplaintsScreen extends ConsumerStatefulWidget {
  final String? courseId;
  final String? teacherId;

  const SupportComplaintsScreen({super.key, this.courseId, this.teacherId});

  @override
  ConsumerState<SupportComplaintsScreen> createState() => _SupportComplaintsScreenState();
}

class _SupportComplaintsScreenState extends ConsumerState<SupportComplaintsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submitComplaint() async {
    if (!_formKey.currentState!.validate()) return;

    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) {
      if (mounted) showErrorSnackBar(context, 'يرجى تسجيل الدخول أولاً لتقديم شكوى');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      String content = _descController.text.trim();
      if (widget.courseId != null) content = "[ID الكورس: ${widget.courseId}]\n$content";
      if (widget.teacherId != null) content = "[ID المدرس: ${widget.teacherId}]\n$content";

      await ref.read(supportServiceProvider).submitComplaint(
        userId: user.uid,
        category: _subjectController.text.trim(),
        content: content,
      );

      if (mounted) {
        showSuccessSnackBar(context, 'تم إرسال شكواك بنجاح. سنرد عليك في أقرب وقت! 🙏');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('مركز الدعم والشكاوى 🎧', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('كيف يمكننا مساعدتك؟', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('فريق نُقطة بداية يهتم بكل ملاحظة ترسلها لتحسين تجربتك التعليمية.', style: TextStyle(color: Colors.grey, fontSize: 13)),
              const SizedBox(height: 32),
              
              TextFormField(
                controller: _subjectController,
                decoration: InputDecoration(
                  labelText: 'عنوان الشكوى (مثلاً: مشكلة في الفيديو)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                  prefixIcon: const Icon(Icons.title),
                ),
                validator: (v) => v!.isEmpty ? 'يرجى كتابة عنوان' : null,
              ),
              const SizedBox(height: 20),
              
              TextFormField(
                controller: _descController,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: 'اشرح المشكلة بالتفصيل...',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                  prefixIcon: const Padding(padding: EdgeInsets.only(bottom: 110), child: Icon(Icons.description_outlined)),
                ),
                validator: (v) => v!.length < 10 ? 'يرجى كتابة وصف أطول قليلاً' : null,
              ),
              const SizedBox(height: 40),
              
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitComplaint,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  child: _isSubmitting 
                    ? const CircularProgressIndicator(color: Colors.white) 
                    : const Text('إرسال الآن 🚀', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
