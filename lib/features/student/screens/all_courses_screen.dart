import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../course_details_screen.dart';

class AllCoursesScreen extends StatefulWidget {
  const AllCoursesScreen({super.key});

  @override
  State<AllCoursesScreen> createState() => _AllCoursesScreenState();
}

class _AllCoursesScreenState extends State<AllCoursesScreen> {
  final List<Map<String, dynamic>> _courses = [
    {'title': 'كورس الكيمياء الشامل', 'teacher': 'د. ياسر محمود', 'price': '250 ج.م', 'category': 'علوم'},
    {'title': 'فيزياء: الميكانيكا', 'teacher': 'أ. أحمد علي', 'price': '300 ج.م', 'category': 'فيزياء'},
    {'title': 'لغة عربية: النحو', 'teacher': 'أ. محمود حسن', 'price': '200 ج.م', 'category': 'لغات'},
    {'title': 'رياضيات: التفاضل', 'teacher': 'د. سارة يوسف', 'price': '350 ج.م', 'category': 'رياضيات'},
    {'title': 'أحياء: الوراثة', 'teacher': 'د. ليلى حسن', 'price': '280 ج.م', 'category': 'علوم'},
  ];

  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final filteredCourses = _courses.where((c) => 
      c['title'].toString().contains(_searchQuery) || 
      c['teacher'].toString().contains(_searchQuery)
    ).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('جميع الكورسات')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'ابحث عن مادة أو مدرس...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                filled: true,
                fillColor: Theme.of(context).cardColor,
              ),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.75,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: filteredCourses.length,
              itemBuilder: (context, index) {
                final course = filteredCourses[index];
                return _buildCourseCard(context, course);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourseCard(BuildContext context, Map<String, dynamic> course) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CourseDetailsScreen()),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Icon(Icons.menu_book_rounded, color: AppTheme.primaryColor, size: 50),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(course['title'], style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(course['teacher'], style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(course['price'], style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
