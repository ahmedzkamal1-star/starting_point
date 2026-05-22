import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:one_pixel/core/models/user_role.dart';
import '../../courses/models/course_model.dart';
import '../screens/admin_add_course_screen.dart';
import '../screens/course_sales_details_screen.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/services/storage_service.dart';
import 'package:one_pixel/core/services/admin_service.dart';
import '../widgets/bulk_enrollment_sheet.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class AdminCoursesTab extends ConsumerStatefulWidget {
  const AdminCoursesTab({super.key});

  @override
  ConsumerState<AdminCoursesTab> createState() => _AdminCoursesTabState();
}

class _AdminCoursesTabState extends ConsumerState<AdminCoursesTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final AdminService _adminService = AdminService();
  late final Stream<List<Map<String, dynamic>>> _statsStream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _statsStream = Supabase.instance.client.from('courses').stream(primaryKey: ['id']);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: userAsync.when(
        loading: () => _buildShimmerLoading(isDark),
        error: (e, s) => Center(child: Text('خطأ في تحميل البيانات: $e')),
        data: (user) {
          final String? userEmail = Supabase.instance.client.auth.currentUser?.email?.toLowerCase();
          
          final bool isAdmin = user?.role == UserRole.admin;

          return Scaffold(
            backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
            body: NestedScrollView(
              physics: const BouncingScrollPhysics(),
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  SliverAppBar(
                    expandedHeight: 180,
                    pinned: true,
                    floating: true,
                    backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
                    elevation: 0,
                    automaticallyImplyLeading: false,
                    flexibleSpace: FlexibleSpaceBar(
                      background: Container(
                        decoration: BoxDecoration(
                          color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'إدارة المحتوى التعليمي 📚',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 22,
                                              letterSpacing: -0.5,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          'نظم الكورسات، تابع المبيعات، وراجع المحتوى الجديد',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDark ? Colors.white38 : Colors.black45,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  _buildBulkActionButton(isDark),
                                ],
                              ),
                              const SizedBox(height: 25),
                              _buildSearchBar(isDark),
                            ],
                          ),
                        ),
                      ),
                    ),
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(70),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark ? AppTheme.surfaceDark : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05)),
                          ),
                          child: TabBar(
                            controller: _tabController,
                            indicator: BoxDecoration(
                              color: isDark ? AppTheme.primaryColor : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryColor.withValues(alpha: 0.2),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                )
                              ],
                            ),
                            indicatorSize: TabBarIndicatorSize.tab,
                            indicatorPadding: const EdgeInsets.all(6),
                            labelColor: isDark ? Colors.white : AppTheme.primaryColor,
                            unselectedLabelColor: Colors.grey,
                            labelStyle: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 13),
                            tabs: const [
                              Tab(text: 'محتواي 👤'),
                              Tab(text: 'كل المعلمين 👨‍🏫'),
                              Tab(text: 'المراجعة 🔔'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _buildSliverStats(isAdmin, isDark),
                ];
              },
              body: RefreshIndicator(
                onRefresh: () async {
                  setState(() {}); 
                },
                color: AppTheme.primaryColor,
                child: TabBarView(
                  controller: _tabController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _CoursesListView(
                        viewType: 'my_content',
                        isAdmin: isAdmin,
                        searchQuery: _searchQuery),
                    _CoursesListView(
                        viewType: 'all_teachers', 
                        isAdmin: isAdmin, 
                        searchQuery: _searchQuery),
                    _CoursesListView(
                        viewType: 'review_center', 
                        isAdmin: isAdmin, 
                        searchQuery: _searchQuery),
                  ],
                ),
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdminAddCourseScreen())),
              backgroundColor: AppTheme.primaryColor,
              elevation: 10,
              icon: const Icon(Icons.add_to_queue_rounded, color: Colors.white),
              label: const Text('إنتاج كورس جديد',
                  style:
                      TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            ).animate(onPlay: (c) => c.repeat()).shimmer(
                duration: 3.seconds, delay: 2.seconds),
          );
        },
      ),
    );
  }


  Widget _buildSearchBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
            blurRadius: 15,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'ابحث باسم الكورس، المحاضر، أو الوصف...',
          hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
          icon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 20),
                  onPressed: () {
                    setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                    });
                  },
                )
              : null,
        ),
        onChanged: (val) {
          setState(() {
            _searchQuery = val.toLowerCase();
          });
        },
      ),
    ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1);
  }

  Widget _buildSliverStats(bool isAdmin, bool isDark) {
    if (!isAdmin) return const SliverToBoxAdapter(child: SizedBox.shrink());

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(30, 10, 30, 30),
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _statsStream,
          builder: (context, snapshot) {
            int total = 0;
            int published = 0;
            int pending = 0;

            if (snapshot.hasData) {
              total = snapshot.data!.length;
              published = snapshot.data!
                  .where((doc) => (doc['is_published'] ?? false) == true)
                  .length;
              pending = total - published;
            }

            return Row(
              children: [
                Expanded(child: _statCard('إجمالي الدورات 📚', '$total', Colors.blue, isDark)),
                const SizedBox(width: 10),
                Expanded(child: _statCard('منشور ومتاح ✅', '$published', Colors.green, isDark)),
                const SizedBox(width: 10),
                Expanded(child: _statCard('بانتظار المراجعة ⏳', '$pending', Colors.orange, isDark)),
              ],
            );
          },
        ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
      ),
    );
  }

  Widget _statCard(String title, String val, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.02)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.15 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(val, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color, letterSpacing: -0.5)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isDark ? Colors.white38 : Colors.grey)),
          ),
        ],
      ),
    );
  }

  Widget _buildBulkActionButton(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: IconButton(
        onPressed: () => _showBulkEnrollmentDialog(context),
        icon: const Icon(Icons.group_add_rounded, color: AppTheme.primaryColor),
        tooltip: 'تفعيل جماعي للطلاب',
      ),
    );
  }

  void _showBulkEnrollmentDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => BulkEnrollmentSheet(adminService: _adminService),
    );
  }

  Widget _buildShimmerLoading(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: AppTheme.primaryColor),
          const SizedBox(height: 16),
          Text('جاري التحقق من صلاحياتك الإدارية...', 
            style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.isDark);

  final TabBar _tabBar;
  final bool isDark;

  @override
  double get minExtent => 76;
  @override
  double get maxExtent => 76;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05)),
        ),
        child: _tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}

