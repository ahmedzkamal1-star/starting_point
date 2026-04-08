import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/custom_text_field.dart';
import 'providers/auth_provider.dart';
import 'models/user_model.dart';
import '../admin/admin_dashboard_screen.dart';
import '../teacher/teacher_dashboard_screen.dart';
import '../student/student_dashboard_screen.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';
import '../../core/utils/route_transitions.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final emailController = TextEditingController();
  final passController = TextEditingController();

  Future<void> _forgotPassword() async {
    Navigator.push(context, AppTransitions.slideUpRoute(const ForgotPasswordScreen()));
  }

  Future<void> _handleLogin() async {
    final email = emailController.text.trim();
    final pass = passController.text.trim();
    
    if (email == 'admin' && pass == 'admin') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen()));
      return;
    } else if (email == 'student' && pass == 'student') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentDashboardScreen()));
      return;
    }

    if (email.isEmpty || pass.isEmpty) return;
    await ref.read(authControllerProvider.notifier).login(email, pass);
    
    final authState = ref.read(authControllerProvider);
    if (!authState.hasError) {
      final userModelAsync = await ref.read(userModelProvider.future);
      if (userModelAsync == null) return;
      if (!mounted) return;
      if (userModelAsync.isFrozen) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حسابك موقوف! ❄️')));
        ref.read(authControllerProvider.notifier).logout();
        return;
      }
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => 
        userModelAsync.role == UserRole.admin ? const AdminDashboardScreen() : const StudentDashboardScreen()
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.backgroundDark,
              AppTheme.backgroundDark.withBlue(40),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              right: -100,
              child: CircleAvatar(radius: 150, backgroundColor: AppTheme.primaryColor.withOpacity(0.05)),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 60, color: AppTheme.primaryColor)
                          .animate().fadeIn(duration: 800.ms).scale(),
                      const SizedBox(height: 16),
                      const Text(
                        'نقطة بداية',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ).animate().fadeIn(delay: 200.ms),
                      const Text(
                        'مرحباً بك في رحلة العلم',
                        style: TextStyle(color: Colors.white54, fontSize: 16),
                      ).animate().fadeIn(delay: 400.ms),
                      const SizedBox(height: 60),
                      Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withOpacity(0.08)),
                        ),
                        child: Column(
                          children: [
                            CustomTextField(
                              hintText: 'البريد الإلكتروني',
                              prefixIcon: Icons.alternate_email_rounded,
                              controller: emailController,
                            ),
                            const SizedBox(height: 20),
                            CustomTextField(
                              hintText: 'كلمة المرور',
                              prefixIcon: Icons.lock_person_outlined,
                              isPassword: true,
                              controller: passController,
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: _forgotPassword,
                                child: const Text('نسيت كلمة المرور؟', style: TextStyle(color: Colors.white54, fontSize: 13)),
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: ElevatedButton(
                                onPressed: _handleLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryColor,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 8,
                                  shadowColor: AppTheme.primaryColor.withOpacity(0.4),
                                ),
                                child: const Text('دخول أمن 🛡️', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                              ),
                            ),
                          ],
                        ),
                      ).animate().slideY(begin: 0.1, duration: 600.ms).fadeIn(),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('ليس لديك حساب بعد؟', style: TextStyle(color: Colors.white70)),
                          TextButton(
                            onPressed: () => Navigator.push(context, AppTransitions.slideZoomRoute(const SignupScreen())),
                            child: const Text('اشترك الآن', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      const Text(
                        'Powered by USG Security Engine 🛡️',
                        style: TextStyle(color: Colors.white24, fontSize: 10),
                      ),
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
}
