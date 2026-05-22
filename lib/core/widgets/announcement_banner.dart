import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_theme.dart';

/// بنر إعلاني لمتابعة آخر تحديثات المنصة
class AnnouncementBanner extends StatelessWidget {
  const AnnouncementBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client
          .from('announcements')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .limit(1),
      builder: (context, snapshot) {
        final hasData = snapshot.hasData && snapshot.data!.isNotEmpty;
        final data = hasData ? snapshot.data!.first : null;
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F8E9),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFC8E6C9).withValues(alpha: 0.5)),
            boxShadow: [
              if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned(
                  left: -10,
                  bottom: -10,
                  child: Icon(
                    Icons.campaign_rounded, 
                    color: const Color(0xFF4CAF50).withValues(alpha: 0.1), 
                    size: 80,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4CAF50).withValues(alpha: 0.1), 
                          borderRadius: BorderRadius.circular(14)
                        ),
                        child: const Icon(
                          Icons.campaign_rounded, 
                          color: Color(0xFF4CAF50), 
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hasData 
                                  ? (data?['title'] ?? 'خبر عاجل') 
                                  : 'خبر عاجل', 
                              style: const TextStyle(
                                color: Color(0xFF2E7D32), 
                                fontWeight: FontWeight.w900, 
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hasData 
                                  ? (data?['message'] ?? '') 
                                  : 'خصومات نص الشهر ابتدت!',
                              style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.grey.shade700, 
                                fontSize: 12, 
                                fontWeight: FontWeight.bold
                              ),
                              maxLines: 1, 
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
