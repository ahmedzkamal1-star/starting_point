import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:supabase_flutter/supabase_flutter.dart'; 
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/models/user_model.dart';
import 'package:one_pixel/core/services/community_service.dart';
import 'package:one_pixel/core/services/cloudinary_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

// ═══════════════════════════════════════════════════════════════
//  CommunityRules - مصدر الحقيقة الوحيد للقواعد البرمجية
// ═══════════════════════════════════════════════════════════════
class CommunityRules {
  static const int createCost = 500;
  static const int minNameLength = 3;
  static const int maxNameLength = 50;
}

enum CreateState { idle, uploading, creating }

// ═══════════════════════════════════════════════════════════════
//  CreateCommunityScreen
// ═══════════════════════════════════════════════════════════════
class CreateCommunityScreen extends ConsumerStatefulWidget {
  const CreateCommunityScreen({super.key});

  @override
  ConsumerState<CreateCommunityScreen> createState() => _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends ConsumerState<CreateCommunityScreen> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  CreateState _state = CreateState.idle;
  bool _isPrivate = false;
  Uint8List? _imageBytes;
  String? _imageName;

  bool get _isCreating => _state == CreateState.creating;
  bool get _isUploadingImg => _state == CreateState.uploading;
  bool get _isBusy => _state != CreateState.idle;

