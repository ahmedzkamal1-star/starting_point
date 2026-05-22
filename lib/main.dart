import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/features/auth/splash_screen.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart' as app;
import 'package:one_pixel/features/auth/login_screen.dart';
import 'package:one_pixel/features/auth/change_password_screen.dart';
import 'package:one_pixel/features/auth/banned_screen.dart';
import 'package:one_pixel/core/services/notification_service.dart';
import 'package:one_pixel/core/services/security_service.dart';
import 'package:one_pixel/core/desktop/window_manager_service.dart';
import 'package:one_pixel/core/widgets/adaptive_layout.dart';
import 'package:one_pixel/features/common/screens/security_lockout_screen.dart';
import 'package:one_pixel/features/student/course_details_screen.dart';
import 'package:one_pixel/features/student/screens/public_profile_screen.dart';
import 'package:one_pixel/features/courses/models/course_model.dart';
import 'package:one_pixel/features/courses/services/course_service.dart';
import 'package:one_pixel/features/admin/admin_dashboard_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'features/common/screens/no_internet_screen.dart';
import 'core/services/cache_service.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}

void main() async {
  // 1. ضمان تهيئة الـ Binding بأسرع وقت
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Cache Service (Hive)
  await AppCacheService.init();

  // Initialize Firebase
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint("Firebase init error: $e");
  }
  
  // 1.1. تجاوز مشاكل الـ SSL في الأجهزة القديمة
  HttpOverrides.global = MyHttpOverrides();
  
  // 2. تسجيل البروتوكول في الخلفية (بدون انتظار) لتجنب تأخير التشغيل
  if (!kIsWeb && Platform.isWindows) {
    _registerWindowsProtocol().catchError((e) => debugPrint("❌ Protocol failed: $e"));
  }

  // 3. تهيئة الخدمات بشكل متوازي (Parallel) لتقليل زمن الانتظار
  const supabaseUrl = 'https://gopolwcxcbmrxyyamuqv.supabase.co';
  const supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdvcG9sd2N4Y2Jtcnh5eWFtdXF2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzYyODI2NTUsImV4cCI6MjA5MTg1ODY1NX0.ufOqqo1DJsHgJODmjxH7p8ceoSZg02oyI5OrC0G1Pi0';

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseKey,
    ).timeout(
      const Duration(seconds: 8),
      onTimeout: () => throw TimeoutException('فشل الاتصال بخوادم الخدمة'),
    );

    NotificationService.initialize().catchError((e) => debugPrint("🔔 Notifications failed: $e"));

    runApp(
      const ProviderScope(
        child: OnePixelApp(),
      ),
    );
  } catch (e) {
    debugPrint("🚨 Critical initialization error: $e");
    runApp(
      ProviderScope(
        child: OnePixelApp(initError: e.toString()),
      ),
    );
  }
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class OnePixelApp extends ConsumerStatefulWidget {
  final String? initError;
  
  const OnePixelApp({
    super.key,
    this.initError,
  });

  @override
  ConsumerState<OnePixelApp> createState() => _OnePixelAppState();
}

