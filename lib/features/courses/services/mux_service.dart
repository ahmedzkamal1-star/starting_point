/// خدمة Mux للتعامل مع روابط الفيديوهات المحمية
///
/// يوفر Mux روابط بث فيديو بتقنية HLS (متوافق مع جودات مختلفة حسب سرعة النت)
/// ونظام DRM لحماية المحتوى من تسجيل الشاشة والتحميل.
class MuxService {
  /// مفتاح API الخاص بك في Mux (يتم وضعه في بيئة آمنة لاحقاً)
  static const String _muxTokenId = 'YOUR_MUX_TOKEN_ID';
  static const String _muxTokenSecret = 'YOUR_MUX_TOKEN_SECRET';

  /// تحويل Playback ID إلى رابط بث HLS
  /// مثال: إذا كان الـ playbackId هو "abcd1234"
  /// فالرابط الناتج: https://stream.mux.com/abcd1234.m3u8
  static String getStreamUrl(String playbackId) {
    return 'https://stream.mux.com/$playbackId.m3u8';
  }

  /// صورة مصغرة تلقائية من Mux (Thumbnail)
  static String getThumbnailUrl(String playbackId, {int width = 640, int height = 360}) {
    return 'https://image.mux.com/$playbackId/thumbnail.png?width=$width&height=$height';
  }

  /// رابط صورة GIF متحركة للمعاينة السريعة
  static String getAnimatedGifUrl(String playbackId) {
    return 'https://image.mux.com/$playbackId/animated.gif?width=320';
  }

  /// قائمة فيديوهات تجريبية (Demo) من Mux للاختبار
  /// هذه فيديوهات حقيقية مجانية يوفرها Mux كعينات
  static List<Map<String, String>> getDemoVideos() {
    return [
      {
        'title': 'الدرس 1: مقدمة في الفيزياء الحديثة',
        'playbackId': 'qxb01i6T202018GFS02pLpI29LqyPk4AKGaYL00GqvrS7gw', // فيديو تجريبي من Mux
        'duration': '12:30',
      },
      {
        'title': 'الدرس 2: قوانين نيوتن للحركة',
        'playbackId': 'VZtzUzGRv02OVSgzJ6IXkz00fqCurci02pJCELLBp00RNFU', // فيديو تجريبي آخر
        'duration': '18:45',
      },
      {
        'title': 'الدرس 3: الطاقة الحركية والكامنة',
        'playbackId': 'qxb01i6T202018GFS02pLpI29LqyPk4AKGaYL00GqvrS7gw',
        'duration': '15:00',
      },
    ];
  }
}
