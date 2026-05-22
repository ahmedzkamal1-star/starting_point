import 'dart:io';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/utils/validators.dart';
import '../../core/utils/route_transitions.dart';
import '../../core/widgets/premium_dialogs.dart';
import '../../core/models/user_role.dart';
import 'providers/auth_provider.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';
import '../../core/widgets/three_d_arrow_logo.dart';
import '../common/loading_overlay.dart';
import 'package:one_pixel/core/services/biometric_service.dart';
import 'splash_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with TickerProviderStateMixin {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _secureStorage = const FlutterSecureStorage();

  bool _rememberMe = true;
  bool _obscurePass = true;
  bool _canBiometric = false;
  bool _isSyncing = false;
  final _biometricService = BiometricService();

  late AnimationController _shimmerController;
  late Animation<double> _shimmerAnimation;

  late AnimationController _slideOutController;
  late Animation<Offset> _formSlideOut;
  late Animation<Offset> _brandingSlideOut;
  late Animation<double> _fadeOut;

  bool _isListeningToAuth = false;
  Timer? _windowsAuthTimer;

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _checkBiometrics();
    _slideOutController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _formSlideOut = Tween<Offset>(begin: Offset.zero, end: const Offset(1.5, 0))
        .animate(CurvedAnimation(parent: _slideOutController, curve: Curves.easeInCubic));
    _brandingSlideOut = Tween<Offset>(begin: Offset.zero, end: const Offset(-1.5, 0))
        .animate(CurvedAnimation(parent: _slideOutController, curve: Curves.easeInCubic));
    _fadeOut = Tween<double>(begin: 1.0, end: 0.0)
        .animate(CurvedAnimation(parent: _slideOutController, curve: const Interval(0.5, 1.0)));

    _shimmerController = AnimationController(vsync: this, duration: 2000.ms)..repeat();
    _shimmerAnimation = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.linear),
    );
  }

  Future<void> _checkBiometrics() async {
    final available = await _biometricService.isBiometricAvailable();
    if (mounted) setState(() => _canBiometric = available);
  }

  @override
  void dispose() {
    _windowsAuthTimer?.cancel();
    _shimmerController.dispose();
    _slideOutController.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool('remember_me') ?? true;
    if (!remember) return;
    final email = prefs.getString('saved_email') ?? '';
    final pass = await _secureStorage.read(key: 'saved_password') ?? '';
    if (mounted) {
      setState(() {
        _rememberMe = remember;
        _emailCtrl.text = email;
        _passCtrl.text = pass;
      });
    }
  }

  Future<void> _saveCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('remember_me', _rememberMe);
    if (_rememberMe) {
      await prefs.setString('saved_email', _emailCtrl.text.trim());
      await _secureStorage.write(key: 'saved_password', value: _passCtrl.text.trim());
    } else {
      await prefs.remove('saved_email');
      await _secureStorage.delete(key: 'saved_password');
    }
  }

  Future<void> _handleBiometricLogin() async {
    if (_isSyncing) return;
    if (_emailCtrl.text.isEmpty || _passCtrl.text.isEmpty) {
      if (mounted) PremiumDialogs.showSuccess(context, 'لتفعيل الدخول السريع، يرجى تسجيل الدخول يدوياً مرة واحدة مع تفعيل خيار "تذكرني" 🔐', title: 'تنبيه الأمان');
      return;
    }
    
    try {
      final authenticated = await _biometricService.authenticate();
      if (authenticated && mounted) {
        setState(() => _isSyncing = true);
        await _performLoginLogic();
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _handleLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSyncing = true);
    await _saveCredentials();
    await _performLoginLogic();
  }

  Future<void> _performLoginLogic() async {
    try {
      await ref.read(authControllerProvider.notifier).login(_emailCtrl.text.trim(), _passCtrl.text.trim());
      await _afterLogin();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isSyncing = true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithGoogle();
      if (!kIsWeb && Platform.isWindows && mounted) {
        _waitForWindowsSession();
      } else {
        await _afterLogin();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في جوجل: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _handleFacebookSignIn() async {
    setState(() => _isSyncing = true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithFacebook();
      if (!kIsWeb && Platform.isWindows && mounted) {
        _waitForWindowsSession();
      } else {
        await _afterLogin();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'خطأ في فيسبوك: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _waitForWindowsSession() {
    _isListeningToAuth = true;
    PremiumDialogs.showSuccess(
      context, 
      'يرجى إكمال تسجيل الدخول في المتصفح الذي تم فتحه تلقائياً. سنقوم بمزامنة حسابك بمجرد الانتهاء... 🌐',
      title: 'تسجيل الدخول عبر المتصفح'
    );

    _windowsAuthTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted || !_isListeningToAuth) {
        timer.cancel();
        return;
      }
      
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        timer.cancel();
        _isListeningToAuth = false;
        if (mounted) {
          setState(() => _isSyncing = false);
          await _afterLogin();
        }
      }
    });

    Future.delayed(const Duration(minutes: 2), () {
      if (mounted && _isListeningToAuth) {
        _isListeningToAuth = false;
        setState(() => _isSyncing = false);
        showErrorSnackBar(context, 'انتهت مهلة تسجيل الدخول. يرجى المحاولة مرة أخرى.');
      }
    });
  }

  Future<void> _afterLogin() async {
    if (!mounted) return;
    final authState = ref.read(authControllerProvider);
    if (authState.hasError) {
      showErrorSnackBar(context, 'خطأ: ${authState.error}');
      return;
    }
    await _slideOutController.forward();
    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        AppTransitions.fadeScaleRoute(const SplashScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: LoadingOverlay(
        isLoading: authState.isLoading || _isSyncing,
        status: 'جاري التحقق من هويتك... 🔐',
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 1000;
            
            return Stack(
              children: [
                // Premium Cinematic Background
                _buildBlob(top: -100, right: -150, size: 600, color: const Color(0xFF6366F1).withValues(alpha: 0.15), duration: 15.seconds),
                _buildBlob(bottom: -150, left: -100, size: 500, color: const Color(0xFFA855F7).withValues(alpha: 0.1), duration: 20.seconds),
                
                // Subtle Grid Pattern
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.03,
                    child: CustomPaint(painter: GridPainter()),
                  ),
                ),

                Positioned.fill(
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(color: const Color(0xFF020617).withValues(alpha: 0.8)),
                  ),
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
    return FadeTransition(
      opacity: _fadeOut,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            children: [
              Expanded(
                flex: 1,
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLogo(),
                      const SizedBox(height: 32),
                      const Text(
                        'مرحباً بك في ون بيكسل 🚀',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'أول منصة تعليمية ذكية تضعك على الطريق الصحيح للتميز الأكاديمي والمهني.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 16,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 40),
                      _buildDesktopStats(),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: SlideTransition(
                  position: _formSlideOut,
                  child: Center(
                    child: _buildGlassContainer(isWide: true),
                  ),
                ),
              ),
            ],
          ),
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
            const SizedBox(height: 60),
            _buildLogo(),
            const SizedBox(height: 40),
            _buildGlassContainer(isWide: false),
            const SizedBox(height: 40),
            _buildFooter(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return const ThreeDArrowLogo(
      size: 150,
      showText: true,
    ).animate().fadeIn(duration: 800.ms).scale(begin: const Offset(0.8, 0.8), end: const Offset(1.0, 1.0));
  }

  Widget _buildGlassContainer({required bool isWide}) {
    return Container(
      width: isWide ? 420 : double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.1),
            blurRadius: 40,
            spreadRadius: -10,
            offset: const Offset(0, 20),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'تسجيل الدخول',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white, 
                    fontSize: 28, 
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'أهلاً بك مجدداً في ون بيكسل',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 14),
                ),
                const SizedBox(height: 40),
                _buildInputField(
                  controller: _emailCtrl,
                  hint: 'البريد الإلكتروني',
                  icon: Icons.alternate_email_rounded,
                  validator: AppValidators.email
                ),
                const SizedBox(height: 20),
                _buildInputField(
                  controller: _passCtrl,
                  hint: 'كلمة المرور',
                  icon: Icons.lock_outline_rounded,
                  validator: AppValidators.password,
                  isPass: true
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Theme(
                          data: ThemeData(unselectedWidgetColor: Colors.white24),
                          child: Checkbox(
                            value: _rememberMe,
                            onChanged: (v) => setState(() => _rememberMe = v ?? false),
                            activeColor: const Color(0xFF6366F1),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                        ),
                        Text('تذكرني', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13)),
                      ],
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(context, AppTransitions.premiumSmoothRoute(const ForgotPasswordScreen())),
                      child: const Text('نسيت المرور؟', style: TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.w600, fontSize: 13))
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                _buildLoginButton(),
                const SizedBox(height: 24),
                _buildSocialDivider(),
                const SizedBox(height: 24),
                _buildSocialLogin(),
              ],
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildLoginButton() {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ElevatedButton(
        onPressed: _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('دخول آمن', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Colors.white)),
            const SizedBox(width: 12),
            if (_canBiometric) _buildBiometricIcon(),
          ],
        ),
      ),
    );
  }

  Widget _buildBiometricIcon() {
    return GestureDetector(
      onTap: _handleBiometricLogin,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.fingerprint_rounded, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller, 
    required String hint, 
    required IconData icon, 
    String? Function(String?)? validator, 
    bool isPass = false
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPass && _obscurePass,
      validator: validator,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.2), fontSize: 15),
        prefixIcon: Icon(icon, color: Colors.white.withValues(alpha: 0.3), size: 22),
        suffixIcon: isPass ? IconButton(
          icon: Icon(_obscurePass ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white.withValues(alpha: 0.3), size: 20), 
          onPressed: () => setState(() => _obscurePass = !_obscurePass)
        ) : null,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: Color(0xFF6366F1), width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      ),
    );
  }

  Widget _buildDesktopStats() {
    return Row(
      children: [
        _statItem('10K+', 'طالب نشط'),
        const SizedBox(width: 40),
        _statItem('500+', 'دورة تدريبية'),
      ],
    );
  }

  Widget _statItem(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13)),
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
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(icon, width: 24, height: 24, errorBuilder: (c, e, s) => const Icon(Icons.login, size: 20, color: Colors.white24)),
            const SizedBox(width: 12),
            Flexible(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('ليس لديك حساب؟', style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 14)),
        TextButton(
          onPressed: () => Navigator.push(context, AppTransitions.premiumSmoothRoute(const SignupScreen())), 
          child: const Text('انضم إلينا', style: TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.bold, fontSize: 14))
        ),
      ],
    );
  }

  Widget _buildBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(top: top, right: right, left: left, bottom: bottom, child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)])).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-30, -30), end: const Offset(30, 30), duration: duration, curve: Curves.easeInOutSine));
  }
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1.0;

    for (double i = 0; i < size.width; i += 40) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += 40) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