class _CoursesListView extends StatefulWidget {
  final String viewType; 
  final bool isAdmin;
  final String searchQuery;
  
  const _CoursesListView(
      {required this.viewType, required this.isAdmin, required this.searchQuery});

  @override
  State<_CoursesListView> createState() => _CoursesListViewState();
}

class _CoursesListViewState extends State<_CoursesListView> {
  late Stream<List<Map<String, dynamic>>> _coursesStream;
  String? _selectedTeacherId;

  @override
  void initState() {
    super.initState();
    _coursesStream = Supabase.instance.client
        .from('courses')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false);
  }

  Widget _buildTeacherFilter(bool isDark) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: Supabase.instance.client.from('profiles').select().or('role.eq.teacher,role.eq.admin'),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final teachers = snapshot.data!;
        
        return Container(
          height: 60,
          margin: const EdgeInsets.only(top: 15, bottom: 5),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: teachers.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return _filterChip('الكل ✨', null, isDark);
              final t = teachers[i-1];
              return _filterChip(t['name'] ?? 'معلم', t['id'], isDark);
            },
          ),
        );
      },
    );
  }

  Widget _filterChip(String label, String? id, bool isDark) {
    final isSelected = _selectedTeacherId == id;
    return GestureDetector(
      onTap: () => setState(() => _selectedTeacherId = id),
      child: Container(
        margin: const EdgeInsets.only(left: 10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected ? const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFFF59E0B)]) : null,
          color: !isSelected ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)) : null,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: isSelected ? Colors.transparent : (isDark ? Colors.white10 : Colors.black12)),
          boxShadow: isSelected ? [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))] : null,
        ),
        child: Center(
          child: Text(
            label, 
            style: TextStyle(color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87), fontWeight: FontWeight.w900, fontSize: 12)
          ),
        ),
      ),
    ).animate().scale(duration: 200.ms);
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Column(
      children: [
        if (widget.viewType == 'all_teachers') _buildTeacherFilter(isDark),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _coursesStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('حدث خطأ في جلب البيانات: ${snapshot.error}'));
              }

              var courseDocs = (snapshot.data ?? []).where((data) {
                final bool isPublished = data['is_published'] ?? false;
                final String? teacherId = data['teacher_id']?.toString();
                
                if (widget.viewType == 'my_content') {
                  return teacherId == currentUserId;
                } else if (widget.viewType == 'review_center') {
                  return !isPublished;
                } else if (widget.viewType == 'all_teachers') {
                  if (!isPublished) return false;
                  if (_selectedTeacherId != null) return teacherId == _selectedTeacherId;
                  return true;
                }
                return true;
              }).toList();

              if (widget.searchQuery.isNotEmpty) {
                courseDocs = courseDocs.where((data) {
                  final title = (data['title'] ?? '').toString().toLowerCase();
                  final teacher = (data['teacher_name'] ?? '').toString().toLowerCase();
                  return title.contains(widget.searchQuery.toLowerCase()) ||
                         teacher.contains(widget.searchQuery.toLowerCase());
                }).toList();
              }

              if (courseDocs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.video_library_outlined, size: 80, color: Colors.grey.withValues(alpha: 0.2)),
                      const SizedBox(height: 16),
                      Text(
                          widget.searchQuery.isNotEmpty ? 'لا توجد نتائج بحث متطابقة' : 'لا يوجد محتوى في هذا القسم حالياً',
                          style: const TextStyle(color: Colors.grey, fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ).animate().fadeIn();
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  return Center(
                    child: SizedBox(
                      width: constraints.maxWidth > 1200 ? 1100 : constraints.maxWidth,
                      child: Builder(builder: (context) {
                        final bool isWide = constraints.maxWidth > 900;

                    if (isWide) {
                      return GridView.builder(
                        padding: const EdgeInsets.all(10),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 24,
                          mainAxisSpacing: 24,
                          childAspectRatio: 0.82,
                        ),
                        itemCount: courseDocs.length,
                        itemBuilder: (context, index) {
                          final data = courseDocs[index];
                          final String id = data['id'];
                          final course = CourseModel.fromMap(data, id);
                          final bool isPublished = data['is_published'] ?? false;
                          
                          return _PremiumCourseCard(
                                  id: id,
                                  course: course,
                                  status: isPublished ? 'published' : 'pending',
                                  data: data,
                                  isWide: true)
                              .animate()
                              .fadeIn(delay: (index * 50).ms)
                              .slideY(begin: 0.05);
                        },
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(10),
                      itemCount: courseDocs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final data = courseDocs[index];
                        final String id = data['id'];
                        final course = CourseModel.fromMap(data, id);
                        final bool isPublished = data['is_published'] ?? false;

                        return _PremiumCourseCard(
                                id: id,
                                course: course,
                                status: isPublished ? 'published' : 'pending',
                                data: data,
                                isWide: false)
                            .animate()
                            .fadeIn(delay: (index * 50).ms)
                            .slideY(begin: 0.05);
                      },
                    );
                  }),
                ),
              );
            },
          );
        },
      ),
    ),
  ],
);
}
}

