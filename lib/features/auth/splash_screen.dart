import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import 'onboarding_screen.dart';
import '../../core/utils/route_transitions.dart';
import '../../core/services/update_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _startApp();
  }

  void _startApp() async {
    // 1. الانتظار لظهور الأنيميشن
    await Future.delayed(const Duration(seconds: 2));
    
    if (!mounted) return;

    // 2. فحص التحديثات الجديدة أونلاين
    final updateInfo = await UpdateService.checkForUpdate();
    
    if (updateInfo != null && mounted) {
      UpdateService.showUpdateDialog(context, updateInfo);
      // إذا كان التحديث إجبارياً، نتوقف هنا ولا ننتقل لصفحة أخرى
      if (updateInfo['isForced']) return;
    }

    // 3. الانتقال للهيكل التالي
    if (mounted) {
      Navigator.pushReplacement(
        context,
        AppTransitions.fadeScaleRoute(const OnboardingScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // الأنيميشن الخاص بالشعار "نقطة البداية"
            Text(
              'نقطة البداية',
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            )
                .animate()
                .fadeIn(duration: 800.ms)
                .scale(delay: 200.ms, duration: 600.ms, curve: Curves.elasticOut)
                .shimmer(delay: 1500.ms, duration: 1.seconds, color: Colors.white24),
            
            const SizedBox(height: 16),
            
            Text(
              'رحلتك نحو التميز تبدأ من هنا',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white.withOpacity(0.5),
                letterSpacing: 1.2,
              ),
            )
                .animate()
                .fadeIn(delay: 1000.ms, duration: 800.ms)
                .moveY(begin: 20, end: 0),
                
            const SizedBox(height: 100),
            
            const CircularProgressIndicator(
              color: AppTheme.primaryColor,
              strokeWidth: 2,
            ).animate().fadeIn(delay: 1500.ms),
          ],
        ),
      ),
    );
  }
}
