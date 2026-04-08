import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'tabs/admin_home_tab.dart';
import 'tabs/admin_users_tab.dart';
import 'tabs/admin_exams_tab.dart';
import 'tabs/admin_violations_tab.dart'; // استيراد التبويب الجديد
import 'tabs/admin_settings_tab.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = const [
    AdminHomeTab(),
    AdminUsersTab(),
    AdminExamsTab(),
    AdminViolationsTab(), // إضافة شاشة التعديات
    AdminSettingsTab(),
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
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard, color: AppTheme.primaryColor),
              label: 'لوحة القيادة',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people, color: AppTheme.primaryColor),
              label: 'المستخدمين',
            ),
            NavigationDestination(
              icon: Icon(Icons.analytics_outlined),
              selectedIcon: Icon(Icons.analytics, color: AppTheme.primaryColor),
              label: 'النتائج',
            ),
            NavigationDestination(
              icon: Icon(Icons.security_outlined),
              selectedIcon: Icon(Icons.security, color: AppTheme.primaryColor),
              label: 'التعديات',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings, color: AppTheme.primaryColor),
              label: 'تحكم النظام',
            ),
          ],
        ),
      ),
    );
  }
}
