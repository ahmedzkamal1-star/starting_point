class ProfanityUtils {
  static final List<String> _restrictedWords = [
    // --- انتحال الشخصية (Impersonation) ---
    'admin', 'administrator', 'support', 'owner', 'manager', 'mod', 'moderator',
    'أدمن', 'مدير', 'إدارة', 'دعم', 'فني', 'كنترول', 'مساعد', 'مسؤول', 'المنصة',

    // --- كلمات بذيئة عربية (العامة ومختلف اللهجات) ---
    'كلب', 'حيوان', 'حمار', 'غبي', 'متخلف', 'زفت', 'قذر', 'وسخ',
    'عرص', 'خويل', 'شرموط', 'متناك', 'لبوة', 'خول', 'منيك', 'قحبة', 'ديوث',
    'كس', 'زب', 'طيز', 'فشخ', 'نيك', 'احا', 'أحا', 'امك', 'أمك', 'اختك', 'أختك',
    'سافل', 'حقير', 'منحط', 'تفو', 'خرا', 'خرة',

    // --- Common English Profanity ---
    'fuck', 'shit', 'ass', 'bitch', 'bastard', 'cunt', 'dick', 'pussy', 'slut',
    'whore', 'faggot', 'nigger', 'retard', 'idiot', 'stupid', 'dumb', 'loser',
    'sex', 'porn', 'gay', 'lesbian', 'cock', 'boobs', 'penis', 'vagina',
  ];

  static bool hasProfanity(String text) {
    if (text.isEmpty) return false;
    final cleanText = text.toLowerCase().trim();
    
    // فحص الكلمات بشكل دقيق
    // نستخدم RegExp للتأكد من أن الكلمة موجودة ككلمة مستقلة أو جزء من كلمة
    for (var word in _restrictedWords) {
      if (cleanText.contains(word.toLowerCase())) {
        return true;
      }
    }
    return false;
  }
  
  static String get warningMessage => 'عذراً، هذا الاسم يحتوي على كلمات غير مسموح بها حفاظاً على خصوصية واحترام المنصة ⚠️';
}