class _OnePixelAppState extends ConsumerState<OnePixelApp> with WidgetsBindingObserver {
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _heartbeatTimer;
  bool _isOffline = false;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // ✅ Heartbeat System (30s presence updates)
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) => _sendHeartbeat());

    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
        );
      }
    });

    _initDeepLinking();
    _initConnectivity();
  }

  Future<void> _sendHeartbeat() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        await Supabase.instance.client.from('profiles').update({
          'last_seen': DateTime.now().toUtc().toIso8601String()
        }).eq('id', user.id);
      }
    } catch (_) {}
  }

  void _initConnectivity() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((results) {
      setState(() {
        _isOffline = results.contains(ConnectivityResult.none);
      });
    });
  }

  void _initDeepLinking() {
    _appLinks = AppLinks();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) async {
      debugPrint('🔗 Deep Link received: $uri');
      try {
        if (uri.toString().contains('access_token=') || uri.toString().contains('code=')) {
          final res = await Supabase.instance.client.auth.getSessionFromUrl(uri);
          
          if (res.session != null) {
            debugPrint("🔐 Auth successful via deep link");
            
            // ✅ [FORCE REFRESH] Invalidate providers to ensure the UI updates immediately
            ref.invalidate(authStateProvider);
            ref.invalidate(userModelProvider);

            // Force refresh the UI by going to splash to re-fetch profile
            navigatorKey.currentState?.pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const SplashScreen()), 
              (route) => false
            );
            return; // Exit after successful login navigation
          }
        }
        
        if (uri.host == 'course' && uri.pathSegments.isNotEmpty) {
          final String courseId = uri.pathSegments.first;
          final course = await CourseService().getCourseById(courseId);
          if (course != null) {
            navigatorKey.currentState?.push(
              MaterialPageRoute(builder: (_) => CourseDetailsScreen(course: course)),
            );
          }
        }

        if (uri.host == 'profile' && uri.pathSegments.isNotEmpty) {
          final String userId = uri.pathSegments.first;
          navigatorKey.currentState?.push(
            MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: userId)),
          );
        }
      } catch (e) {
        debugPrint('❌ Error parsing deep link: $e');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSubscription?.cancel();
    _connectivitySubscription?.cancel();
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recheckSecurity();
    }
  }

  Future<void> _recheckSecurity() async {
    final stillSecure = await SecurityService.isDeviceSecure().catchError((_) => true);
    if (!stillSecure) {
      if (mounted) setState(() {}); 
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final isMockAdmin = ref.watch(isMockAdminProvider);
    
    ref.listen<AsyncValue<User?>>(authStateProvider, (previous, next) {
      // Only trigger logout logic if the state is NOT loading and NOT in error
      // this prevents accidental logouts when internet is lost and stream emits error
      if (next is AsyncData<User?>) {
        final prevId = previous?.valueOrNull?.id;
        final nextId = next.value?.id;
        
        if (prevId != null && nextId == null) {
          navigatorKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        }
      }
    });

    // ✅ [SECURITY] Middleware Guard: طرد المستخدم المحظور فوراً
    ref.listen<AsyncValue<app.UserModel?>>(userModelProvider, (previous, next) {
      if (next is AsyncData<app.UserModel?>) {
        final user = next.value;
        if (user != null) {
          final isBanned = user.isFrozen || 
                           (user.bannedUntil != null && user.bannedUntil!.isAfter(DateTime.now().toUtc()));
          
          if (isBanned) {
            // تفريغ الذاكرة فوراً وإظهار شاشة الحظر
            navigatorKey.currentState?.pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (_) => BannedScreen(
                  userName: user.name,
                )
              ),
              (route) => false,
            );
          }
        }
      }
    });

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'One Pixel - ون بيكسل',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [
        Locale('ar', 'EG'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return AdaptiveLayout(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: _isOffline 
                ? PremiumOfflineScreen(onRetry: () async {
                    final result = await Connectivity().checkConnectivity();
                    setState(() {
                      _isOffline = result.contains(ConnectivityResult.none);
                    });
                  })
                : child!,
          ),
        );
      },
      initialRoute: '/',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
      },
      home: isMockAdmin ? const AdminDashboardScreen() : const SplashScreen(),
    );
  }
}


/// تسجيل رابط العودة (Deep Link) في سجل الويندوز تلقائياً
Future<void> _registerWindowsProtocol() async {
  if (!Platform.isWindows) return;
  final String protocol = 'io.supabase.onepixel';
  final String exePath = Platform.resolvedExecutable;

  try {
    // 1. إنشاء المفتاح الرئيسي للبروتوكول
    await Process.run('reg', ['add', 'HKCU\\Software\\Classes\\$protocol', '/ve', '/d', 'URL:One Pixel Protocol', '/f']);
    await Process.run('reg', ['add', 'HKCU\\Software\\Classes\\$protocol', '/v', 'URL Protocol', '/d', '', '/f']);
    
    // 2. ربط البروتوكول بمسار البرنامج الحالي
    await Process.run('reg', ['add', 'HKCU\\Software\\Classes\\$protocol\\shell\\open\\command', '/ve', '/d', '\"$exePath\" \"%1\"', '/f']);
    
    debugPrint('✅ Windows Protocol Registered for: $exePath');
  } catch (e) {
    debugPrint('❌ Failed to register Windows protocol: $e');
  }
}
