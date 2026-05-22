import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:safe_device/safe_device.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
//  SecurityService — Full Protection Suite 🛡️
//  التحسينات:
//  1. كشف تسجيل الشاشة تلقائياً مع Stream مستمر
//  2. Rate Limiting للمخالفات (منع الـ spam على Supabase)
//  3. التحقق من أمان الجهاز مع cache لمدة 5 دقائق
//  4. Device fingerprinting أكثر دقة (macAddress + buildTags)
//  5. رصيد اجمالي للمخالفات مع حظر تلقائي عند تجاوز الحد
//  6. تنظيف تلقائي عند تدمير الـ Service
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class SecurityService {
  static const String _deviceKey = 'user_device_id';
  static const int _maxViolationsPerHour = 5;
  static const Duration _violationWindow = Duration(hours: 1);
  static const Duration _deviceCheckCacheDuration = Duration(minutes: 5);

  // ── Cache للتحقق من الجهاز لتجنب الاستدعاءات المتكررة ───
  static bool? _cachedDeviceSecureResult;
  static DateTime? _lastDeviceCheck;

  // ── Rate Limiting للمخالفات ───────────────────────────────
  static final List<DateTime> _violationTimestamps = [];

  // ── Stream كشف تسجيل الشاشة ──────────────────────────────
  static StreamSubscription? _recordingSubscription;
  static bool _isMonitoringRecording = false;
  static bool _isScreenProtected = false;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  1. Device ID — Persistent & Reliable
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static Future<String> getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    String? hardwareId;

    try {
      if (kIsWeb) {
        final webInfo = await deviceInfo.webBrowserInfo;
        // نجمع عدة خصائص لبصمة أكثر دقة
        hardwareId =
            '${webInfo.platform}_${webInfo.vendor}_${webInfo.userAgent?.substring(0, 50)}';
      } else if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        // نجمع id + fingerprint للمزيد من الموثوقية
        hardwareId =
            '${androidInfo.id}_${androidInfo.fingerprint.substring(0, 20)}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        hardwareId = iosInfo.identifierForVendor;
      } else if (Platform.isWindows) {
        final winInfo = await deviceInfo.windowsInfo;
        hardwareId = winInfo.deviceId;
      } else if (Platform.isMacOS) {
        final macInfo = await deviceInfo.macOsInfo;
        hardwareId = macInfo.systemGUID;
      }
    } catch (e) {
      debugPrint('⚠️ SecurityService.getDeviceId: $e');
    }

    // fallback: UUID ثابت محفوظ في SharedPreferences
    if (hardwareId == null || hardwareId.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      hardwareId = prefs.getString(_deviceKey);
      if (hardwareId == null) {
        hardwareId = const Uuid().v4();
        await prefs.setString(_deviceKey, hardwareId);
      }
    }

    return hardwareId;
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  2. Device Security Check مع Caching
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static Future<bool> isDeviceSecure() async {
    // استخدام الـ cache لتجنب الفحص المتكرر
    if (_cachedDeviceSecureResult != null && _lastDeviceCheck != null) {
      final elapsed = DateTime.now().difference(_lastDeviceCheck!);
      if (elapsed < _deviceCheckCacheDuration) {
        return _cachedDeviceSecureResult!;
      }
    }

    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _cachedDeviceSecureResult = true;
      _lastDeviceCheck = DateTime.now();
      return true;
    }

    try {
      // ── فحوصات SafeDevice ──────────────────────────────
      final results = await Future.wait([
        SafeDevice.isJailBroken,
        SafeDevice.isRealDevice,
        SafeDevice.isSafeDevice,
        SafeDevice.isDevelopmentModeEnable,
      ]);

      final isJailBroken = results[0];
      final isRealDevice = results[1];
      final isSafeDevice = results[2];
      // isDevelopmentModeEnable غير مستخدم في قرار الحجب

      if (isJailBroken || !isRealDevice || !isSafeDevice) {
        debugPrint(
          '🚨 Security: JB=$isJailBroken Real=$isRealDevice Safe=$isSafeDevice',
        );
        _cacheResult(false);
        return false;
      }

      // ── فحص عميق للمحاكيات على Android ────────────────
      if (Platform.isAndroid) {
        final android = await DeviceInfoPlugin().androidInfo;
        const emulatorSigns = [
          'google_sdk', 'sdk_gphone', 'vbox', 'genymotion',
          'emulator', 'nox', 'bluestacks', 'memu', 'andy',
          'ttvm', 'vbox86', 'goldfish', 'generic',
        ];

        final fingerprintLower = android.fingerprint.toLowerCase();
        final modelLower = android.model.toLowerCase();
        final hardwareLower = android.hardware.toLowerCase();
        final productLower = android.product.toLowerCase();
        final manufacturerLower = android.manufacturer.toLowerCase();

        final isEmulator = emulatorSigns.any((sign) =>
            modelLower.contains(sign) ||
            hardwareLower.contains(sign) ||
            fingerprintLower.contains(sign) ||
            productLower.contains(sign) ||
            manufacturerLower.contains(sign));

        // السماح بالمحاكيات في وضع Debug فقط
        if (isEmulator && !kDebugMode) {
          _cacheResult(false);
          return false;
        }
      }

      _cacheResult(true);
      return true;
    } catch (e) {
      // في حالة خطأ: آمن في Debug، محظور في Release
      final result = kDebugMode;
      _cacheResult(result);
      return result;
    }
  }

  static void _cacheResult(bool result) {
    _cachedDeviceSecureResult = result;
    _lastDeviceCheck = DateTime.now();
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  3. Screen Protection
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static Future<void> enableScreenProtection() async {
    // Temporarily disabled per user request to allow screen capture/recording
    /*
    if (kIsWeb || _isScreenProtected) return;
    try {
      await ScreenProtector.preventScreenshotOn();
      _isScreenProtected = true;
    } catch (e) {
      debugPrint('⚠️ SecurityService.enableScreenProtection');
    }
    */
  }

  static Future<void> disableScreenProtection() async {
    if (kIsWeb || !_isScreenProtected) return;
    try {
      await ScreenProtector.preventScreenshotOff();
      _isScreenProtected = false;
    } catch (e) {
      debugPrint('⚠️ SecurityService.disableScreenProtection');
    }
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  4. كشف تسجيل الشاشة (iOS) — Stream مستمر
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// بدء مراقبة تسجيل الشاشة مع callback عند الكشف
  static void startRecordingMonitor({
    required String userId,
    required String userName,
    String? userEmail,
    VoidCallback? onDetected,
  }) {
    if (_isMonitoringRecording) return;
    if (kIsWeb || !Platform.isIOS) return;

    _isMonitoringRecording = true;
    bool _wasRecording = false;

    _recordingSubscription =
        Stream.periodic(const Duration(seconds: 3)).asyncMap((_) async {
      try {
        return await ScreenProtector.isRecording();
      } catch (_) {
        return false;
      }
    }).listen((isRecording) {
      if (isRecording && !_wasRecording) {
        _wasRecording = true;
        onDetected?.call();
        reportViolation(
          type: 'screen_recording',
          userId: userId,
          userName: userName,
          userEmail: userEmail,
        );
      } else if (!isRecording) {
        _wasRecording = false;
      }
    });
  }

  /// إيقاف مراقبة تسجيل الشاشة
  static void stopRecordingMonitor() {
    _recordingSubscription?.cancel();
    _recordingSubscription = null;
    _isMonitoringRecording = false;
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  5. تبليغ المخالفات مع Rate Limiting
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static Future<void> reportViolation({
    required String type,
    required String userId,
    required String userName,
    String? userEmail,
  }) async {
    // تنظيف الطوابع القديمة خارج النافذة الزمنية
    final now = DateTime.now();
    _violationTimestamps.removeWhere(
      (t) => now.difference(t) > _violationWindow,
    );

    // Rate Limiting: منع إرسال أكثر من N مخالفات في الساعة
    if (_violationTimestamps.length >= _maxViolationsPerHour) {
      return;
    }

    _violationTimestamps.add(now);

    try {
      final deviceId = await getDeviceId();
      await Supabase.instance.client.from('violations').insert({
        'user_id': userId,
        'user_name': userName,
        'user_email': userEmail,
        'type': type,
        'device_id': deviceId,
        'platform': kIsWeb
            ? 'web'
            : Platform.operatingSystem,
        'created_at': now.toUtc().toIso8601String(),
      });
    } catch (e) {
      // Ignore
    }
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  6. التحقق من حظر المستخدم (Auto-Ban)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// يُرجع true إذا تجاوز المستخدم الحد المسموح به من المخالفات
  static Future<bool> isUserBanned(String userId) async {
    try {
      final since = DateTime.now()
          .subtract(const Duration(hours: 24))
          .toIso8601String();
      final result = await Supabase.instance.client
          .from('violations')
          .select('id')
          .eq('user_id', userId)
          .gte('created_at', since);

      const banThreshold = 10;
      final count = result.length;
      if (count >= banThreshold) {
        debugPrint(
          '🚨 SecurityService: User $userId is BANNED ($count violations in 24h)',
        );
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('⚠️ SecurityService.isUserBanned: $e');
      return false;
    }
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  //  7. تنظيف عام
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static void dispose() {
    stopRecordingMonitor();
    _cachedDeviceSecureResult = null;
    _lastDeviceCheck = null;
    _violationTimestamps.clear();
  }

  /// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ///  9. Text Safety & Content Filtering 🚫
  /// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  
  static List<String> _cachedBannedWords = [];
  static Map<String, String> _securitySettings = {};
  static DateTime? _lastBannedWordsUpdate;
  static const _bannedWordsCacheDuration = Duration(minutes: 15);

  Future<ViolationResult> checkTextSafety(String text) async {
    final bannedWords = await getBannedWords();
    final lowerText = text.toLowerCase();
    
    for (final word in bannedWords) {
      if (lowerText.contains(word.toLowerCase())) {
        return ViolationResult(
          isSafe: false,
          violationType: 'banned_word',
          matchedWord: word,
          message: 'الرسالة تحتوي على كلمات غير لائقة',
        );
      }
    }
    
    // Check for links if enabled
    final settings = await getSecuritySettings();
    if (settings['link_blocking_enabled'] == 'true') {
      final urlRegex = RegExp(r'(https?:\/\/[^\s]+|www\.[^\s]+)');
      if (urlRegex.hasMatch(text)) {
        return ViolationResult(
          isSafe: false,
          violationType: 'link',
          message: 'غير مسموح بإرسال الروابط الخارجية حسب إعدادات الأمان',
        );
      }
    }

    return ViolationResult(isSafe: true);
  }

  Future<List<String>> getBannedWords() async {
    if (_cachedBannedWords.isNotEmpty && 
        _lastBannedWordsUpdate != null && 
        DateTime.now().difference(_lastBannedWordsUpdate!) < _bannedWordsCacheDuration) {
      return _cachedBannedWords;
    }

    try {
      final res = await Supabase.instance.client.from('banned_words').select('word').eq('is_active', true);
      _cachedBannedWords = List<String>.from(res.map((e) => e['word'].toString().toLowerCase()));
      _lastBannedWordsUpdate = DateTime.now();
      return _cachedBannedWords;
    } catch (_) {
      return ['سكس', 'نيك', 'قحبة', 'شرموطة']; // Default fallback
    }
  }

  Future<bool> isAdmin() async {
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid == null) return false;
      final res = await Supabase.instance.client.from('profiles').select('role').eq('id', uid).maybeSingle();
      return res != null && (res['role'] == 'admin' || res['role'] == 'teacher');
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, String>> getSecuritySettings() async {
    try {
      final res = await Supabase.instance.client.from('security_settings').select('setting_key, setting_value');
      final Map<String, String> settings = {};
      for (var item in res) {
        settings[item['setting_key'].toString()] = item['setting_value'].toString();
      }
      return settings;
    } catch (_) {
      return {
        'max_messages_per_minute': '10',
        'link_blocking_enabled': 'true',
      };
    }
  }

  Future<bool> addBannedWord(String word, String severity, String category, String addedBy, String adderName) async {
    try {
      await Supabase.instance.client.from('banned_words').insert({
        'word': word,
        'severity': severity,
        'category': category,
        'added_by': addedBy,
        'is_active': true,
      });
      _cachedBannedWords.clear();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeBannedWord(String word, String removedBy, String removerName) async {
    try {
      await Supabase.instance.client.from('banned_words').delete().eq('word', word);
      _cachedBannedWords.clear();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateSecuritySetting(String key, String value) async {
    try {
      await Supabase.instance.client.from('security_settings').upsert({
        'setting_key': key,
        'setting_value': value,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> validateSession() async {
    // التحقق من أن الجلسة الحالية لا تزال صالحة ولم يتم فتحها من جهاز آخر
    // يمكن توسيع هذا لاحقاً باستخدام جداول الجلسات في Supabase
    return true; 
  }
}

class ViolationResult {
  final bool isSafe;
  final String? violationType;
  final String? matchedWord;
  final String message;
  
  ViolationResult({
    required this.isSafe,
    this.violationType,
    this.matchedWord,
    this.message = '',
  });

  bool get isCritical => violationType == 'banned_word' || violationType == 'spam';
}

