import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import '../../core/utils/route_transitions.dart';
import '../../core/utils/validators.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/utils/profanity_utils.dart';
import '../common/loading_overlay.dart';
import 'login_screen.dart';
import '../../core/widgets/three_d_arrow_logo.dart';
import 'splash_screen.dart';

// ═══════════════════════════════════════════════════════════════
//  SignupScreen - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  // ✅ متغيرات المرحلة والسنة
  String _selectedStage = '';
  String _selectedYear = '';
  List<String> _availableYears = [];

  // ✅ قوائم السنوات حسب المرحلة
  final Map<String, List<String>> _yearsByStage = {
    'ابتدائي': ['الصف الأول', 'الصف الثاني', 'الصف الثالث', 'الصف الرابع', 'الصف الخامس', 'الصف السادس'],
    'إعدادي': ['الصف الأول الإعدادي', 'الصف الثاني الإعدادي', 'الصف الثالث الإعدادي'],
    'ثانوي': ['الصف الأول الثانوي', 'الصف الثاني الثانوي', 'الصف الثالث الثانوي'],
    'جامعة': ['الفرقة الأولى', 'الفرقة الثانية', 'الفرقة الثالثة', 'الفرقة الرابعة', 'دراسات عليا'],
  };

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedStage.isEmpty) {
      showErrorSnackBar(context, 'يرجى اختيار المرحلة الدراسية');
      return;
    }
    if (_selectedYear.isEmpty) {
      showErrorSnackBar(context, 'يرجى اختيار السنة الدراسية');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim().toLowerCase(),
        password: _passwordController.text.trim(),
        data: {
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'role': 'student',
          'stage': _selectedStage,
          'year': _selectedYear,
          'points': 0,
          'balance': 0.0,
          'is_approved': false,
          'is_frozen': false,
          'is_premium': false,
          'wishlist': [],
          'enrolled_courses': [],
          'completed_items': [],
          'unlocked_frames': [],
          'unlocked_badges': [],
        },
      );
      
      if (response.user == null) {
        throw 'حدث خطأ في إنشاء الحساب، يرجى المحاولة لاحقاً';
      }

      if (mounted) {
        Navigator.pop(context);
        showSuccessSnackBar(context, 'تم إنشاء حسابك بنجاح! يرجى التحقق من بريدك الإلكتروني.');
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, '❌ فشل إنشاء الحساب: ${e.toString()}');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithGoogle();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          AppTransitions.fadeScaleRoute(SplashScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في جوجل: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleFacebookSignIn() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithFacebook();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          AppTransitions.fadeScaleRoute(SplashScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في فيسبوك: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: LoadingOverlay(
        isLoading: _isLoading,
        status: 'جاري تهيئة حسابك الجديد... ✨',
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 1000;
            
            return Stack(
              children: [
                _buildBlob(top: -100, left: -150, size: 500, color: AppTheme.primaryColor.withValues(alpha: 0.12), duration: 12.seconds),
                _buildBlob(bottom: -150, right: -100, size: 450, color: Colors.blueAccent.withValues(alpha: 0.08), duration: 18.seconds),
                
                Positioned.fill(
                  child: Container(color: const Color(0xFF0F172A).withValues(alpha: 0.85)),
                ),

                if (isWide) _buildDesktopLayout()
                else _buildMobileLayout(),
              ],
            );
          }
        ),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Artistic Branding Side (Left side in RTL)
            Flexible(
              flex: 1,
              child: Container(
                padding: const EdgeInsets.only(left: 48, right: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLogo().animate().fadeIn(duration: 800.ms).slideX(begin: -0.2, end: 0),
                    const SizedBox(height: 40),
                    const Text(
                      'ابدأ رحلة التميز معنا. ✨\nنحن هنا لندعمك في كل خطوة.',
                      style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, height: 1.4),
                    ).animate().fadeIn(delay: 300.ms).slideX(begin: -0.1, end: 0),
                  ],
                ),
              ),
            ),
            
            // Vertical Divider Line
            Container(
              width: 1,
              height: 450,
              margin: const EdgeInsets.symmetric(horizontal: 40),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0),
                    Colors.white.withValues(alpha: 0.15),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),

            // Signup Form Side (Right side in RTL)
            Flexible(
              flex: 1,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(right: 48, left: 24),
                  child: Column(
                    children: [
                      _buildGlassContainer(isWide: true),
                      const SizedBox(height: 32),
                      _buildFooter(),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: 400.ms).moveX(begin: 50, end: 0),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            const SizedBox(height: 40),
            _buildLogo().animate().fadeIn(duration: 800.ms).slideY(begin: -0.1),
            const SizedBox(height: 40),
            _buildGlassContainer(isWide: false).animate().fadeIn(delay: 200.ms),
            const SizedBox(height: 32),
            _buildFooter().animate().fadeIn(delay: 400.ms),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
  Widget _buildLogo() {
    return Image.asset(
      'assets/images/logo.png',
      height: 100,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      isAntiAlias: true,
    );
  }

  Widget _buildGlassContainer({required bool isWide}) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isWide ? 500 : double.infinity),
      child: ClipRRect(
      borderRadius: BorderRadius.circular(35),
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(35),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Form(
            key: _formKey,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.rocket_launch_rounded, color: AppTheme.primaryColor, size: 24),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'انضم الآن إلى عائلة One Pixel وابدأ رحلتك نحو القمة 🚀',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ).animate().shimmer(duration: 2.seconds),
                const SizedBox(height: 32),
                _buildInputField(
                  controller: _nameController, 
                  hint: 'الاسم الكامل', 
                  icon: Icons.person_outline_rounded,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'يرجى إدخال الاسم';
                    if (ProfanityUtils.hasProfanity(v)) return ProfanityUtils.warningMessage;
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                _buildInputField(
                  controller: _emailController, 
                  hint: 'البريد الإلكتروني', 
                  icon: Icons.alternate_email_rounded, 
                  keyboardType: TextInputType.emailAddress,
                  validator: AppValidators.email,
                ),
                const SizedBox(height: 18),
                _buildInputField(
                  controller: _phoneController, 
                  hint: 'رقم الهاتف', 
                  icon: Icons.phone_android_rounded, 
                  keyboardType: TextInputType.phone,
                  validator: AppValidators.phone,
                ),
                const SizedBox(height: 18),
                _buildInputField(
                  controller: _passwordController, 
                  hint: 'كلمة المرور', 
                  icon: Icons.lock_outline_rounded, 
                  isPass: true,
                  obscure: _obscurePass,
                  onToggle: () => setState(() => _obscurePass = !_obscurePass),
                  validator: AppValidators.password,
                ),
                const SizedBox(height: 18),
                _buildInputField(
                  controller: _confirmPasswordController, 
                  hint: 'تأكيد كلمة المرور', 
                  icon: Icons.lock_clock_outlined, 
                  isPass: true,
                  obscure: _obscureConfirm,
                  onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  validator: (v) => AppValidators.confirmPassword(v, _passwordController.text),
                ),
                
                const SizedBox(height: 32),
                _buildSectionTitle('المرحلة الدراسية 📚', Icons.school_rounded),
                const SizedBox(height: 12),
                _buildStageChips(),
                
                if (_selectedStage.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _buildSectionTitle('السنة الدراسية 📅', Icons.calendar_today_rounded),
                  const SizedBox(height: 12),
                  _buildYearDropdown(),
                ],

                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    onPressed: _signUp,
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), elevation: 0),
                    child: const Text('إنشاء الحساب الآن ✨', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 24),
                _buildSocialDivider(),
                const SizedBox(height: 24),
                _buildSocialLogin(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ],
    );
  }

  Widget _buildStageChips() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: _yearsByStage.keys.map((stage) {
        final isSelected = _selectedStage == stage;
        return ChoiceChip(
          label: Text(stage, style: TextStyle(
            color: isSelected ? Colors.white : Colors.white70,
            fontWeight: FontWeight.bold,
          )),
          selected: isSelected,
          showCheckmark: false,
          selectedColor: AppTheme.primaryColor,
          backgroundColor: Colors.white.withValues(alpha: 0.05),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isSelected ? AppTheme.primaryColor : Colors.white.withValues(alpha: 0.2)),
          ),
          onSelected: (selected) {
            setState(() {
              _selectedStage = selected ? stage : '';
              _selectedYear = '';
              if (selected) {
                _availableYears = _yearsByStage[stage] ?? [];
              } else {
                _availableYears = [];
              }
            });
          },
        );
      }).toList(),
    );
  }

  Widget _buildYearDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedYear.isNotEmpty ? _selectedYear : null,
          hint: Text('اختر السنة الدراسية', style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 14)),
          isExpanded: true,
          dropdownColor: const Color(0xFF1E293B),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          style: const TextStyle(color: Colors.white, fontSize: 14),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primaryColor),
          items: _availableYears.map((year) {
            return DropdownMenuItem(
              value: year,
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 18, color: AppTheme.primaryColor),
                  const SizedBox(width: 12),
                  Text(year, style: const TextStyle(color: Colors.white)),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedYear = value ?? '';
            });
          },
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller, 
    required String hint, 
    required IconData icon, 
    bool isPass = false,
    bool obscure = true,
    VoidCallback? onToggle,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPass && obscure,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.2), fontSize: 14),
        prefixIcon: Icon(icon, color: Colors.white.withValues(alpha: 0.3), size: 22),
        suffixIcon: isPass ? IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, 
            color: Colors.white.withValues(alpha: 0.2), 
            size: 20
          ), 
          onPressed: onToggle
        ) : null,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.5), width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      ),
      validator: validator,
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('لديك حساب بالفعل؟', style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 14)),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('تسجيل دخول', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 14))),
      ],
    );
  }

  Widget _buildSocialDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.05), thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('أو عبر', style: TextStyle(color: Colors.white.withValues(alpha: 0.2), fontSize: 12)),
        ),
        Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.05), thickness: 1)),
      ],
    );
  }

  Widget _buildSocialLogin() {
    return Row(
      children: [
        Expanded(
          child: _socialBtn(
            label: 'Google',
            icon: 'assets/images/google_logo.png',
            onTap: _handleGoogleSignIn,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _socialBtn(
            label: 'Facebook',
            icon: 'assets/images/facebook_logo.png',
            onTap: _handleFacebookSignIn,
          ),
        ),
      ],
    );
  }

  Widget _socialBtn({required String label, required String icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        height: 55,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              icon, 
              width: 24, 
              height: 24, 
              errorBuilder: (c, e, s) {
                if (label == 'Google') return const Icon(Icons.language_rounded, size: 24, color: Colors.redAccent);
                return const Icon(Icons.facebook_rounded, size: 24, color: Colors.blueAccent);
              }
            ),
            const SizedBox(width: 12),
            Flexible(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }

  Widget _buildBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(top: top, right: right, left: left, bottom: bottom, child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)])).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-30, -30), end: const Offset(30, 30), duration: duration, curve: Curves.easeInOutSine));
  }
}
