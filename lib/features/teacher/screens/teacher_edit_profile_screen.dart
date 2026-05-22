import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/utils/profanity_utils.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/models/user_model.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:cached_network_image/cached_network_image.dart';

class TeacherEditProfileScreen extends ConsumerStatefulWidget {
  final UserModel user;
  const TeacherEditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<TeacherEditProfileScreen> createState() => _TeacherEditProfileScreenState();
}

class _TeacherEditProfileScreenState extends ConsumerState<TeacherEditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _specController;
  late TextEditingController _phoneController;
  late TextEditingController _paymentController;
  bool _isHidden = false;
  bool _isLoading = false;
  bool _isPickerActive = false; // ✅ منع تكرار فتح مدير الملفات
  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();
  String? _currentAvatarUrl;
  final StorageService _storageService = StorageService();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _bioController = TextEditingController(text: widget.user.bio);
    _specController = TextEditingController(text: widget.user.specialization);
    _phoneController = TextEditingController(text: widget.user.phone);
    _paymentController = TextEditingController(text: (widget.user as dynamic).paymentDetails ?? '');
    _isHidden = widget.user.isProfileHidden;
    _currentAvatarUrl = widget.user.photoUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _specController.dispose();
    _phoneController.dispose();
    _paymentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_isPickerActive) return;
    try {
      setState(() => _isPickerActive = true);
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (image != null) {
        final croppedFile = await _cropImage(image.path);
        if (croppedFile != null) {
          setState(() => _imageFile = croppedFile);
        }
      }
    } finally {
      if (mounted) setState(() => _isPickerActive = false);
    }
  }

  Future<XFile?> _cropImage(String path) async {
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: path,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'تعديل الصورة',
          toolbarColor: AppTheme.primaryColor,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
        ),
        IOSUiSettings(title: 'تعديل الصورة'),
      ],
    );
    return croppedFile != null ? XFile(croppedFile.path) : null;
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    if (ProfanityUtils.hasProfanity(name)) {
      showErrorSnackBar(context, ProfanityUtils.warningMessage);
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? avatarUrl = _currentAvatarUrl;

      // 1. رفع الصورة إذا تم اختيار صورة جديدة
      if (_imageFile != null) {
        final bytes = await _imageFile!.readAsBytes();
        final extension = _imageFile!.path.split('.').last;
        final fileName = 'avatar_${widget.user.uid}_${DateTime.now().millisecondsSinceEpoch}.$extension';
        
        final uploadedUrl = await _storageService.uploadData(
          bytes,
          'avatars/teachers/$fileName',
        );
        
        if (uploadedUrl != null) {
          // مسح الصورة القديمة من خدمة التخزين لضمان عدم تراكم الملفات
          if (_currentAvatarUrl != null) {
            await _storageService.deleteFile(_currentAvatarUrl);
          }
          avatarUrl = uploadedUrl;
        }
      }

      // 2. تحديث البيانات في Supabase
      await Supabase.instance.client.from('profiles').update({
        'name': _nameController.text.trim(),
        'bio': _bioController.text.trim(),
        'specialization': _specController.text.trim(),
        'phone': _phoneController.text.trim(),
        'payment_details': _paymentController.text.trim(),
        'is_profile_hidden': _isHidden,
        'photo_url': avatarUrl,
      }).eq('id', widget.user.uid);

      // 3. تحديث بيانات الحساب (Auth Metadata) لضمان عدم رجوع الاسم القديم بعد ساعة
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          data: {
            'name': _nameController.text.trim(),
            'photo_url': avatarUrl,
          },
        ),
      );

      ref.invalidate(userModelProvider);
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم تحديث بياناتك بنجاح! ✨');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'حدث خطأ أثناء الحفظ: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('تعديل الملف الشخصي ✏️'),
          elevation: 0,
          actions: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              TextButton(
                onPressed: _saveProfile,
                child: const Text('حفظ', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.primaryColor, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryColor.withValues(alpha: 0.2),
                                blurRadius: 20,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: _imageFile != null
                                ? Image.file(File(_imageFile!.path), fit: BoxFit.cover)
                                : (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty)
                                    ? CachedNetworkImage(
                                        imageUrl: _currentAvatarUrl!,
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                                        errorWidget: (context, url, error) => _buildDefaultAvatar(),
                                      )
                                    : _buildDefaultAvatar(),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: AppTheme.primaryColor,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildSectionTitle('البيانات الأساسية'),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: _nameController,
                    label: 'الاسم الكامل',
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 20),
                  _buildTextField(
                    controller: _specController,
                    label: 'التخصص (مثلاً: مدرس لغة عربية)',
                    icon: Icons.work_outline,
                  ),
                  const SizedBox(height: 20),
                  _buildTextField(
                    controller: _phoneController,
                    label: 'رقم الهاتف (للتواصل مع الطلاب)',
                    icon: Icons.phone_iphone_rounded,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 32),
              _buildSectionTitle('نبذة عنك'),
              const SizedBox(height: 12),
              _buildTextField(
                controller: _bioController,
                label: 'اكتب لمحة عن خبراتك ومسيرتك التعليمية...',
                icon: Icons.description_outlined,
                maxLines: 5,
              ),
              const SizedBox(height: 32),
              _buildSectionTitle('بيانات تحويل الأرباح 💸'),
              const SizedBox(height: 12),
              _buildTextField(
                controller: _paymentController,
                label: 'مثال: رقم فودافون كاش أو حساب إنستا باي...',
                icon: Icons.account_balance_wallet_outlined,
              ),
              const SizedBox(height: 32),
              _buildSectionTitle('الخصوصية 🛡️'),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                ),
                child: SwitchListTile(
                  value: _isHidden,
                  onChanged: (val) => setState(() => _isHidden = val),
                  title: const Text('إخفاء ملفي الشخصي', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('عند التفعيل، سيظهر للطلاب اسمك وكورساتك فقط دون البيانات الشخصية.', style: TextStyle(fontSize: 11)),
                  activeColor: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppTheme.primaryColor),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black12),
        ),
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Container(
      color: AppTheme.primaryColor.withValues(alpha: 0.1),
      child: Center(
        child: Text(
          widget.user.name.isNotEmpty ? widget.user.name[0].toUpperCase() : '?',
          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
        ),
      ),
    );
  }
}
