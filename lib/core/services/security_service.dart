import 'package:safe_device/safe_device.dart';
import 'package:flutter/foundation.dart';

class SecurityService {
  /// التحقق من أمان الجهاز
  /// يعود بـ true إذا كان الجهاز "آمن" (ليس روت، ليس محاكي، ليس بيئة غير موثوقة)
  static Future<bool> isDeviceSecure() async {
    // تخطي الفحص في وضع التطوير (Debug Mode) أو على الويب لتسهيل العمل الحالي
    if (kDebugMode || kIsWeb) return true;

    try {
      bool isJailBroken = await SafeDevice.isJailBroken;
      bool isRealDevice = await SafeDevice.isRealDevice;
      bool isSafeDevice = await SafeDevice.isSafeDevice;
      bool isDevMode = await SafeDevice.isDevelopmentModeEnable;

      if (isJailBroken || !isRealDevice || !isSafeDevice || isDevMode) {
        return false;
      }
      return true;
    } catch (e) {
      // في حالة حدوث خطأ غير متوقع، نفترض الأمان لتجنب قفل التطبيق عن طريق الخطأ
      return true;
    }
  }
}
