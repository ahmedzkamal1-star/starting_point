import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ═══════════════════════════════════════════════════════════════
// 1️⃣ INPUT VALIDATION & SANITIZATION
// ═══════════════════════════════════════════════════════════════

class InputValidator {
  static ValidationResult validateMessage(String text) {
    if (text.isEmpty) {
      return ValidationResult(isValid: false, errorMessage: 'الرسالة لا يمكن أن تكون فارغة');
    }
    if (text.length > 5000) {
      return ValidationResult(isValid: false, errorMessage: 'الرسالة طويلة جداً (الحد الأقصى 5000 حرف)');
    }
    if (text.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      return ValidationResult(isValid: false, errorMessage: 'الرسالة تحتوي على أحرف غير صحيحة');
    }
    if (!_isSafeContent(text)) {
      return ValidationResult(isValid: false, errorMessage: 'الرسالة تحتوي على محتوى غير آمن');
    }
    return ValidationResult(isValid: true);
  }

  static ValidationResult validateGroupName(String name) {
    if (name.isEmpty) return ValidationResult(isValid: false, errorMessage: 'اسم المجموعة مطلوب');
    if (name.length < 3) return ValidationResult(isValid: false, errorMessage: 'اسم المجموعة يجب أن يكون 3 أحرف على الأقل');
    if (name.length > 100) return ValidationResult(isValid: false, errorMessage: 'اسم المجموعة طويل جداً (الحد الأقصى 100 حرف)');
    return ValidationResult(isValid: true);
  }

  static ValidationResult validateEmail(String email) {
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(email)) return ValidationResult(isValid: false, errorMessage: 'بريد إلكتروني غير صحيح');
    return ValidationResult(isValid: true);
  }

  static ValidationResult validatePassword(String password) {
    if (password.length < 8) return ValidationResult(isValid: false, errorMessage: 'كلمة المرور يجب أن تكون 8 أحرف على الأقل');
    if (!password.contains(RegExp(r'[A-Z]'))) return ValidationResult(isValid: false, errorMessage: 'كلمة المرور يجب أن تحتوي على حرف كبير');
    if (!password.contains(RegExp(r'[0-9]'))) return ValidationResult(isValid: false, errorMessage: 'كلمة المرور يجب أن تحتوي على رقم');
    return ValidationResult(isValid: true);
  }

  static bool _isSafeContent(String text) {
    const dangerousPatterns = [r'javascript:', r'on\w+\s*=', r'<iframe', r'<script', r'<embed', r'eval\s*\('];
    for (final pattern in dangerousPatterns) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(text)) return false;
    }
    return true;
  }
}

class ValidationResult {
  final bool isValid;
  final String? errorMessage;
  ValidationResult({required this.isValid, this.errorMessage});
}

// ═══════════════════════════════════════════════════════════════
// 2️⃣ INPUT SANITIZATION
// ═══════════════════════════════════════════════════════════════

