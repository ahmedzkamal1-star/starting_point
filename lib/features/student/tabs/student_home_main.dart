import 'package:flutter/material.dart';
import 'mobile/mobile.dart';

class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    // تم التعديل ليكون للموبايل فقط لضمان عدم التداخل
    return const StudentHomeMobile();
  }
}
