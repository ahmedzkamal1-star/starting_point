import 'dart:io' show Platform;
import 'dart:math'; // ✅ إضافة مكتبة الرياضيات للقيم العشوائية
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart' as g_auth;
import '../models/user_model.dart' as app;
import '../../../main.dart';
import '../login_screen.dart';
import 'package:one_pixel/core/services/security_service.dart';

// مراقبة حالة المستخدم الحالية في Supabase Auth
final authStateProvider = StreamProvider<User?>((ref) async* {
  yield Supabase.instance.client.auth.currentUser;
  yield* Supabase.instance.client.auth.onAuthStateChange.map((event) => event.session?.user);
});

// وضع الطوارئ للمدير (Mock Auth)
final isMockAdminProvider = StateProvider<bool>((ref) => false);

final userModelProvider = StreamProvider<app.UserModel?>((ref) {
  final isMockAdmin = ref.watch(isMockAdminProvider);
  if (isMockAdmin) {
    return Stream.value(app.UserModel(
      uid: 'admin_bypass_uid',
      name: 'مدير الطوارئ (وضع الإنقاذ)',
      email: 'admin@startingpoint.com',
      role: app.UserRole.admin,
      isApproved: true,
    ));
  }

  final userId = ref.watch(authStateProvider.select((u) => u.valueOrNull?.id));
  if (userId == null) return Stream.value(null);

  // ✅ Stream with a robust generator that fetches initially via REST and gracefully handles Realtime errors
  return () async* {
    // 1. جلب البيانات الأساسية فوراً وبشكل موثوق باستخدام REST API لتجنب أي شاشة حمراء أو كراش
    try {
      final res = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (res != null) {
        yield app.UserModel.fromMap(res, userId);
      } else {
        yield null;
      }
    } catch (e) {
      debugPrint('❌ Error fetching initial profile via Future: $e');
      yield null;
    }

    // 2. محاولة الاستماع للـ Realtime Stream، مع معالجة الاستثناءات لمنع انهيار التطبيق
    try {
      final realtimeStream = Supabase.instance.client
          .from('profiles')
          .stream(primaryKey: ['id'])
          .eq('id', userId)
          .map((data) {
            if (data.isEmpty) return null;
            return app.UserModel.fromMap(data.first, userId);
          });

      await for (final model in realtimeStream.handleError((err) {
        debugPrint('⚠️ Realtime subscription error handled silently: $err');
      })) {
        yield model;
      }
    } catch (realtimeError) {
      debugPrint('❌ Realtime stream subscription threw an exception: $realtimeError');
    }
  }();

});

