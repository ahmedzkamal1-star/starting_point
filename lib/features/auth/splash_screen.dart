import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';
import 'onboarding_screen.dart';
import '../../core/utils/route_transitions.dart';
import '../../core/services/update_service.dart';
import '../../core/services/security_service.dart';
import 'login_screen.dart';
import '../admin/admin_dashboard_screen.dart';
import '../student/student_dashboard_screen.dart';
import '../teacher/teacher_dashboard_screen.dart';
import '../../core/utils/snackbar_utils.dart';
import 'providers/auth_provider.dart';
import 'models/user_model.dart';
import 'dart:math' as math;
import '../common/screens/security_lockout_screen.dart';
import '../../core/services/notification_service.dart';
import '../../core/widgets/three_d_arrow_logo.dart';
import 'banned_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _animController;
  late Animation<double> _lightConvergenceAnimation;
  late Animation<double> _logoRevealAnimation;
  late AnimationController _shimmerController;
  late Animation<double> _shimmerAnimation;

  String _statusMessage = 'جاري التحميل...';
  double _progress = 0.0;


  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: 1000.ms)..forward();

    _animController = AnimationController(vsync: this, duration: 2000.ms);

    _lightConvergenceAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: const Interval(0.0, 0.4, curve: Curves.easeOutCubic)),
    );

    _logoRevealAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: const Interval(0.1, 0.5, curve: Curves.easeOutBack)),
    );

    _shimmerController = AnimationController(vsync: this, duration: 3000.ms)..repeat();
    _shimmerAnimation = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.linear),
    );

    _animController.addListener(() {
      if (!mounted) return;
    });

    _animController.forward();
    _initializeApp();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _animController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    try {
      final initResults = await Future.wait<dynamic>([
        UpdateService.checkForUpdate().catchError((_) => null),
        SecurityService.getDeviceId().catchError((_) => 'unknown'),
        SecurityService.isDeviceSecure().catchError((_) => true),
      ]);

      if (!mounted) return;

      final Map<String, dynamic>? updateInfo = initResults[0] as Map<String, dynamic>?;
      final bool isSecure = initResults[2] as bool;

      if (!isSecure && mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SecurityLockoutScreen()));
        return;
      }

      if (updateInfo != null && mounted) {
        final shouldUpdate = await UpdateService.showUpdateDialog(context, updateInfo);
        if (!mounted) return;
        if (shouldUpdate == false && updateInfo['isForced'] == true) {
          SystemNavigator.pop();
          return;
        }
      }

      if (mounted) {
        setState(() {
          _statusMessage = 'جاري التحقق من الهوية...';
          _progress = 0.4;
        });
      }

      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        await _handleUnauthenticatedUser();
        return;
      }

      await _handleAuthenticatedUser(user);
    } catch (e) {
      debugPrint('🚨 SplashScreen Error: $e');
      if (mounted) {
        Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const LoginScreen()));
      }
    }
  }

  Future<void> _handleUnauthenticatedUser() async {
    await Future.delayed(const Duration(milliseconds: 2000)); // Give animation time to play
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final isFirstTime = prefs.getBool('is_first_time') ?? true;

    if (mounted) {
      Navigator.pushReplacement(
        context,
        AppTransitions.fadeScaleRoute(isFirstTime ? const OnboardingScreen() : const LoginScreen())
      );
    }
  }

  Future<void> _handleAuthenticatedUser(User user) async {
    try {
      // 1. التحقق من الحظر التلقائي (Auto-Ban Check) - أولوية قصوى
      setState(() { _statusMessage = 'جاري التحقق من الصلاحيات...'; _progress = 0.5; });
      final isBanned = await SecurityService.isUserBanned(user.id);
      
      if (isBanned && mounted) {
        Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const BannedScreen()));
        return;
      }

      // 2. تحديث الحالة قبل تحميل البيانات
      if (mounted) {
        setState(() { _statusMessage = 'جاري مزامنة بياناتك...'; _progress = 0.7; });
      }

      final results = await Future.wait<dynamic>([
        ref.read(userModelProvider.future),
        _checkMaintenanceMode(),
      ]);

      if (!mounted) return;

      final UserModel? userData = results[0] as UserModel?;
      final bool isMaintenance = results[1] as bool;

      if (mounted) {
        setState(() { _statusMessage = 'جاري تجهيز لوحة التحكم...'; _progress = 0.85; });
      }

      if (userData == null) {
        // إذا لم يكن له ملف، نوجهه للتسجيل أو الدخول مجدداً
        await Supabase.instance.client.auth.signOut();
        if (mounted) {
          Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const LoginScreen()));
        }
        return;
      }

      final isFrozen = userData.isFrozen;
      final String role = userData.role.name;
      final isApproved = userData.isApproved;

      if (role == 'student' && !kIsWeb) {
        final currentDeviceId = await SecurityService.getDeviceId();
        if (!mounted) return;
        final storedDeviceId = userData.deviceId;

        if (storedDeviceId == null) {
          try {
            await Supabase.instance.client.from('profiles').update({'device_id': currentDeviceId}).eq('id', user.id);
          } catch (e) {
            debugPrint('Failed to bind device_id: $e');
          }
        } else if (storedDeviceId != currentDeviceId) {
          await Supabase.instance.client.auth.signOut();
          if (mounted) {
            showErrorSnackBar(context, 'عذراً، هذا الحساب مسجل على هاتف آخر 📱🛑');
            Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const LoginScreen()));
          }
          return;
        }
      }

      if (isFrozen) {
        await _handleFrozenAccount();
        return;
      }

      if (role == 'teacher' && !isApproved) {
        await _handleUnapprovedAccount();
        return;
      }

      if (isMaintenance && role != 'admin') {
        await _handleMaintenanceMode();
        return;
      }

      if (!mounted) return;

      if (mounted) {
        setState(() {
          _statusMessage = 'مرحباً بعودتك!';
          _progress = 1.0;
        });
      }

      await Future.delayed(const Duration(milliseconds: 1500)); // Allow animation to finish
      if (!mounted) return;

      Widget destination;
      if (role == 'admin') {
        destination = const AdminDashboardScreen();
      } else if (role == 'teacher') {
        destination = const TeacherDashboardScreen();
      } else {
        destination = const StudentDashboardScreen();
      }

      if (mounted) {
        if (role == 'student') {
          NotificationService.listenToNotifications(user.id);
        }
        Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(destination));
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (!mounted) return;
      Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const LoginScreen()));
    }
  }


  Future<void> _handleFrozenAccount() async {
    await Supabase.instance.client.auth.signOut();
    if (mounted) {
      showErrorSnackBar(context, 'تم تجميد هذا الحساب من قبل الإدارة ❄️');
      Navigator.pushReplacement(context, AppTransitions.fadeScaleRoute(const LoginScreen()));
    }
  }

  Future<void> _handleUnapprovedAccount() async {
    await Supabase.instance.client.auth.signOut();
    if (mounted) {
      showSuccessSnackBar(context, 'حسابك قيد المراجعة من قبل الإدارة! ⏳');
      Navigator.pushReplacement(context,
          AppTransitions.fadeScaleRoute(const LoginScreen()));
    }
  }

  Future<bool> _checkMaintenanceMode() async {
    try {
      final response = await Supabase.instance.client
          .from('settings')
          .select('data')
          .eq('key', 'security')
          .single();
      final data = response['data'] as Map<String, dynamic>;
      return data['maintenanceMode'] ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> _handleMaintenanceMode() async {
    if (mounted) {
      showInfoSnackBar(context, 'التطبيق في وضع الصيانة حالياً. يرجى المحاولة لاحقاً.');
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: FadeTransition(
        opacity: _fadeController,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Pure Dark Background to match logo
            // Background Effects
            if (_animController.value < 0.4)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _lightConvergenceAnimation,
                  builder: (context, _) => CustomPaint(
                    painter: LightConvergencePainter(progress: _lightConvergenceAnimation.value),
                  ),
                ),
              ),

            // Logo and Loading Center Section
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Hero(
                    tag: 'app_logo',
                    child: FadeTransition(
                      opacity: _logoRevealAnimation,
                      child: ScaleTransition(
                        scale: _logoRevealAnimation,
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.02),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.05), width: 1),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
                                blurRadius: 60,
                                spreadRadius: 10,
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 220,
                              height: 220,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              isAntiAlias: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  // Progress Bar
                  SizedBox(
                    width: 220,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: _progress,
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                        minHeight: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Status Text with Shimmer effect
                  AnimatedBuilder(
                    animation: _shimmerController,
                    builder: (context, child) {
                      return ShaderMask(
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.5),
                              Colors.white,
                              Colors.white.withValues(alpha: 0.5),
                            ],
                            stops: [
                              _shimmerAnimation.value - 0.4,
                              _shimmerAnimation.value,
                              _shimmerAnimation.value + 0.4,
                            ],
                          ).createShader(bounds);
                        },
                        child: Text(
                          _statusMessage,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            // Elite Footer
            Positioned(
              bottom: size.height * 0.05,
              child: Opacity(
                opacity: 0.3,
                child: Text(
                  '© 2026 One Pixel - Elite Experience',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5), 
                    fontSize: 10, 
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.bold,
                  )
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  ELITE PAINTERS
// ═══════════════════════════════════════════════════════════════


class LightConvergencePainter extends CustomPainter {
  final double progress;
  LightConvergencePainter({required this.progress});

  final math.Random _random = math.Random(42);
  final List<Offset> _particles = [];

  void _initParticles(Size size) {
    if (_particles.isEmpty) {
      for (int i = 0; i < 150; i++) {
        _particles.add(Offset(
          _random.nextDouble() * size.width,
          _random.nextDouble() * size.height,
        ));
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _initParticles(size);
    final center = Offset(size.width / 2, size.height / 2);

    final particlePaint = Paint()
      ..color = AppTheme.primaryColor.withValues(alpha: 0.5 * (1.0 - progress))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

    for (var originalPosition in _particles) {
      final currentPosition = Offset(
        originalPosition.dx + (center.dx - originalPosition.dx) * progress,
        originalPosition.dy + (center.dy - originalPosition.dy) * progress,
      );

      canvas.drawCircle(currentPosition, 1.5 * (1.0 - progress), particlePaint);
    }
  }

  @override
  bool shouldRepaint(LightConvergencePainter oldDelegate) => oldDelegate.progress != progress;
}
