import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../main.dart'; // للوصول لـ navigatorKey

class DesktopMenuBar extends StatelessWidget {
  const DesktopMenuBar({super.key});

  @override
  Widget build(BuildContext context) {
    return MenuBar(
      children: [
        SubmenuButton(
          menuChildren: [
            MenuItemButton(
              onPressed: () {
                navigatorKey.currentState?.pushNamedAndRemoveUntil('/', (route) => false);
              },
              child: const Text('الصفحة الرئيسية 🏠'),
            ),
            MenuItemButton(
              onPressed: () {
                // يمكنك إضافة مسار الإعدادات هنا لاحقاً
                // navigatorKey.currentState?.pushNamed('/settings');
              },
              child: const Text('الإعدادات ⚙️'),
            ),
            const Divider(),
            MenuItemButton(
              onPressed: () => exit(0),
              child: const Text('خروج 🚪'),
            ),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('الملف 📁'),
          ),
        ),
        SubmenuButton(
          menuChildren: [
            MenuItemButton(
              shortcut: const SingleActivator(LogicalKeyboardKey.equal, control: true),
              onPressed: () {
                // منطق التكبير
              },
              child: const Text('تكبير ➕'),
            ),
            MenuItemButton(
              shortcut: const SingleActivator(LogicalKeyboardKey.minus, control: true),
              onPressed: () {
                // منطق التصغير
              },
              child: const Text('تصغير ➖'),
            ),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('عرض 👁️'),
          ),
        ),
      ],
    );
  }
}
