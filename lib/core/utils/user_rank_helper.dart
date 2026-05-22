import 'package:flutter/material.dart';

/// [جديد] كلاس خاص بالرتبة لضمان أمان الأنواع (Type Safety) بدلاً من Map
class RankData {
  final String title;
  final Color color;
  final IconData icon;
  final String nickname;
  final int minPoints;

  const RankData({
    required this.title,
    required this.color,
    required this.icon,
    required this.nickname,
    required this.minPoints,
  });
}

class UserRankHelper {
  // تعريف الرتب مسبقاً لسهولة التعديل
  static const List<RankData> _ranks = [
    RankData(title: 'خبير دايموند 💎', color: Color(0xFF22D3EE), icon: Icons.diamond_rounded, nickname: 'الأسطورة', minPoints: 5000),
    RankData(title: 'محترف بلاتينيوم 💠', color: Color(0xFFE2E8F0), icon: Icons.auto_fix_high, nickname: 'المحترف', minPoints: 3000),
    RankData(title: 'متميز ذهبي 🥇', color: Color(0xFFFBBF24), icon: Icons.emoji_events_rounded, nickname: 'المتميز', minPoints: 1500),
    RankData(title: 'مجتهد فضي 🥈', color: Color(0xFF94A3B8), icon: Icons.stars_rounded, nickname: 'المجتهد', minPoints: 500),
    RankData(title: 'طالب مبتدئ 🥉', color: Color(0xFFFB923C), icon: Icons.military_tech_rounded, nickname: 'المبتدئ', minPoints: 0),
  ];

  /// جلب بيانات الرتبة بناءً على النقاط
  static RankData getRankData(int points) {
    // نبحث عن أول رتبة نقاطها أقل من أو تساوي نقاط المستخدم (الرتب مرتبة تنازلياً)
    return _ranks.firstWhere((rank) => points >= rank.minPoints, orElse: () => _ranks.last);
  }

  /// جلب الاسم منسقاً مع الرتبة
  static String getFormattedNameWithRank(String name, int points) {
    final rank = getRankData(points);
    return '${rank.nickname} / $name';
  }

  /// [جديد] حساب النقاط المتبقية للوصول للرتبة التالية
  static int? getPointsToNextRank(int points) {
    for (int i = _ranks.length - 1; i >= 0; i--) {
      if (points < _ranks[i].minPoints) {
        return _ranks[i].minPoints - points;
      }
    }
    // إذا وصل لأعلى رتبة
    return null; 
  }
}
