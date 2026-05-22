import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';

class RedeemCodeDialog extends StatefulWidget {
  const RedeemCodeDialog({super.key});

  @override
  State<RedeemCodeDialog> createState() => _RedeemCodeDialogState();
}

class _RedeemCodeDialogState extends State<RedeemCodeDialog> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _redeemCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() { _isLoading = true; _error = null; });

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception('يجب تسجيل الدخول أولاً');

      // 1. Find the code
      final invite = await supabase
          .from('course_invites')
          .select('*, courses(title)')
          .eq('code', code)
          .eq('is_active', true)
          .maybeSingle();

      if (invite == null) {
        setState(() { _error = 'كود غير صحيح أو منتهي الصلاحية ❌'; _isLoading = false; });
        return;
      }

      if (invite['current_uses'] >= invite['max_uses']) {
        setState(() { _error = 'عذراً، هذا الكود استنفد عدد مرات الاستخدام المسموحة ⚠️'; _isLoading = false; });
        return;
      }

      final courseId = invite['course_id'];
      
      // 2. Get student profile
      final profile = await supabase
          .from('profiles')
          .select('enrolled_courses')
          .eq('id', user.id)
          .single();
      
      List<String> enrolled = List<String>.from(profile['enrolled_courses'] ?? []);
      
      if (enrolled.contains(courseId)) {
        setState(() { _error = 'أنت مشترك بالفعل في هذا الكورس! ✅'; _isLoading = false; });
        return;
      }

      // 3. Enroll student and increment use count
      enrolled.add(courseId);
      
      // We do this in a "transactional" way (sequential updates)
      await supabase.from('profiles').update({'enrolled_courses': enrolled}).eq('id', user.id);
      await supabase.from('course_invites').update({'current_uses': invite['current_uses'] + 1}).eq('id', invite['id']);

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم الاشتراك بنجاح في: ${invite['courses']['title']} 🎉'),
            backgroundColor: AppColors.success,
          ),
        );
      }

    } catch (e) {
      setState(() { _error = 'حدث خطأ أثناء تفعيل الكود: $e'; _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(10)))),
            const SizedBox(height: AppSpacing.lg),
            Text('تفعيل كود الوصول الخاص 🔑', style: context.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.md),
            Text('أدخل الكود المكون من 8 أرقام وحروف للوصول إلى الكورسات الخاصة.', 
              style: context.caption, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xl),
            
            AppSurfaceCard(
              child: TextField(
                controller: _codeController,
                textAlign: TextAlign.center,
                style: context.titleLarge.copyWith(letterSpacing: 4, color: AppColors.primary),
                decoration: const InputDecoration(
                  hintText: 'XXXX-XXXX',
                  border: InputBorder.none,
                ),
                textCapitalization: TextCapitalization.characters,
              ),
            ),
            
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(_error!, style: context.caption.copyWith(color: AppColors.error), textAlign: TextAlign.center),
            ],
            
            const SizedBox(height: AppSpacing.xl),
            
            AppButton(
              label: 'تفعيل الكود الآن 🚀',
              onTap: _redeemCode,
              isLoading: _isLoading,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}
