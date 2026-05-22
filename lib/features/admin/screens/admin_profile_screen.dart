import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:one_pixel/core/utils/profanity_utils.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

class AdminProfileScreen extends ConsumerStatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  ConsumerState<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends ConsumerState<AdminProfileScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _loadUserData() {
    final user = ref.read(userModelProvider).value;
    if (user != null) {
      _nameController.text = user.name ?? '';
      _phoneController.text = user.phone ?? '';
      _photoUrl = user.photoUrl;
    }
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    
    if (image != null) {
      setState(() => _isLoading = true);
      try {
        final extension = p.extension(image.path).toLowerCase();
        final fileName = 'admin_${const Uuid().v4()}$extension';
        
        final storage = StorageService();
        // ✅ تحسين: الرفع من الملف مباشرة لتوفير الذاكرة
        final url = await storage.uploadFile(File(image.path), 'profiles/$fileName');
        
        if (url != null) {
          setState(() => _photoUrl = url);
          if (mounted) showSuccessSnackBar(context, 'تم رفع الصورة بنجاح! 📸');
        }
      } catch (e) {
        if (mounted) showErrorSnackBar(context, 'فشل رفع الصورة: $e');
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    
    if (name.isEmpty) {
      showErrorSnackBar(context, 'الاسم لا يمكن أن يكون فارغاً');
      return;
    }

    if (ProfanityUtils.hasProfanity(name)) {
      showErrorSnackBar(context, ProfanityUtils.hasProfanity(name) ? ProfanityUtils.warningMessage : '');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;

      // 1. تحديث قاعدة البيانات
      await Supabase.instance.client.from('profiles').update({
        'name': name,
        'phone': phone,
        'photo_url': _photoUrl,
      }).eq('id', userId);

      // 2. تحديث بيانات الحساب (Auth Metadata) لضمان عدم رجوع الاسم القديم بعد ساعة
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          data: {
            'name': name,
            'photo_url': _photoUrl,
          },
        ),
      );

      // Refresh user provider
      ref.invalidate(userModelProvider);
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم تحديث البيانات بنجاح ✅');
        Navigator.pop(context);
      }
    } catch (e) {
      showErrorSnackBar(context, 'فشل الحفظ: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('ملفي الشخصي 🛡️', style: TextStyle(fontWeight: FontWeight.w900)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _isLoading,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                _buildPhotoSection(isDark),
                const SizedBox(height: 40),
                _buildEditForm(isDark),
                const SizedBox(height: 40),
                _buildSaveButton(isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(bool isDark) {
    return Center(
      child: Stack(
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.5), width: 3),
              boxShadow: [
                BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.2), blurRadius: 20, spreadRadius: 5)
              ],
            ),
            child: CircleAvatar(
              radius: 60,
              backgroundColor: isDark ? AppTheme.surfaceDark : Colors.grey.shade100,
              backgroundImage: _photoUrl != null ? NetworkImage(_photoUrl!) : null,
              child: _photoUrl == null
                  ? Icon(Icons.person_rounded, size: 60, color: AppTheme.primaryColor.withValues(alpha: 0.5))
                  : null,
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: GestureDetector(
              onTap: _pickAndUploadImage,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: AppTheme.primaryColor,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
              ),
            ),
          ),
          if (_isLoading)
            const Positioned.fill(
              child: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
            ),
        ],
      ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
    );
  }

  Widget _buildEditForm(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('الاسم الكامل'),
        _buildTextField(
          controller: _nameController,
          hint: 'أدخل اسمك الكامل هنا...',
          icon: Icons.person_outline_rounded,
          isDark: isDark,
        ),
        const SizedBox(height: 24),
        _buildFieldLabel('رقم الهاتف للتواصل / الدعم'),
        _buildTextField(
          controller: _phoneController,
          hint: 'مثال: 01012345678',
          icon: Icons.phone_android_rounded,
          isDark: isDark,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 8),
        Text(
          'سيتم استخدام هذا الرقم في صفحات الدعم والتواصل مع الطلاب.',
          style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.black38),
        ),
      ],
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 12, bottom: 8),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool isDark,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey.shade200),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _buildSaveButton(bool isDark) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _saveProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 10,
          shadowColor: AppTheme.primaryColor.withValues(alpha: 0.3),
        ),
        child: _isLoading
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Text('حفظ التعديلات ✨', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
      ),
    ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.2);
  }
}
