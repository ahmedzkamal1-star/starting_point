import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'tabs/teacher_home_tab.dart';
import 'tabs/my_courses_tab.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = const [
    TeacherHomeTab(),
    MyCoursesTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: _tabs[_currentIndex],
      ),
      bottomNavigationBar: Directionality(
        textDirection: TextDirection.rtl,
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: Theme.of(context).cardColor,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.analytics_outlined),
              selectedIcon: Icon(Icons.analytics, color: AppTheme.primaryColor),
              label: 'إحصائياتي',
            ),
            NavigationDestination(
              icon: Icon(Icons.video_library_outlined),
              selectedIcon: Icon(Icons.video_library, color: AppTheme.primaryColor),
              label: 'كورساتي',
            ),
          ],
        ),
      ),
      floatingActionButton: _currentIndex == 1 
          ? FloatingActionButton.extended(
              onPressed: () {
                // TODO: شاشة إضافة كورس جديد
              },
              backgroundColor: AppTheme.primaryColor,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('كورس جديد', style: TextStyle(color: Colors.white)),
            )
          : null,
    );
  }
}
