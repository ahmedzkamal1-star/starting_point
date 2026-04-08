import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../common/notifications_screen.dart';

class AdminHomeTab extends StatelessWidget {
  const AdminHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('نظرة عامة والتقارير'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
            },
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'إحصائيات المنصة',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 1.3,
              children: const [
                _StatCard(title: 'إجمالي الطلاب', value: '1,245', icon: Icons.school, color: Colors.blue),
                _StatCard(title: 'المعلمين', value: '38', icon: Icons.history_edu, color: Colors.orange),
                _StatCard(title: 'الكورسات النشطة', value: '156', icon: Icons.play_lesson, color: Colors.purple),
                _StatCard(title: 'الأرباح الكلية', value: '\$4,200', icon: Icons.attach_money, color: Colors.green),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              'أحدث النشاطات',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Colors.green, child: Icon(Icons.person_add, color: Colors.white)),
                title: const Text('طالب جديد سجّل في المنصة'),
                subtitle: const Text('ياسر أحمد - منذ 10 دقائق'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Colors.orange, child: Icon(Icons.upload, color: Colors.white)),
                title: const Text('قام "د. خالد" برفع كورس جديد'),
                subtitle: const Text('كورس Flutter Advance - منذ ساعة'),
                trailing: const Icon(Icons.warning_amber, color: Colors.orange),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 30),
          const Spacer(),
          Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        ],
      ),
    );
  }
}
