import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/app_theme.dart';
import 'core/providers/theme_provider.dart';
import 'features/auth/splash_screen.dart';
import 'core/services/security_service.dart';
import 'firebase_options.dart'; 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // فحص أمان الجهاز قبل التشغيل
  final isSecure = await SecurityService.isDeviceSecure();
  
  runApp(
    ProviderScope(
      child: isSecure 
        ? const StartingPointApp()
        : const LockoutScreen(), // قفل التطبيق إذا اكتشفنا بيئة غير آمنة
    ),
  );
}

/// شاشة القفل عند اكتشاف بيئة غير آمنة
class LockoutScreen extends StatelessWidget {
  const LockoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF0D0D12),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.security, size: 80, color: Colors.redAccent),
                const SizedBox(height: 24),
                const Text(
                  'بيئة غير آمنة 🛑',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                const Text(
                  'عذراً، تطبيق "نقطة البداية" لا يعمل على الأجهزة المخترقة (Root) أو المحاكيات (Emulators) لحماية حقوق المحتوى والأمان.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
                const SizedBox(height: 32),
                const Text(
                  'يرجى استخدام جهاز حقيقي غير روت.',
                  style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StartingPointApp extends ConsumerWidget {
  const StartingPointApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    
    return MaterialApp(
      title: 'نقطة البداية - Starting Point',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode, 
      locale: const Locale('ar', 'EG'), // تفعيل العربية كلغة أساسية
      supportedLocales: const [
        Locale('ar', 'EG'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(), // البدء من شاشة الـ Splash
    );
  }
}


class InitialScreen extends StatelessWidget {
  const InitialScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('نقطة البداية'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.rocket_launch, size: 80, color: AppTheme.primaryColor),
            const SizedBox(height: 24),
            Text(
              'أهلاً بك في منصة نقطة البداية',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            const Text('تم بناء هيكلة التطبيق بنجاح!'),
          ],
        ),
      ),
    );
  }
}