class InputSanitizer {
  static String sanitize(String input) {
    var sanitized = input.replaceAll(RegExp(r'<script\b[^>]*>([\s\S]*?)<\/script>', caseSensitive: false), '');
    sanitized = sanitized.replaceAll(RegExp(r'<[^>]*>'), '');
    sanitized = sanitized.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '');
    sanitized = sanitized.replaceAll(RegExp(r'\s+'), ' ').trim();
    sanitized = sanitized.replaceAll(RegExp(r'[^\w\s\-\.@\u0600-\u06FF!?،؛]'), '');
    return sanitized;
  }

  static List<String> extractUrls(String text) {
    final urlRegex = RegExp(r'https?://[^\s]+', caseSensitive: false);
    return urlRegex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  static bool isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.isAbsolute;
    } catch (e) {
      return false;
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// 3️⃣ ERROR HANDLING
// ═══════════════════════════════════════════════════════════════

class ErrorHandler {
  static String getUserFriendlyMessage(dynamic error) {
    if (error is PostgrestException) {
      switch (error.code) {
        case '23505': return 'هذا العنصر موجود بالفعل';
        case '23503': return 'خطأ في الارتباط بالبيانات';
        case '42P01': return 'الجدول غير موجود';
        default: return 'خطأ في قاعدة البيانات';
      }
    }
    if (error is AuthException) {
      switch (error.statusCode) {
        case '400': return 'بيانات غير صحيحة';
        case '401': return 'غير مصرح لك بهذه العملية';
        case '403': return 'ممنوع الوصول';
        case '404': return 'المستخدم غير موجود';
        default: return 'خطأ في المصادقة';
      }
    }
    if (error.toString().contains('Network')) return 'خطأ في الاتصال بالإنترنت';
    if (error.toString().contains('Timeout')) return 'انتهت مهلة الاتصال';
    return 'حدث خطأ غير متوقع. يرجى المحاولة لاحقاً';
  }

  static void logError(String source, dynamic error, StackTrace stackTrace) {
    debugPrint('═══════════════════════════════════════');
    debugPrint('❌ ERROR in $source');
    debugPrint('Message: $error');
    debugPrint('StackTrace: $stackTrace');
    debugPrint('═══════════════════════════════════════');
  }
}

// ═══════════════════════════════════════════════════════════════
// 4️⃣ RETRY LOGIC & UTILITIES
// ═══════════════════════════════════════════════════════════════

class RetryHelper {
  static Future<T> retry<T>({
    required Future<T> Function() operation,
    int maxAttempts = 3,
    Duration delay = const Duration(milliseconds: 500),
    bool Function(dynamic error)? shouldRetry,
  }) async {
    int attempt = 0;
    while (attempt < maxAttempts) {
      try {
        return await operation();
      } catch (e) {
        attempt++;
        if (shouldRetry != null && !shouldRetry(e)) rethrow;
        if (attempt >= maxAttempts) rethrow;
        await Future.delayed(delay * attempt);
      }
    }
    throw Exception('Failed after $maxAttempts attempts');
  }
}

class CacheManager<T> {
  final Map<String, CacheEntry<T>> _cache = {};
  final Duration defaultTTL;
  CacheManager({this.defaultTTL = const Duration(hours: 1)});

  void set(String key, T value, {Duration? ttl}) {
    _cache[key] = CacheEntry<T>(value: value, expiresAt: DateTime.now().add(ttl ?? defaultTTL));
  }

  T? get(String key) {
    final entry = _cache[key];
    if (entry == null) return null;
    if (DateTime.now().isAfter(entry.expiresAt)) {
      _cache.remove(key);
      return null;
    }
    return entry.value;
  }

  void remove(String key) => _cache.remove(key);
  void clear() => _cache.clear();
}

class CacheEntry<T> {
  final T value;
  final DateTime expiresAt;
  CacheEntry({required this.value, required this.expiresAt});
}

class PaginationManager {
  int pageSize = 30;
  int currentPage = 0;
  int totalItems = 0;
  bool hasMore = true;

  int get offset => currentPage * pageSize;
  bool get isFirstPage => currentPage == 0;

  void nextPage() { if (hasMore) currentPage++; }
  void reset() { currentPage = 0; totalItems = 0; hasMore = true; }
  void updateTotalItems(int count) {
    totalItems = count;
    hasMore = totalItems > (currentPage + 1) * pageSize;
  }
}

class NetworkStatusChecker {
  static Future<bool> isConnected() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

// ═══════════════════════════════════════════════════════════════
// 5️⃣ EXTENSIONS
// ═══════════════════════════════════════════════════════════════

extension StringExtensions on String {
  String truncate(int maxLength, {String suffix = '...'}) => length <= maxLength ? this : '${substring(0, maxLength - suffix.length)}$suffix';
  bool get isNumeric => double.tryParse(this) != null;
  String get cleaned => trim().replaceAll(RegExp(r'\s+'), ' ');
  int get wordCount => cleaned.split(' ').length;
  String get toPascalCase => cleaned.split(' ').map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}').join();
}

extension DateTimeExtensions on DateTime {
  String get timeAgo {
    final diff = DateTime.now().difference(this);
    if (diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    return 'منذ ${diff.inDays} يوم';
  }

  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  String get friendlyFormat {
    if (isToday) return 'اليوم ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    return '$day/$month/$year';
  }
}

class AppConstants {
  static const int maxMessageLength = 5000;
  static const Duration defaultTimeout = Duration(seconds: 30);
}
