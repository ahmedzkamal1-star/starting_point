class ProfanityFilter {
  // قائمة أولية ببعض الكلمات غير اللائقة (يمكن التوسع فيها)
  static final List<String> _badWords = [
    // العربية
    'حمار', 'كلب', 'يا غبي', 'حقير', 'تفه', 'زق', 'لعنة', 'متخلف', 'جزمة', 'يا وسخ',
    'يا قذر', 'كسمك', 'شرموط', 'عرص', 'خول', 'منيوك', 'كس اختك', 'ابن الكلب', 'يا واطي',
    'يا سافل', 'يا منحط', 'قليل الادب', 'متناك', 'لبوة', 'لبوه', 'شرموطه', 'قحبة', 'قحبه',
    'طيز', 'فلقة', 'كس', 'بيض', 'بضان', 'عرص', 'معرص', 'داشر', 'سرسجي',
    'هبيلة', 'هبيله', 'اهبل', 'لوطي', 'شاذ', 'قواد', 'ديوث', 'عرصة', 'فاجرة', 'داشرة',
    'تبا لك', 'تباً', 'غور', 'اخرس', 'انطم', 'يا نذل', 'يا حقير',
    
    // English
    'fuck', 'shit', 'asshole', 'bitch', 'bastard', 'cunt', 'dick', 'pussy', 'slut', 'faggot',
    'dumbass', 'idiot', 'stupid', 'piss', 'hell', 'damn', 'wtf', 'motherfucker', 'cocksucker',
    'dickhead', 'twat', 'wanker', 'prick', 'bollocks', 'scum', 'whore', 'arsehole', 'bastards',
    'bollox', 'bloody', 'bugger', 'pissed', 'tit', 'tosser', 'jerk'
  ];

  /// دالة لفحص الرسالة وتنقيتها
  static String filterMessage(String text) {
    String filteredText = text;
    
    for (String word in _badWords) {
      // استخدام Regex لاستبدال الكلمة بعيداً عن تداخل الحروف
      final regExp = RegExp(word, caseSensitive: false);
      if (regExp.hasMatch(filteredText)) {
        filteredText = filteredText.replaceAll(regExp, '*' * word.length);
      }
    }
    
    return filteredText;
  }

  /// دالة للتأكد هل تحتوي الرسالة على ألفاظ سيئة أم لا (للمنع)
  static bool hasBadWords(String text) {
    for (String word in _badWords) {
      if (text.contains(word)) return true;
    }
    return false;
  }
}
