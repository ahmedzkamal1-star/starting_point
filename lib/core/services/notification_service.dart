import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final _supabase = Supabase.instance.client;

  static Future<void> initialize() async {
    if (Platform.isWindows) return; // تخطي الإعدادات المعقدة حالياً للويندوز
    
    // 1. تهيئة الإشعارات المحلية
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await _notificationsPlugin.initialize(initializationSettings);

    // 2. طلب إذن الإشعارات (لـ Android 13+)
    await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2.1 الاشتراك في المواضيع العامة لضمان وصول الإشعارات الجماعية
    await _fcm.subscribeToTopic('global');
    await _fcm.subscribeToTopic('announcements');

    // 3. الاستماع للإشعارات في الخلفية
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 4. الاستماع للإشعارات والتطبيق مفتوح (Foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        showInstantNotification(
          title: message.notification!.title ?? '',
          body: message.notification!.body ?? '',
        );
      }
    });
  }

  /// الحصول على الـ Token وتخزينه في سوبابيس
  static Future<void> updateFcmToken(String userId) async {
    try {
      String? token = await _fcm.getToken();
      if (token != null) {
        await _supabase.from('profiles').update({
          'fcm_token': token,
        }).eq('id', userId);
        debugPrint('🚀 FCM Token Updated: $token');
      }
    } catch (e) {
      debugPrint('❌ Error updating FCM Token: $e');
    }
  }

  /// الاستماع للإشعارات اللحظية من سوبابيس (للأخبار السريعة داخل التطبيق)
  static void listenToNotifications(String userId) {
    // الاستماع للإشعارات الخاصة بالطالب + الإشعارات العامة (user_id is null)
    _supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((List<Map<String, dynamic>> data) {
          if (data.isNotEmpty) {
            // فلترة البيانات برمجياً لضمان الخصوصية (تنبيهات المستخدم + التنبيهات العامة)
            final relevantNotifications = data.where((n) => 
              n['user_id'] == userId || n['user_id'] == null
            ).toList();

            if (relevantNotifications.isNotEmpty) {
              final latest = relevantNotifications.first;
              final createdAt = DateTime.parse(latest['created_at']);
              
              if (DateTime.now().difference(createdAt).inSeconds < 5) {
                showInstantNotification(
                  title: latest['title'] ?? 'تنبيه جديد',
                  body: latest['body'] ?? '',
                );
              }
            }
          }
        });
    
    // تحديث التوكن عند بدء الاستماع
    updateFcmToken(userId);
  }

  static Future<void> showInstantNotification({required String title, required String body}) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'one_pixel_channel',
      'One Pixel Notifications',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _notificationsPlugin.show(
      DateTime.now().millisecond,
      title,
      body,
      platformChannelSpecifics,
    );
  }

  /// إرسال إشعار (يخزن في سوبابيس)
  static Future<void> sendNotification({
    required String userId,
    required String title,
    required String body,
    String? type,
  }) async {
    await _supabase.from('notifications').insert({
      'user_id': userId,
      'title': title,
      'body': body,
      'type': type,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// الاشتراك في إشعارات كورس معين (تلقائي مع التسجيل)
  static Future<void> subscribeToCourse(String userId, String courseId) async {
    try {
      // ✅ [SECURITY] لم نعد بحاجة لجدول خارجي، التسجيل في الكورس كافٍ
      // نقوم فقط بتحديث التوكن للتأكد من وصول الإشعارات
      await updateFcmToken(userId);
    } catch (e) {
      debugPrint('❌ Error in subscribeToCourse: $e');
    }
  }

  /// إلغاء الاشتراك في إشعارات كورس معين
  static Future<void> unsubscribeFromCourse(String userId, String courseId) async {
    // يمكن هنا إضافة منطق لمنع وصول إشعارات كورس معين حتى لو الطالب مشترك فيه (إختياري)
    debugPrint('Unsubscribe from $courseId requested for $userId');
  }

  /// التحقق مما إذا كان المستخدم مشتركاً في كورس معين (بناءً على التسجيل)
  static Future<bool> isSubscribedToCourse(String userId, String courseId) async {
    try {
      final res = await _supabase
          .from('profiles')
          .select('enrolled_courses')
          .eq('id', userId)
          .maybeSingle();
      
      if (res != null && res['enrolled_courses'] != null) {
        final List courses = res['enrolled_courses'] as List;
        return courses.contains(courseId);
      }
      return false;
    } catch (e) {
      debugPrint('❌ Error checking subscription: $e');
      return false;
    }
  }
}

/// معالج الإشعارات في الخلفية
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // هذا الكود يعمل عندما يكون التطبيق مغلقاً
  debugPrint("Handling a background message: ${message.messageId}");
}