class AuthController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  // مرجع GoogleSignIn يُعاد استخدامه في logout
  final g_auth.GoogleSignIn _googleSignIn;

  AuthController(this.ref)
      : _googleSignIn = g_auth.GoogleSignIn(
          scopes: ['email', 'profile'],
          // ✅ إضافة clientId للويب لضمان عدم ظهور شاشة بيضاء
          clientId: kIsWeb ? '990067833708-qlhtm6jcrbh21lthca620f3p8b3va5gv.apps.googleusercontent.com' : null,
          serverClientId: '990067833708-qlhtm6jcrbh21lthca620f3p8b3va5gv.apps.googleusercontent.com',
        ),
        super(const AsyncData(null));

  bool get debugIsMockAdmin => ref.read(isMockAdminProvider);

  Future<void> login(String email, String password) async {
    state = const AsyncLoading();
    try {
      String effectiveEmail = email.toLowerCase().trim();
      
      if (effectiveEmail == "admin") {
        effectiveEmail = "admin@startingpoint.com";
      }

      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: effectiveEmail,
        password: password,
      ).timeout(const Duration(seconds: 15), onTimeout: () {
        throw const AuthException('تأخر الرد، تأكد من اتصال الإنترنت.', code: 'timeout');
      });

      // ───────────────────────────────────────────────────────────────
      // [SECURITY] Device Binding Check 🛡️ (STRICT MODE)
      // ───────────────────────────────────────────────────────────────
      if (response.user != null && !kIsWeb) {
        final String currentDeviceId = await SecurityService.getDeviceId();
        
        final profileRes = await Supabase.instance.client
            .from('profiles')
            .select('device_id, role')
            .eq('id', response.user!.id)
            .maybeSingle();

        if (profileRes != null) {
          final String? storedDeviceId = profileRes['device_id'];
          final String role = profileRes['role'] ?? 'student';

          // 1. التحقق من الحظر النشط
          final now = DateTime.now().toUtc().toIso8601String();
          final banRes = await Supabase.instance.client
              .from('bans')
              .select('reason, expires_at')
              .eq('user_id', response.user!.id)
              .eq('is_active', true)
              .gt('expires_at', now)
              .maybeSingle();

          if (banRes != null) {
            await Supabase.instance.client.auth.signOut();
            throw AuthException(
              'حسابك محظور حالياً. السبب: ${banRes['reason']}. ينتهي الحظر في: ${banRes['expires_at']}',
              code: 'user_banned'
            );
          }

          // 2. التحقق من ربط الجهاز
          if (role == 'student') {
            if (storedDeviceId == null) {
              // أول تسجيل دخول: نربط الجهاز للأبد
              await Supabase.instance.client
                  .from('profiles')
                  .update({'device_id': currentDeviceId})
                  .eq('id', response.user!.id);
            } else if (storedDeviceId != currentDeviceId) {
              // محاولة تسجيل من جهاز مختلف: طرد ومنع
              await Supabase.instance.client.auth.signOut();
              throw const AuthException(
                'عذراً، هذا الحساب مرتبط بجهاز آخر. يرجى التواصل مع الإدارة لفك الارتباط.',
                code: 'device_mismatch'
              );
            }
          }
        }
      }

      state = const AsyncData(null);
    } on AuthException catch (e) {
      debugPrint('Login Error: ${e.message}');
      String errorMsg = e.message;
      
      if (e.message.toLowerCase().contains('email not confirmed')) {
        errorMsg = 'يجب تأكيد بريدك الإلكتروني أولاً.';
      } else if (e.code == 'device_mismatch') {
        errorMsg = e.message;
      } else if (e.message.toLowerCase().contains('invalid login credentials')) {
        errorMsg = 'البريد أو كلمة المرور غير صحيحة.';
      }

      state = AsyncError(errorMsg, StackTrace.current);
    } catch (e) {
      state = AsyncError('حدث خطأ: $e', StackTrace.current);
    }
  }

  // Google Sign‑In (Native flow preferred)
  Future<void> signInWithGoogle() async {
    state = const AsyncLoading();
    try {
      // 1. محاولة تسجيل الدخول عبر واجهة جوجل الأصلية (داخل التطبيق)
      g_auth.GoogleSignInAccount? googleUser = await _googleSignIn.signInSilently();
      googleUser ??= await _googleSignIn.signIn();
      
      if (googleUser == null) {
        state = const AsyncData(null); // المستخدم ألغى العملية
        return;
      }

      final g_auth.GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;
      final String? accessToken = googleAuth.accessToken;

      if (idToken == null || accessToken == null) {
        throw const AuthException('فشل الحصول على رموز الدخول', code: 'missing_token');
      }

      await Supabase.instance.client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      
      state = const AsyncData(null);
    } catch (e) {
      debugPrint('Native Google SignIn failed, attempting fallback: $e');
      // 2. التحويل للمتصفح فقط كخيار أخير إذا فشل الدخول الداخلي
      try {
        await Supabase.instance.client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: kIsWeb ? null : 'io.supabase.onepixel://login-callback',
        );
        state = const AsyncData(null);
      } catch (fallbackError) {
        state = AsyncError('فشل الدخول بجوجل: $fallbackError', StackTrace.current);
      }
    }
  }

  Future<void> signInWithFacebook() async {
    state = const AsyncLoading();
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: kIsWeb ? null : 'io.supabase.onepixel://login-callback',
      ).timeout(const Duration(seconds: 3), onTimeout: () => true);
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(e.toString(), StackTrace.current);
    }
  }

  Future<bool> verifyRegistrationCode(String code) async {
    try {
      final doc = await Supabase.instance.client.from('settings').select().eq('id', 'auth_config').maybeSingle();
      if (doc != null) {
        final List<dynamic> validCodes = doc['registration_codes'] ?? ['START2024'];
        return validCodes.contains(code);
      }
      return code == 'START2024';
    } catch (e) {
      return code == 'START2024';
    }
  }

  Future<void> signUp({
    required String email, 
    required String password, 
    required String name, 
    required String role,
    String? stage,
    String? year,
    String? subject,
  }) async {
    state = const AsyncLoading();
    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
      );
      final user = response.user;
      if (user != null) {
        await Supabase.instance.client.from('profiles').insert({
          'id': user.id,
          'name': name,
          'email': email,
          'role': role,
          'stage': stage,
          'year': year,
          'subject': subject,
          'is_approved': false,
          'is_frozen': false,
          'points': 0,
          'balance': 0.0,
          'enrolled_courses': [],
          'completed_items': [],
        });
      }
      state = const AsyncData(null);
    } on AuthException catch (e) {
      state = AsyncError(e.message, StackTrace.current);
    } catch (e) {
      state = AsyncError(e.toString(), StackTrace.current);
    }
  }

  /// [V2 Architecture] إعادة تعيين كلمة المرور عبر البريد الإلكتروني
  Future<void> resetPassword(String email) async {
    state = const AsyncLoading();
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.trim());
      state = const AsyncData(null);
    } catch (e) {
      state = AsyncError(e.toString(), StackTrace.current);
    }
  }

  Future<void> logout() async {
    state = const AsyncLoading();
    try {
      // 1. محاولة تسجيل الخروج من جوجل (إذا وجد)
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      // 2. تسجيل الخروج من سوبابيز
      await Supabase.instance.client.auth.signOut();
      
      // 3. إنهاء وضع الطوارئ
      ref.read(isMockAdminProvider.notifier).state = false;
      
      // 4. إجبار الملاح (Navigator) على العودة لشاشة الدخول ومسح كل السجل
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      
      state = const AsyncData(null);
    } catch (e) {
      debugPrint("Logout error: $e");
      // في حالة الخطأ، نجبر العودة أيضاً لضمان تجربة مستخدم سليمة
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      ref.read(isMockAdminProvider.notifier).state = false;
      state = const AsyncData(null);
    }
  }

  Future<int> awardEnrollmentReward({required bool isPaid}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 0;

    try {
      final profileRes = await Supabase.instance.client
          .from('profiles')
          .select('points, total_points')
          .eq('id', user.id)
          .single();

      int currentPoints = (profileRes['points'] ?? 0) as int;
      int totalPoints = (profileRes['total_points'] ?? currentPoints) as int;
      final random = Random();
      int pointsToAdd = isPaid ? (random.nextInt(50) + 1) : (random.nextInt(15) + 1);

      await Supabase.instance.client
          .from('profiles')
          .update({
            'points': currentPoints + pointsToAdd,
            'total_points': totalPoints + pointsToAdd,
          })
          .eq('id', user.id);
            
      ref.invalidate(userModelProvider);
      return pointsToAdd;
    } catch (e) {
      debugPrint("Error awarding reward: $e");
      return 0;
    }
  }

  Future<void> enrollInCourse(String courseId, {bool isPaid = false}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      // ✅ [SECURITY] Use Atomic RPC to prevent race conditions and double-points
      final response = await Supabase.instance.client.rpc('safe_enroll_student', params: {
        'p_user_id': user.id,
        'p_course_id': courseId,
        'p_is_paid': isPaid,
      });

      final result = response as Map<String, dynamic>;
      
      if (result['success'] == true) {
        if (result['new_enrollment'] == true) {
          debugPrint('🎁 New Enrollment processed: ${result['points_earned']} points earned.');
          ref.invalidate(userModelProvider); // Refresh UI to unlock lessons
        } else {
          debugPrint('ℹ️ User already enrolled in course $courseId');
        }
      } else {
        debugPrint('❌ Enrollment failed: ${result['message']}');
      }
    } catch (e) {
      debugPrint("Enrollment RPC error: $e");
    }
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
  return AuthController(ref);
});
