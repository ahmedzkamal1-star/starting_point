import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
 
/// شاشة إضافة عضو جديد - تصميم عصري محسّن
class AdminAddStudentScreen extends StatefulWidget {
  const AdminAddStudentScreen({super.key});
 
  @override
  State<AdminAddStudentScreen> createState() => _AdminAddStudentScreenState();
}
 
class _AdminAddStudentScreenState extends State<AdminAddStudentScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController(); 
 
  String _selectedRole = 'student';
  bool _isLoading = false;
  bool _isPremium = false;
  bool _obscurePassword = true;
 
  late AnimationController _animController;
 
  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _animController.forward();
    _generateRandomPassword();
  }

  void _generateRandomPassword() {
    const upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const lower = 'abcdefghijklmnopqrstuvwxyz';
    const numbers = '0123456789';
    const symbols = r'!@#$&*';
    const all = '$upper$lower$numbers$symbols';
    
    final rnd = math.Random.secure();
    // توليد كلمة مرور قوية (حرف كبير، صغير، رقم، رمز + 6 حروف عشوائية)
    String pass = upper[rnd.nextInt(upper.length)] + 
                 lower[rnd.nextInt(lower.length)] + 
                 numbers[rnd.nextInt(numbers.length)] + 
                 symbols[rnd.nextInt(symbols.length)];
    
    pass += String.fromCharCodes(Iterable.generate(6, (_) => all.codeUnitAt(rnd.nextInt(all.length))));
    
    // خلط الحروف
    final list = pass.split('')..shuffle(rnd);
    _passwordController.text = list.join();
  }
 
  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
 
  bool get _isFormValid =>
      _nameController.text.trim().isNotEmpty &&
      _emailController.text.trim().isNotEmpty &&
      _isValidEmail(_emailController.text.trim());
 
  bool _isValidEmail(String email) =>
      RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$').hasMatch(email);
 
  Future<void> _addMember() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final phone = _phoneController.text.trim();

    setState(() => _isLoading = true);

    try {
      // ⚠️ تحذير: استخدام admin API مباشرة من التطبيق يتطلب مفتاح service_role
      // يفضل نقل هذه العملية لـ Supabase Edge Function للأمان
      final response = await Supabase.instance.client.auth.admin.createUser(
        AdminUserAttributes(
          email: email,
          password: _passwordController.text.trim(),
          emailConfirm: true,
          userMetadata: {
            'name': name,
            'role': _selectedRole,
            'is_premium': _isPremium,
            'phone': phone,
            'is_approved': true,
          },
        ),
      );

      final userId = response.user?.id ?? 'غير محدد';

      if (mounted) {
        await _showSuccessSheet(name, email, userId);
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'حدث خطأ أثناء إنشاء الحساب: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showSuccessSheet(String name, String email, String uid) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.surfaceDark
                : Colors.white,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: Colors.green, size: 40),
              ),
              const SizedBox(height: 16),
              Text('تم إنشاء الحساب بنجاح! 🎉',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black87)),
              const SizedBox(height: 24),
              _successInfoRow('الاسم', name, Icons.person_rounded),
              const SizedBox(height: 12),
              _successInfoRow('البريد', email, Icons.email_rounded),
              const SizedBox(height: 12),
              _successInfoRow('معرف الحساب', uid, Icons.fingerprint_rounded, isUid: true),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (Navigator.canPop(ctx)) Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('رائع، تم! ✅',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
 
  Widget _successInfoRow(String label, String value, IconData icon, {bool isUid = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayValue = isUid && value.length > 8 ? value.substring(0, 8) + '...' : value;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryColor),
          const SizedBox(width: 12),
          Text(label,
              style: const TextStyle(fontSize: 13, color: Colors.grey)),
          const Spacer(),
          Flexible(
            child: Text(displayValue,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87),
                overflow: TextOverflow.ellipsis),
          ),
          if (isUid) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                showSuccessSnackBar(context, 'تم نسخ المعرف بنجاح! 📋');
              },
              child: Icon(Icons.copy_rounded, size: 16, color: AppTheme.primaryColor.withValues(alpha: 0.6)),
            ),
          ],
        ],
      ),
    );
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildSliverAppBar(isDark),
            SliverToBoxAdapter(
              child: Form(
                key: _formKey,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      _buildRoleCard(isDark),
                      const SizedBox(height: 20),
                      _buildInfoCard(isDark),
                      const SizedBox(height: 20),
                      if (_selectedRole == 'student')
                        _buildPrivilegesCard(isDark),
                      const SizedBox(height: 32),
                      _buildSubmitButton(isDark),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
 
  SliverAppBar _buildSliverAppBar(bool isDark) {
    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      stretch: true,
      backgroundColor:
          isDark ? AppTheme.backgroundDark : AppTheme.primaryColor,
      elevation: 0,
      leading: SafeArea(
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? Colors.white10 : Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2))
              ],
            ),
            child: Icon(Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [AppTheme.backgroundDark, AppTheme.backgroundDark]
                  : [const Color(0xFFE8EEFF), const Color(0xFFF0F4FF)],
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primaryColor,
                        AppTheme.primaryColor.withBlue(255)
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: AppTheme.primaryColor.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8))
                    ],
                  ),
                  child: const Icon(Icons.person_add_rounded,
                      color: Colors.white, size: 30),
                ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
                const SizedBox(height: 12),
                Text(
                  'إضافة عضو جديد',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.3),
                Text(
                  'توسيع قاعدة بيانات المنصة',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white38 : Colors.black38,
                  ),
                ).animate().fadeIn(delay: 300.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
 
  Widget _buildRoleCard(bool isDark) {
    return _ModernCard(
      isDark: isDark,
      icon: Icons.badge_rounded,
      title: 'نوع الحساب',
      child: Container(
        height: 56,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark ? Colors.black26 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            _roleOption('student', 'طالب', Icons.school_rounded, isDark),
            _roleOption('teacher', 'معلم', Icons.history_edu_rounded, isDark),
            _roleOption('admin', 'مدير', Icons.admin_panel_settings_rounded, isDark),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.2);
  }
 
  Widget _roleOption(String role, String label, IconData icon, bool isDark) {
    final isSelected = _selectedRole == role;
    final colors = {
      'student': Colors.blue,
      'teacher': Colors.orange,
      'admin': Colors.red,
    };
    final color = colors[role]!;
  
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: isSelected
                ? Border.all(color: color.withValues(alpha: 0.4), width: 1.5)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 16,
                  color: isSelected
                      ? color
                      : (isDark ? Colors.white38 : Colors.black38)),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w500,
                    color: isSelected
                        ? color
                        : (isDark ? Colors.white54 : Colors.black54),
                  )),
            ],
          ),
        ),
      ),
    );
  }
 
  Widget _buildInfoCard(bool isDark) {
    return _ModernCard(
      isDark: isDark,
      icon: Icons.contact_page_rounded,
      title: 'بيانات الهوية',
      child: Column(
        children: [
          _buildModernField(
            controller: _nameController,
            label: 'الاسم الكامل',
            icon: Icons.person_rounded,
            isDark: isDark,
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'الاسم مطلوب' : null,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
          ),
          const SizedBox(height: 16),
          _buildModernField(
            controller: _emailController,
            label: 'البريد الإلكتروني',
            icon: Icons.alternate_email_rounded,
            isDark: isDark,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              if (v?.trim().isEmpty ?? true) return 'البريد مطلوب';
              if (!_isValidEmail(v!.trim())) return 'بريد إلكتروني غير صالح';
              return null;
            },
          ),
          const SizedBox(height: 16),
          _buildModernField(
            controller: _phoneController,
            label: 'رقم الهاتف / واتساب (اختياري)',
            icon: Icons.phone_android_rounded,
            isDark: isDark,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ],
          ),
          const SizedBox(height: 16),
          _buildModernField(
            controller: _passwordController,
            label: 'كلمة المرور الافتراضية',
            icon: Icons.lock_rounded,
            isDark: isDark,
            obscureText: _obscurePassword,
            suffixIcon: IconButton(
              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2);
  }
 
  Widget _buildPrivilegesCard(bool isDark) {
    return _ModernCard(
      isDark: isDark,
      icon: Icons.star_rounded,
      title: 'الامتيازات',
      child: Column(
        children: [
          _buildToggleRow(
            isDark: isDark,
            icon: Icons.workspace_premium_rounded,
            iconColor: Colors.amber,
            title: 'عضوية بريميوم ⭐',
            subtitle: 'وصول كامل لجميع الكورسات',
            value: _isPremium,
            onChanged: (v) => setState(() => _isPremium = v),
            activeColor: Colors.amber,
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.2);
  }
 
  Widget _buildToggleRow({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color activeColor,
  }) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: isDark ? Colors.white : Colors.black87)),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white38 : Colors.black38)),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeColor: activeColor,
        ),
      ],
    );
  }
 
  Widget _buildModernField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      inputFormatters: inputFormatters,
      onChanged: (_) => setState(() {}),
      style: TextStyle(
        color: isDark ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: suffixIcon,
        labelStyle: TextStyle(
          color: isDark ? Colors.white38 : Colors.black38,
          fontSize: 13,
        ),
        prefixIcon: Icon(icon,
            color: AppTheme.primaryColor.withValues(alpha: 0.7), size: 20),
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide:
              const BorderSide(color: AppTheme.primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
 
  Widget _buildSubmitButton(bool isDark) {
    final canSubmit = _isFormValid && !_isLoading;
 
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      height: 62,
      decoration: BoxDecoration(
        gradient: canSubmit
            ? LinearGradient(colors: [
                AppTheme.primaryColor,
                AppTheme.primaryColor.withBlue(255).withRed(60),
              ])
            : null,
        color: canSubmit ? null : (isDark ? Colors.white12 : Colors.black12),
        borderRadius: BorderRadius.circular(22),
        boxShadow: canSubmit
            ? [
                BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 10))
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: canSubmit ? _addMember : null,
          borderRadius: BorderRadius.circular(22),
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_add_alt_1_rounded,
                          color:
                              canSubmit ? Colors.white : Colors.grey, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'تأكيد وإنشاء الحساب',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: canSubmit ? Colors.white : Colors.grey,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
 
class _ModernCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final bool isDark;
 
  const _ModernCard({
    required this.title,
    required this.icon,
    required this.child,
    required this.isDark,
  });
 
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: isDark ? Colors.white : Colors.black87)),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
