import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/core/utils/profanity_utils.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/features/courses/models/targeting_node_model.dart';
import 'package:one_pixel/features/courses/services/targeting_service.dart';
import 'package:intl/intl.dart' hide TextDirection;

class StudentEditProfileScreen extends ConsumerStatefulWidget {
  final UserModel user;
  const StudentEditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<StudentEditProfileScreen> createState() => _StudentEditProfileScreenState();
}

class _StudentEditProfileScreenState extends ConsumerState<StudentEditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _phoneController;
  bool _isLoading = false;
  bool _isPickerActive = false;
  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();
  String? _currentAvatarUrl;
  final StorageService _storageService = StorageService();

  // ✅ حقول المسار الأكاديمي وتاريخ الميلاد
  List<TargetingNode> _allTargetNodes = [];
  List<String> _selectedAcademicNodeIds = [];
  DateTime? _selectedBirthDate;

  Future<void> _loadTargetNodes() async {
    try {
      final nodes = await TargetingService().getFullTree();
      if (mounted) setState(() => _allTargetNodes = nodes);
    } catch (e) {
      debugPrint('Failed to load targeting nodes: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _bioController = TextEditingController(text: widget.user.bio);
    _phoneController = TextEditingController(text: widget.user.phone);
    _currentAvatarUrl = widget.user.photoUrl;
    _selectedAcademicNodeIds = List.from(widget.user.academicNodeIds);
    _selectedBirthDate = widget.user.birthDate;
    _loadTargetNodes();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_isPickerActive) return;
    try {
      setState(() => _isPickerActive = true);
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80, // ✅ تحسين الجودة قليلاً بناءً على شكوى البكسلة
        maxWidth: 1024,   // ✅ زيادة الحجم للسماح بقص أفضل
        maxHeight: 1024,
      );
      
      if (image != null) {
        try {
          final croppedFile = await _cropImage(image.path);
          if (croppedFile != null) {
            setState(() => _imageFile = croppedFile);
          }
        } catch (cropError) {
          debugPrint('❌ خطأ في قص الصورة: $cropError');
          // إذا فشل القص لسبب تقني، نستخدم الصورة الأصلية كاحتياطي
          setState(() => _imageFile = image);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تعذر فتح محرر الصور، تم استخدام الصورة الأصلية')),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('❌ خطأ في اختيار الصورة: $e');
      if (mounted) {
        showErrorSnackBar(context, 'فشل اختيار الصورة: $e');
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
    
    // التحقق من الألفاظ غير اللائقة
    if (ProfanityUtils.hasProfanity(name)) {
      showErrorSnackBar(context, ProfanityUtils.warningMessage);
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? avatarUrl = _currentAvatarUrl;

      if (_imageFile != null) {
        final bytes = await _imageFile!.readAsBytes();
        final extension = _imageFile!.path.split('.').last;
        final fileName = 'avatar_${widget.user.uid}_${DateTime.now().millisecondsSinceEpoch}.$extension';
        
        final uploadedUrl = await _storageService.uploadData(
          bytes,
          'avatars/students/$fileName',
        );
        
        if (uploadedUrl != null) {
          if (_currentAvatarUrl != null) {
            await _storageService.deleteFile(_currentAvatarUrl);
          }
          avatarUrl = uploadedUrl;
        }
      }

      // 1. تحديث قاعدة البيانات
      await Supabase.instance.client.from('profiles').update({
        'name': _nameController.text.trim(),
        'bio': _bioController.text.trim(),
        'phone': _phoneController.text.trim(),
        'photo_url': avatarUrl,
        'academic_node_ids': _selectedAcademicNodeIds,
        'birth_date': _selectedBirthDate?.toIso8601String(),
      }).eq('id', widget.user.uid);

      // 2. تحديث بيانات الحساب (Auth Metadata) لضمان عدم رجوع الاسم القديم بعد ساعة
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
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('تعديل الحساب ✏️'),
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
                controller: _phoneController,
                label: 'رقم الهاتف',
                icon: Icons.phone_iphone_rounded,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 32),
              _buildSectionTitle('نبذة عنك (Bio)'),
              const SizedBox(height: 12),
              _buildTextField(
                controller: _bioController,
                label: 'اكتب شيئاً عن نفسك...',
                icon: Icons.description_outlined,
                maxLines: 4,
              ),
              const SizedBox(height: 32),
              _buildSectionTitle('المسار الأكاديمي 🎓'),
              const SizedBox(height: 8),
              Text('حدد مسارك الدراسي ليظهر لك المحتوى المناسب تلقائياً', style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.grey)),
              const SizedBox(height: 12),
              _buildAcademicNodesPicker(isDark),
              const SizedBox(height: 32),
              _buildSectionTitle('تاريخ الميلاد 🎂'),
              const SizedBox(height: 12),
              _buildBirthDatePicker(isDark),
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

  // ──────────────────── المسار الأكاديمي ────────────────────
  Widget _buildAcademicNodesPicker(bool isDark) {
    final selectedNodes = _allTargetNodes.where((n) => _selectedAcademicNodeIds.contains(n.id)).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (selectedNodes.isEmpty)
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange.shade300, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'لم تحدد مسارك بعد. اضغط لإضافة مسارك الأكاديمي.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: selectedNodes.map((node) {
                String label = node.name;
                if (node.parentId != null) {
                  final parent = _allTargetNodes.firstWhere((n) => n.id == node.parentId, orElse: () => node);
                  if (parent != node) label = '${parent.name} ➔ ${node.name}';
                }
                return Chip(
                  label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  side: const BorderSide(color: AppTheme.primaryColor),
                  deleteIcon: const Icon(Icons.close, size: 16, color: Colors.red),
                  onDeleted: () => setState(() => _selectedAcademicNodeIds.remove(node.id)),
                );
              }).toList(),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showAcademicPathDialog(isDark),
              icon: const Icon(Icons.account_tree_rounded, size: 18),
              label: Text(selectedNodes.isEmpty ? 'تحديد المسار الأكاديمي' : 'تعديل المسار'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                side: const BorderSide(color: AppTheme.primaryColor),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAcademicPathDialog(bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            List<Widget> buildTree(String? parentId, int depth) {
              final children = _allTargetNodes.where((n) => n.parentId == parentId).toList();
              children.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

              return children.map((node) {
                final hasKids = _allTargetNodes.any((n) => n.parentId == node.id);
                final isChecked = _selectedAcademicNodeIds.contains(node.id);

                return Padding(
                  padding: EdgeInsets.only(right: depth * 16.0),
                  child: Column(
                    children: [
                      CheckboxListTile(
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          node.name,
                          style: TextStyle(
                            fontWeight: depth == 0 ? FontWeight.bold : FontWeight.normal,
                            fontSize: depth == 0 ? 15 : 14,
                          ),
                        ),
                        subtitle: (node.nameEn != null && node.nameEn!.isNotEmpty)
                            ? Text(node.nameEn!, style: const TextStyle(fontSize: 11, color: Colors.grey))
                            : null,
                        value: isChecked,
                        activeColor: AppTheme.primaryColor,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              _selectedAcademicNodeIds.add(node.id);
                            } else {
                              _selectedAcademicNodeIds.remove(node.id);
                            }
                          });
                          setState(() {});
                        },
                      ),
                      if (hasKids) ...buildTree(node.id, depth + 1),
                    ],
                  ),
                );
              }).toList();
            }

            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: const Text('حدد مسارك الأكاديمي 🎯', style: TextStyle(fontWeight: FontWeight.bold)),
                content: SizedBox(
                  width: double.maxFinite,
                  height: MediaQuery.of(ctx).size.height * 0.55,
                  child: _allTargetNodes.isEmpty
                      ? const Center(child: Text('لا توجد تصنيفات متاحة بعد.', style: TextStyle(color: Colors.grey)))
                      : ListView(children: buildTree(null, 0)),
                ),
                actions: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('تم', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ──────────────────── تاريخ الميلاد ────────────────────
  Widget _buildBirthDatePicker(bool isDark) {
    final hasDate = _selectedBirthDate != null;
    final displayDate = hasDate ? DateFormat('yyyy/MM/dd').format(_selectedBirthDate!) : 'لم يتم التحديد';
    final calculatedAge = hasDate
        ? DateTime.now().difference(_selectedBirthDate!).inDays ~/ 365
        : null;

    return GestureDetector(
      onTap: _pickBirthDate,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.cake_rounded, color: AppTheme.primaryColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayDate,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: hasDate ? (isDark ? Colors.white : Colors.black87) : Colors.grey,
                    ),
                  ),
                  if (calculatedAge != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'العمر: $calculatedAge سنة',
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : Colors.grey),
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.edit_calendar_rounded, color: AppTheme.primaryColor.withValues(alpha: 0.6), size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedBirthDate ?? DateTime(2005, 1, 1),
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primaryColor),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedBirthDate = picked);
    }
  }
}
