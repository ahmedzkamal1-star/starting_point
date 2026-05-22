import 'dart:ui';
import 'package:window_manager/window_manager.dart';

class DesktopWindowManager {
  static Future<void> init() async {
    await windowManager.ensureInitialized();
    
    windowManager.waitUntilReadyToShow().then((_) async {
      // إعدادات النافذة الافتراضية للبرنامج
      await windowManager.setSize(const Size(1200, 800));
      await windowManager.setMinimumSize(const Size(900, 700));
      await windowManager.center();
      await windowManager.setTitle('One Pixel - منصة ون بكسل');
      
      // ✅ تفعيل حماية المحتوى: منع تصوير الشاشة وتسجيل الفيديو على الويندوز
      // await windowManager.setPreventScreenShot(true);
      
      await windowManager.show();
    });
  }
  
  static Future<void> toggleFullScreen() async {
    final isFullScreen = await windowManager.isFullScreen();
    if (isFullScreen) {
      await windowManager.restore();
    } else {
      await windowManager.setFullScreen(true);
    }
  }
  
  static Future<void> minimize() async => await windowManager.minimize();
  static Future<void> maximize() async => await windowManager.maximize();
  static Future<void> close() async => await windowManager.close();
}
