import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/premium_dialogs.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  
  double _strength = 0;
  String _strengthText = '';
  Color _strengthColor = Colors.grey;

  @override
  void initState() {
    super.initState();
    _newPassController.addListener(_checkPasswordStrength);
  }

  void _checkPasswordStrength() {
    String pass = _newPassController.text;
    double strength = 0;
    
    if (pass.length >= 6) strength += 0.2;
    if (pass.length >= 10) strength += 0.2;
    if (pass.contains(RegExp(r'[A-Z]'))) strength += 0.2;
    if (pass.contains(RegExp(r'[0-9]'))) strength += 0.2;
    if (pass.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength += 0.2;

    setState(() {
      _strength = strength;
      if (strength <= 0.2) {
        _strengthText = 'ضعيفة جداً ⚠️';
        _strengthColor = Colors.red;
      } else if (strength <= 0.4) {
        _strengthText = 'ضعيفة 🟠';
        _strengthColor = Colors.orange;
      } else if (strength <= 0.6) {
        _strengthText = 'متوسطة 🟡';
        _strengthColor = Colors.yellow;
      } else if (strength <= 0.8) {
        _strengthText = 'قوية ✅';
        _strengthColor = Colors.lightGreen;
      } else {
        _strengthText = 'قوية جداً 🔥';
        _strengthColor = Colors.green;
      }
    });
  }

  @override
  void dispose() {
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _newPassController.text.trim()),
      );
      
      if (!mounted) return;
      await PremiumDialogs.showSuccess(context, 'تم تحديث كلمة المرور بنجاح! 🔐\nيمكنك الآن تسجيل الدخول بكلمة المرور الجديدة.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) PremiumDialogs.showError(context, 'فشل التحديث: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('أمان الحساب 🔐', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          foregroundColor: isDark ? Colors.white : Colors.black,
        ),
        body: Stack(
          children: [
            // Decorative Blobs
            Positioned(top: -100, right: -100, child: _buildBlob(200, AppTheme.primaryColor.withValues(alpha: 0.1))),
            Positioned(bottom: -50, left: -50, child: _buildBlob(150, Colors.orange.withValues(alpha: 0.05))),

            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.lock_reset_rounded, size: 64, color: AppTheme.primaryColor),
                      ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
                    ),
                    const SizedBox(height: 40),
                    
                    const Text('تغيير كلمة المرور', 
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -1)
                    ),
                    const SizedBox(height: 8),
                    Text('يرجى إدخال كلمة مرور قوية مكونة من 6 أحرف على الأقل.', 
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 14)
                    ),
                    const SizedBox(height: 32),
                    
                    _buildPremiumField(
                      controller: _newPassController,
                      label: 'كلمة المرور الجديدة',
                      hint: '••••••••',
                      obscure: _obscureNew,
                      onToggle: () => setState(() => _obscureNew = !_obscureNew),
                      isDark: isDark,
                      prefixIcon: Icons.vpn_key_rounded,
                    ),
                    
                    const SizedBox(height: 12),
                    // Strength Indicator
                    _buildStrengthIndicator(),
                    
                    const SizedBox(height: 24),
                    
                    _buildPremiumField(
                      controller: _confirmPassController,
                      label: 'تأكيد كلمة المرور',
                      hint: '••••••••',
                      obscure: _obscureConfirm,
                      onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      isDark: isDark,
                      prefixIcon: Icons.verified_user_rounded,
                      validator: (v) {
                        if (v != _newPassController.text) return 'كلمات المرور غير متطابقة';
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 48),
                    
                    _buildActionButton(),
                    
                    const SizedBox(height: 24),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('إلغاء والعودة', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStrengthIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('قوة كلمة المرور:', style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
            Text(_strengthText, style: TextStyle(fontSize: 10, color: _strengthColor, fontWeight: FontWeight.w900)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: _strength,
            backgroundColor: Colors.grey.withValues(alpha: 0.1),
            valueColor: AlwaysStoppedAnimation<Color>(_strengthColor),
            minHeight: 4,
          ),
        ),
      ],
    ).animate().fadeIn();
  }

  Widget _buildPremiumField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    required bool isDark,
    required IconData prefixIcon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8, bottom: 8),
          child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          validator: validator ?? (v) => (v == null || v.length < 6) ? 'كلمة المرور قصيرة جداً' : null,
          style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.withValues(alpha: 0.5)),
            filled: true,
            fillColor: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : Colors.white,
            prefixIcon: Icon(prefixIcon, color: AppTheme.primaryColor, size: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: isDark ? BorderSide(color: Colors.white.withValues(alpha: 0.05)) : BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: isDark ? BorderSide(color: Colors.white.withValues(alpha: 0.05)) : BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
            ),
            suffixIcon: IconButton(
              icon: Icon(obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.grey, size: 20),
              onPressed: onToggle,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton() {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _updatePassword,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 8,
          shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
        ),
        child: _isLoading 
          ? const CircularProgressIndicator(color: Colors.white)
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.security_rounded, color: Colors.white),
                const SizedBox(width: 12),
                const Text('تأكيد التغيير وتأمين الحساب', 
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)
                ),
              ],
            ),
      ),
    ).animate().fadeIn(delay: 400.ms).moveY(begin: 20, end: 0);
  }

  Widget _buildBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)],
      ),
    );
  }
}