  final _communityService = CommunityService();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _imageBytes = null; // [PERFORMANCE] تفريغ الذاكرة
    super.dispose();
  }

  // ── pick image ────────────────────────────────────────────────
  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
      if (result == null) return;
      setState(() {
        _imageBytes = result.files.single.bytes;
        _imageName = result.files.single.name;
      });
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في اختيار الصورة: $e');
    }
  }

  // ── create ────────────────────────────────────────────────────
  Future<void> _create() async {
    if (_isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    final isAdmin = user.role == UserRole.admin;

    if (!isAdmin && user.points < CommunityRules.createCost) {
      showErrorSnackBar(context, 'عذراً، تحتاج إلى ${CommunityRules.createCost} نقطة على الأقل لإنشاء مجتمع خاص بك 🏆');
      return;
    }

    setState(() => _state = CreateState.uploading);

    try {
      String? imageUrl;

      if (_imageBytes != null && _imageName != null) {
        // [SAFETY] إضافة timeout وتتبع الحالة بشكل أدق
        imageUrl = await CloudinaryService()
            .uploadFile(_imageBytes!, _imageName!)
            .timeout(const Duration(seconds: 20), onTimeout: () => throw 'فشل رفع الصورة (انتهت المهلة)');
      }

      setState(() => _state = CreateState.creating);

      await _communityService.createCommunity(
        _nameCtrl.text.trim(),
        _descCtrl.text.trim(),
        imageUrl,
        isPrivate: _isPrivate,
        // [SECURITY] الموافقة التلقائية فقط للآدمن، الطلاب يحتاجون مراجعة
        isApproved: isAdmin, 
      );

      if (mounted) {
        showSuccessSnackBar(context, isAdmin ? 'تم إنشاء المجتمع بنجاح 🎉' : 'تم خصم ${CommunityRules.createCost} نقطة وإرسال مجتمعك للمراجعة! 🚀');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _state = CreateState.idle);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.backgroundDark : const Color(0xFFF2F5FF);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: PopScope(
        canPop: !_isBusy, // [UX] منع العودة أثناء عملية الإنشاء
        child: Scaffold(
          backgroundColor: bg,
          appBar: _buildAppBar(isDark),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            physics: const BouncingScrollPhysics(),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar picker
                  _buildAvatarPicker(isDark)
                      .animate()
                      .scale(delay: 100.ms, curve: Curves.easeOutBack),

                  const SizedBox(height: 28),

                  // Name field
                  _buildLabel('اسم المجتمع *', isDark),
                  const SizedBox(height: 8),
                  _buildField(
                    ctrl: _nameCtrl,
                    hint: 'مثال: مجتمع مبرمجي المستقبل',
                    icon: Icons.group_rounded,
                    isDark: isDark,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'مطلوب';
                      if (v.trim().length < CommunityRules.minNameLength) return 'قصير جداً';
                      if (v.trim().length > CommunityRules.maxNameLength) return 'طويل جداً';
                      return null;
                    },
                  ).animate().fadeIn(delay: 150.ms).slideX(begin: 0.05),

                  const SizedBox(height: 18),

                  // Description field
                  _buildLabel('وصف المجتمع', isDark),
                  const SizedBox(height: 8),
                  _buildField(
                    ctrl: _descCtrl,
                    hint: 'صف مجتمعك وما الذي يميزه...',
                    icon: Icons.description_rounded,
                    isDark: isDark,
                    maxLines: 4,
                  ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.05),

                  const SizedBox(height: 22),

                  // Privacy toggle
                  _buildPrivacyCard(isDark)
                      .animate()
                      .fadeIn(delay: 250.ms)
                      .slideY(begin: 0.05),

                  const SizedBox(height: 32),

                  // Cost Badge (for students)
                  _buildCostBadge(isDark),

                  const SizedBox(height: 24),
                  _buildSubmitButton(isDark)
                      .animate()
                      .fadeIn(delay: 300.ms)
                      .slideY(begin: 0.05),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
          margin: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: isDark ? Colors.white70 : Colors.black87),
        ),
      ),
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.7)]),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.group_add_rounded, size: 17, color: Colors.white),
        ),
        const SizedBox(width: 10),
        const Text('إنشاء مجتمع جديد', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
      ]),
      centerTitle: true,
    );
  }

  // ── Avatar picker ─────────────────────────────────────────────
  Widget _buildAvatarPicker(bool isDark) {
    return Center(
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: CircleAvatar(
              radius: 58,
              backgroundColor: isDark ? AppTheme.surfaceDark : Colors.white,
              backgroundImage: _imageBytes != null ? MemoryImage(_imageBytes!) : null,
              child: _imageBytes == null
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.groups_rounded, size: 42, color: isDark ? Colors.white24 : Colors.black12),
                      const SizedBox(height: 4),
                      Text('صورة المجتمع',
                          style: TextStyle(fontSize: 10, color: isDark ? Colors.white24 : Colors.black26)),
                    ])
                  : null,
            ),
          ),

          Positioned(
            bottom: 2,
            right: 2,
            child: GestureDetector(
              onTap: _isUploadingImg ? null : _pickImage,
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)]),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.4), blurRadius: 8)],
                ),
                child: _isUploadingImg
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
              ),
            ),
          ),

          if (_imageBytes != null)
            Positioned(
              top: 2,
              left: 2,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 12),
              ),
            ),
        ],
      ),
    );
  }

  // ── Privacy card ──────────────────────────────────────────────
  Widget _buildPrivacyCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _isPrivate
              ? AppTheme.primaryColor.withValues(alpha: 0.3)
              : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)),
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04), blurRadius: 10)],
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _isPrivate
                    ? Colors.orange.withValues(alpha: 0.12)
                    : Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                _isPrivate ? Icons.lock_rounded : Icons.public_rounded,
                size: 20,
                color: _isPrivate ? Colors.orange : Colors.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _isPrivate ? 'مجتمع خاص 🔒' : 'مجتمع عام 🌍',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isPrivate ? 'الانضمام بدعوة فقط' : 'يمكن للجميع الانضمام بالكود',
                  style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.black38),
                ),
              ]),
            ),
            Switch.adaptive(
              value: _isPrivate,
              activeColor: Colors.orange,
              inactiveTrackColor: Colors.green.withValues(alpha: 0.3),
              onChanged: (v) => setState(() => _isPrivate = v),
            ),
          ]),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: (_isPrivate ? Colors.orange : Colors.green).withValues(alpha: 0.05),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
          ),
          child: Row(children: [
            Icon(Icons.info_outline_rounded, size: 13, color: isDark ? Colors.white30 : Colors.black54),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _isPrivate
                    ? 'سيتم إنشاء كود دعوة خاص بمجتمعك تلقائياً'
                    : 'سيظهر مجتمعك في نتائج البحث ويمكن الانضمام بالكود',
                style: TextStyle(fontSize: 11, color: isDark ? Colors.white30 : Colors.black38),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  // ── Submit ────────────────────────────────────────────────────
  Widget _buildSubmitButton(bool isDark) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton(
        onPressed: _isCreating ? null : _create,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          disabledBackgroundColor: AppTheme.primaryColor.withValues(alpha: 0.5),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 0,
        ),
        child: _isCreating
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                const SizedBox(width: 12),
                Text(
                  _isUploadingImg ? 'جارٍ رفع الصورة...' : 'جارٍ الإنشاء...',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ])
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                Icon(Icons.rocket_launch_rounded, size: 20),
                SizedBox(width: 10),
                Text('إنشاء المجتمع', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ]),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────
  Widget _buildLabel(String text, bool isDark) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white38 : Colors.black38,
        letterSpacing: 0.4,
      ),
    );
  }

  Widget _buildField({
    required TextEditingController ctrl,
    required String hint,
    required IconData icon,
    required bool isDark,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      validator: validator,
      style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.black54, fontSize: 13, fontWeight: FontWeight.normal),
        prefixIcon: Icon(icon, size: 18, color: AppTheme.primaryColor.withValues(alpha: 0.6)),
        alignLabelWithHint: maxLines > 1,
        filled: true,
        fillColor: isDark ? AppTheme.surfaceDark : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.redAccent, width: 1)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        errorStyle: const TextStyle(fontSize: 11),
      ),
    );
  }
  Widget _buildCostBadge(bool isDark) {
    final user = ref.watch(userModelProvider).valueOrNull;
    if (user == null || user.role == UserRole.admin) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.stars_rounded, color: Colors.amber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('تكلفة الإنشاء', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Text(
                  '${CommunityRules.createCost} نقطة أكاديمية',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: user.points >= CommunityRules.createCost ? AppTheme.primaryColor : Colors.red,
                  ),
                ),
              ],
            ),
          ),
          if (user.points < CommunityRules.createCost)
            const Text('نقاطك غير كافية', style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