class _PremiumCourseCard extends StatelessWidget {
  final String id;
  final CourseModel course;
  final String status;
  final Map<String, dynamic> data;
  final bool isWide;

  const _PremiumCourseCard(
      {required this.id,
      required this.course,
      required this.status,
      required this.data,
      required this.isWide});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: EdgeInsets.only(bottom: isWide ? 0 : 20),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showActionsMenu(context),
            child: isWide
                ? _buildWideLayout(context, isDark)
                : _buildMobileLayout(context, isDark),
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildImageCover(),
              _buildGlassGradient(context),
              Positioned(top: 12, right: 12, child: _buildStatusBadge()),
              Positioned(bottom: 12, left: 12, child: _buildPriceFloatingBadge()),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: -0.2), maxLines: 2, overflow: TextOverflow.ellipsis),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _infoTag(Icons.people_alt_rounded, '${data['enrolled_count'] ?? 0} طالب'),
                    _infoTag(Icons.star_rounded, course.averageRating.toStringAsFixed(1)),
                    _actionIconBtn(context),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassGradient(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  image: (course.coverImageUrl != null && course.coverImageUrl!.startsWith('http'))
                      ? DecorationImage(
                          image: NetworkImage(course.coverImageUrl!),
                          fit: BoxFit.cover,
                        )
                      : (course.coverImageUrl != null && course.coverImageUrl!.startsWith('file://'))
                          ? DecorationImage(
                              image: FileImage(File(course.coverImageUrl!.replaceFirst('file://', ''))),
                              fit: BoxFit.cover,
                            )
                          : null,
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (course.coverImageUrl == null)
                      const Icon(Icons.movie_rounded,
                          color: AppTheme.primaryColor, size: 30),
                    _buildStatusCircle(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 14),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 12, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(data['teacher_name'] ?? 'أدمن',
                        style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.grey[700],
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _premiumTag(
                        course.isFree ? 'مجاني' : '${course.discountedPrice ?? course.price} ج.م',
                        course.isFree ? Colors.green : Colors.blue),
                    _premiumTag(course.year, Colors.purple),
                  ],
                ),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _actionIconBtn(context),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.group, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text('${data['enrolled_count'] ?? 0}', style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                ],
              )
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImageCover() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.05),
        image: (course.coverImageUrl != null && course.coverImageUrl!.isNotEmpty)
            ? DecorationImage(
                image: NetworkImage(course.coverImageUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: course.coverImageUrl == null
          ? const Center(
              child: Icon(Icons.image_rounded, size: 50, color: Colors.grey))
          : null,
    );
  }

  Widget _buildStatusBadge() {
    if (status != 'pending') return const SizedBox.shrink();
    return Positioned(
      top: 16,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.orange,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 10)
            ]),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.hourglass_empty_rounded, color: Colors.white, size: 14),
            SizedBox(width: 6),
            Text('قيد المراجعة', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCircle() {
    if (status != 'pending') return const SizedBox.shrink();
    return Positioned(
      top: 8,
      left: 8,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.orange,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)],
        ),
        child: const Icon(Icons.hourglass_empty_rounded, color: Colors.white, size: 10),
      ),
    );
  }

  Widget _buildPriceFloatingBadge() {
    return Positioned(
      bottom: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 4))
          ]
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (course.discountedPrice != null && course.discountedPrice! < course.price)
              Text(
                '${course.price} ج.م',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 10,
                  decoration: TextDecoration.lineThrough,
                  fontWeight: FontWeight.normal,
                ),
              ),
            Text(
              course.isFree ? 'مجاني 🎁' : '${course.discountedPrice ?? course.price} ج.م',
              style: const TextStyle(
                  color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTag(IconData icon, String val) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 6),
        Text(val,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey)),
      ],
    );
  }

  Widget _premiumTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12)),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w900)),
    );
  }

  Widget _actionIconBtn(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
          color: AppTheme.primaryColor.withValues(alpha: 0.1),
          shape: BoxShape.circle),
      child: const Icon(Icons.settings_suggest_rounded,
          color: AppTheme.primaryColor, size: 20),
    );
  }

  void _showActionsMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _renderActionsSheet(context),
    );
  }

  Widget _renderActionsSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [
            BoxShadow(color: Colors.black45, blurRadius: 40)
          ],
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10))),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.video_settings_rounded, color: AppTheme.primaryColor),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('إدارة الكورس',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: isDark ? Colors.white : Colors.black87)),
                      Text(course.title,
                          style: const TextStyle(fontSize: 12, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _actionTile(
                context, Icons.edit_note_rounded, 'تعديل بيانات الكورس', 'بنية المحتوى، الأسعار، الفيديوهات', Colors.blue,
                () {
              Navigator.pop(context);
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          AdminAddCourseScreen(courseToEdit: course)));
            }),
            if (status == 'pending')
              _actionTile(
                  context, Icons.verified_rounded, 'موافقة ونشر الآن', 'سيظهر الكورس فوراً لجميع الطلاب', Colors.green,
                  () async {
                await Supabase.instance.client
                    .from('courses')
                    .update({
                      'status': 'published',
                      'is_published': true,
                    }).eq('id', id);
                
                AdminService().logAction(
                  action: 'نشر كورس ✅',
                  details: {'course_id': id, 'title': course.title},
                );
                if (context.mounted) Navigator.pop(context);
                showSuccessSnackBar(context, 'تم نشر الكورس بنجاح! ✅');
              }),
            _actionTile(
                context, Icons.analytics_rounded, 'إحصائيات المبيعات والأداء', 'نسبة المشاهدات والأرباح المحققة', Colors.teal, () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CourseSalesDetailsScreen(course: course),
                ),
              );
            }),
            _actionTile(
                context, Icons.share_rounded, 'مشاركة رابط الكورس', 'إرسال رابط الكورس للطلاب', Colors.deepPurple, () {
              Navigator.pop(context);
              final String shareText = 'شاهد كورس "${course.title}" على منصة One Pixel التعليمية! 🎓✨\n\nرابط الكورس: https://one-pixel-edu.web.app/course/${course.id}';
              Share.share(shareText);
            }),
            const SizedBox(height: 10),
            const Divider(thickness: 0.5),
            const SizedBox(height: 10),
            _actionTile(
                context, Icons.delete_sweep_rounded, 'حذف الكورس نهائياً', 'إجراء لا يمكن التراجع عنه', Colors.red,
                () async {
              final confirm = await PremiumDialogs.showAction(context,
                  'حذف الكورس؟', 'سيتم مسح كل المحتوى والاشتراكات المتعلقة بهذا الكورس نهائياً.');
              if (confirm == true) {
                final storage = StorageService();
                await storage.deleteFile(course.coverImageUrl);
                await storage.deleteFile(course.introVideoUrl);
                for (var week in course.weeks) {
                  for (var item in week.items) {
                    if (item.url != null) {
                      await storage.deleteFile(item.url);
                    }
                  }
                }
                await Supabase.instance.client
                    .from('courses')
                    .delete()
                    .eq('id', id);
                
                AdminService().logAction(
                  action: 'حذف كورس نهائياً 🗑️',
                  details: {'course_id': id, 'title': course.title},
                );
                if (context.mounted) {
                  Navigator.pop(context);
                  showSuccessSnackBar(context, 'تم حذف الكورس بنجاح.');
                }
              }
            }),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _actionTile(BuildContext context, IconData icon, String title, String subtitle, Color color,
      VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.1))),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withValues(alpha: 0.2), blurRadius: 10)]),
          child: Icon(icon, color: color, size: 22)
        ),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded,
            size: 14, color: Colors.grey),
      ),
    );
  }
}
