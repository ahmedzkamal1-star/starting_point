import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

class BackupService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<String> createBackup() async {
    try {
      // 1. جلب كافة البيانات الهامة
      final profiles = await _supabase.from('profiles').select();
      final courses = await _supabase.from('courses').select();
      final lessons = await _supabase.from('lessons').select();
      final chatGroups = await _supabase.from('chat_groups').select();
      
      // 2. تجميع البيانات في هيكل واحد
      final backupData = {
        'version': '1.0',
        'timestamp': DateTime.now().toIso8601String(),
        'profiles': profiles,
        'courses': courses,
        'lessons': lessons,
        'chat_groups': chatGroups,
      };

      // 3. تحويل الكائن إلى نص JSON
      return jsonEncode(backupData);
    } catch (e) {
      throw 'فشل إنشاء النسخة الاحتياطية: $e';
    }
  }

  Future<void> restoreBackup() async {
    // هذه الوظيفة تتطلب حذراً شديداً وعمليات Delete/Insert متتالية
    // سنتركها كإجراء يدوي حالياً لضمان عدم ضياع البيانات
    await Future.delayed(const Duration(seconds: 1));
  }
}

