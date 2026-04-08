import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class LeaderboardTab extends StatelessWidget {
  const LeaderboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    // بيانات تجريبية لأوائل الطلاب
    final List<Map<String, dynamic>> topStudents = [
      {'name': 'أحمد محمد', 'points': 2450, 'rank': 1, 'badge': '🧠'},
      {'name': 'سارة أحمد', 'points': 2320, 'rank': 2, 'badge': '🔥'},
      {'name': 'محمود علي', 'points': 2100, 'rank': 3, 'badge': '⭐'},
      {'name': 'ليلى حسن', 'points': 1950, 'rank': 4, 'badge': '🎓'},
      {'name': 'ياسين يوسف', 'points': 1800, 'rank': 5, 'badge': '🚀'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الشرف 🏆'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // عرض المراكز الثلاثة الأولى بشكل بارز
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildTopRanks(topStudents[1], 100, Colors.grey[400]!), // المركز الثاني
                _buildTopRanks(topStudents[0], 130, Colors.amber),      // المركز الأول
                _buildTopRanks(topStudents[2], 90, Colors.brown[400]!),  // المركز الثالث
              ],
            ),
          ),
          
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 24, bottom: 24),
                itemCount: topStudents.length,
                itemBuilder: (context, index) {
                  final student = topStudents[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: index < 3 ? AppTheme.primaryColor.withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: index < 3 ? AppTheme.primaryColor.withOpacity(0.2) : Colors.grey.withOpacity(0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '#${student['rank']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _getRankColor(student['rank']),
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(width: 16),
                        const CircleAvatar(
                          backgroundColor: Colors.grey,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(student['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('${student['badge']} وسام المحارب', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                        Text(
                          '${student['points']} ن',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopRanks(Map<String, dynamic> student, double height, Color color) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            CircleAvatar(
              radius: height / 3,
              backgroundColor: color,
              child: const Icon(Icons.person, color: Colors.white, size: 30),
            ),
            CircleAvatar(
              radius: 12,
              backgroundColor: Colors.white,
              child: Text(student['rank'].toString(), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(student['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        Text('${student['points']} ن', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Color _getRankColor(int rank) {
    if (rank == 1) return Colors.amber;
    if (rank == 2) return Colors.grey[400]!;
    if (rank == 3) return Colors.brown[400]!;
    return Colors.grey;
  }
}
