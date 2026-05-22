import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../common/notifications_screen.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/models/user_model.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../screens/admin_add_course_screen.dart';
import '../../../features/chat/screens/communities_list_screen.dart';
import '../screens/community_requests_screen.dart';
import 'package:one_pixel/core/services/community_service.dart';
import '../screens/admin_add_student_screen.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import '../screens/admin_quizzes_screen.dart';
import 'admin_communities_tab.dart';
import 'package:one_pixel/core/services/announcement_service.dart';
import 'package:one_pixel/core/services/admin_service.dart';


class AdminHomeTab extends ConsumerStatefulWidget {
  final Function(int)? onTabChange;
  const AdminHomeTab({super.key, this.onTabChange});

  @override
  ConsumerState<AdminHomeTab> createState() => _AdminHomeTabState();
}

class _AdminHomeTabState extends ConsumerState<AdminHomeTab> {
  bool _isActionLoading = false;
  String _requestSearchQuery = '';
  final _requestSearchCtrl = TextEditingController();

  late final Stream<List<Map<String, dynamic>>> _chatGroupsStream;
  late final Stream<List<Map<String, dynamic>>> _profilesStream;
  late final Stream<List<Map<String, dynamic>>> _courseComplaintsStream;

  @override
  void initState() {
    super.initState();
    _chatGroupsStream = Supabase.instance.client.from('chat_groups').stream(primaryKey: ['id']);
    _profilesStream = Supabase.instance.client.from('profiles').stream(primaryKey: ['id']);
    _courseComplaintsStream = Supabase.instance.client.from('course_complaints').stream(primaryKey: ['id']);
  }

  @override
  void dispose() {
    _requestSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: userAsync.when(
        loading: () => _buildPremiumShimmer(isDark),
        error: (e, s) => Center(child: Text('حدث خطأ: $e')),
        data: (user) {
          if (user == null) return _buildPremiumShimmer(isDark);
          
          final bool isAdmin = user.role == UserRole.admin;
          final bool isTeacher = user.role == UserRole.teacher;
          final String userId = user.uid;
  
          return Scaffold(
            backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
            body: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isWide = constraints.maxWidth > 900;
                    final double contentWidth = isWide ? 1100 : constraints.maxWidth;
                    
                    return Center(
                      child: SizedBox(
                        width: contentWidth,
                        child: CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            _renderCustomAppBar(context, user, isAdmin, isDark, isWide),
          
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(isWide ? 32 : 16, 24, isWide ? 32 : 16, 120),
                                child: Column(
                                  children: [
                                    _renderStatsGrid(context, isAdmin, userId, isWide),
                                    const SizedBox(height: 32),
                                    
                                    if (isAdmin) ...[
                                      _renderDecisionHub(context, isWide),
                                      const SizedBox(height: 40),
                                    ],

                                    _sectionTitle('آخر تحركات المنصة 📊', isDark),
                                    const SizedBox(height: 20),
                                    _renderActivityFeed(context, isAdmin, userId, isDark),
                                    
                                    const SizedBox(height: 48),
                                    _sectionTitle('أدوات الإدارة السريعة ⚡', isDark),
                                    const SizedBox(height: 20),
                                    _renderQuickActionsGrid(context, isAdmin, isTeacher, isWide),
                                  ],
                                ).animate().fadeIn(duration: 800.ms),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPremiumShimmer(bool isDark) {
    return Scaffold(
      backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor),
            SizedBox(height: 16),
            Text('جاري تحميل بياناتك الإدارية...', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w900, 
          fontSize: 20, 
          letterSpacing: -0.5,
          color: isDark ? Colors.white : AppTheme.backgroundDark
        ),
      ),
    );
  }


  Widget _renderCustomAppBar(BuildContext context, UserModel user, bool isAdmin, bool isDark, bool isWide) {
    return SliverAppBar(
      expandedHeight: 120,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              color: isDark ? AppTheme.surfaceDark : Colors.white,
            ),
            Positioned(
              right: -30, bottom: -30,
              child: Icon(Icons.auto_awesome_mosaic_rounded, size: 180, color: Colors.white.withValues(alpha: 0.05)),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.5),
                      ),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white10,
                        backgroundImage: (user.photoUrl != null && user.photoUrl!.startsWith('http')) 
                            ? NetworkImage(user.photoUrl!) : null,
                        child: (user.photoUrl == null) ? const Icon(Icons.person, color: Colors.white, size: 18) : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAdmin ? 'القائد الأعلى 👑' : 'المعلم المتميز 👨‍🏫',
                            style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            user.name,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      // Removed bottom container to fix the black line issue
    );
  }

  Widget _renderStatsGrid(BuildContext context, bool isAdmin, String userId, bool isWide) {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        Supabase.instance.client.from('profiles').select(),
        Supabase.instance.client.from('chat_groups').select(),
      ]),
      builder: (context, snapshot) {
        final List<dynamic> profiles = snapshot.data?[0] ?? [];
        final List<dynamic> chatGroups = snapshot.data?[1] ?? [];
        final bool isLoading = snapshot.connectionState == ConnectionState.waiting;

        final List<Map<String, dynamic>> stats = [
          {
            'title': isAdmin ? 'إجمالي الطلاب' : 'طلابي النشطين',
            'value': isAdmin 
                ? profiles.where((d) => d['role'] == 'student').length 
                : profiles.where((d) => d['role'] == 'student' && (d['teacher_id'] == userId || isAdmin)).length,
            'icon': Icons.people_alt_rounded,
            'color': const Color(0xFF6366F1),
          },
          {
            'title': isAdmin ? 'المعلمين' : 'نقاطي',
            'value': isAdmin 
                ? profiles.where((d) => d['role'] == 'teacher').length
                : (profiles.firstWhere((d) => d['id'] == userId, orElse: () => {'points': 0})['points'] ?? 0),
            'icon': isAdmin ? Icons.school_rounded : Icons.stars_rounded,
            'color': const Color(0xFFF59E0B),
          },
          {
            'title': 'المجتمعات',
            'value': chatGroups.length,
            'icon': Icons.forum_rounded,
            'color': const Color(0xFFEC4899),
          },
        ];

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.75,
          children: stats.map((stat) => _renderStatCard(context, stat, isLoading)).toList(),
        );
      },
    );
  }

  Widget _renderStatCard(BuildContext context, Map<String, dynamic> data, bool isLoading) {
    final color = data['color'] as Color;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayValue = isLoading ? '...' : data['value'].toString();
    final isWide = MediaQuery.of(context).size.width > 900;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(isWide ? 32 : 24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : color.withValues(alpha: 0.15), width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isWide ? 32 : 24),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.all(isWide ? 12 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(isWide ? 10 : 6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(isWide ? 12 : 10),
                    ),
                    child: Icon(data['icon'], color: color, size: isWide ? 22 : 18),
                  ),
                  SizedBox(height: isWide ? 12 : 6), 
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      displayValue,
                      style: TextStyle(
                        fontSize: isWide ? 26 : 18, 
                        fontWeight: FontWeight.w900, 
                        color: isDark ? Colors.white : Colors.black87,
                        height: 1.0
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data['title'],
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54, 
                      fontSize: isWide ? 11 : 9, 
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1, curve: Curves.easeOutBack);
  }

  Widget _renderDecisionHub(BuildContext context, bool isWide) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: Colors.white.withValues(alpha: isDark ? 0.05 : 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مركز اتخاذ القرار ⚡',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isDark ? Colors.white : AppTheme.backgroundDark),
                            ),
                            Text(
                              'إدارة الموافقة والطلبات المعلقة',
                              style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.grey, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                    _actionSmallBtn(
                      Icons.done_all_rounded, 
                      Colors.green, 
                      () => _approveAllRequests(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Quick Stats Row inside Decision Center
                Row(
                  children: [
                    _buildDecisionStat('طلاب', 'profiles', Colors.blue, isDark),
                    const SizedBox(width: 12),
                    _buildDecisionStat('مجتمعات', 'chat_groups', Colors.purple, isDark),
                    const SizedBox(width: 12),
                    _buildDecisionStat('شكاوى', 'course_complaints', Colors.red, isDark),
                  ],
                ),
                const SizedBox(height: 32),
                
                // البحث الذكي
                Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 22, color: isDark ? Colors.white24 : Colors.grey),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _requestSearchCtrl,
                          onChanged: (v) => setState(() => _requestSearchQuery = v.trim().toLowerCase()),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                          decoration: const InputDecoration(
                            hintText: 'ابحث عن طالب أو مجموعة...',
                            hintStyle: TextStyle(fontSize: 13, color: Colors.grey),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                
                _buildApprovalList(context, 'chat_groups', 'طلب انضمام لمجتمع', Icons.groups_rounded, const Color(0xFF8B5CF6)),
                Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05))),
                _buildApprovalList(context, 'profiles', 'تفعيل حساب جديد', Icons.person_add_alt_1_rounded, const Color(0xFF3B82F6)),
                Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Divider(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05))),
                _buildApprovalList(context, 'course_complaints', 'شكوى فنية معلقة', Icons.emergency_rounded, const Color(0xFFEF4444)),
              ],
          ),
        );
  }

  Stream<List<Map<String, dynamic>>> _getStreamForTable(String table) {
    if (table == 'chat_groups') return _chatGroupsStream;
    if (table == 'profiles') return _profilesStream;
    return _courseComplaintsStream;
  }

  Widget _buildApprovalList(BuildContext context, String table, String title, IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _getStreamForTable(table),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink(); 
        }

        final filterColumn = table == 'course_complaints' ? 'status' : 'is_approved';
        final filterValue = table == 'course_complaints' ? 'pending' : false;
        final String currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';

        var filteredData = snapshot.data!.where((d) {
          if (table == 'profiles') {
            return d['is_approved'] == false && d['id'] != currentUid;
          } else {
            return d[filterColumn] == filterValue;
          }
        }).toList();

        if (_requestSearchQuery.isNotEmpty) {
          filteredData = filteredData.where((doc) {
            final name = (doc['name'] ?? doc['student_name'] ?? '').toString().toLowerCase();
            final email = (doc['email'] ?? '').toString().toLowerCase();
            return name.contains(_requestSearchQuery) || email.contains(_requestSearchQuery);
          }).toList();
        }

        if (filteredData.isEmpty) return const SizedBox.shrink();

        return Column(
          children: filteredData.take(3).map((doc) {
            final displayName = table == 'course_complaints' 
                ? (doc['student_name'] ?? 'شكوى مجهولة') 
                : (doc['name'] ?? 'مستخدم جديد');
            final id = doc['id'].toString();
            
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Icon(icon, color: color, size: 18),
                ),
                title: Text(displayName, 
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: -0.2)),
                subtitle: Text(title, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _actionSmallBtn(Icons.check_rounded, Colors.green, () => _approveRequest(context, table, 'id', id, displayName)),
                    const SizedBox(width: 10),
                    _actionSmallBtn(Icons.close_rounded, Colors.redAccent, () => _rejectRequest(context, table, 'id', id, displayName)),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _actionSmallBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _buildGlassGradient(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
      ),
    );
  }

  Widget _renderActivityFeed(BuildContext context, bool isAdmin, String userId, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20)],
      ),
      child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: Supabase.instance.client.from('transactions').stream(primaryKey: ['id']).order('timestamp', ascending: false).limit(8),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(60.0),
              child: Center(child: Text('لا توجد عمليات مسجلة حالياً ❄️', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.bold))),
            );
          }
          
          final docs = isAdmin ? snapshot.data! : snapshot.data!.where((t) => t['teacher_id'] == userId).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: Text('المستفيد', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 3, child: Text('نوع العملية', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 2, child: Text('القيمة', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 2, child: Text('الوقت', style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold))),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: docs.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02)),
                itemBuilder: (context, i) {
                  final data = docs[i];
                  final bool isPositive = (data['amount'] ?? 0) >= 0;
                  
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                                  child: Text((data['student_name'] != null && data['student_name'].isNotEmpty) ? data['student_name'][0] : 'S', style: const TextStyle(fontSize: 10, color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(data['student_name'] ?? 'طالب', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                              child: Text(data['item_name'] ?? 'شحن رصيد', style: const TextStyle(fontSize: 9, color: Colors.blue, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${isPositive ? '+' : ''}${data['amount']}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: isPositive ? const Color(0xFF10B981) : Colors.redAccent),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(_formatTimestamp(data['timestamp']), style: const TextStyle(fontSize: 9, color: Colors.grey), textAlign: TextAlign.left),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDecisionStat(String label, String table, Color color, bool isDark) {
    final filterColumn = table == 'course_complaints' ? 'status' : 'is_approved';
    final filterValue = table == 'course_complaints' ? 'pending' : false;
    
    return Expanded(
      child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: Supabase.instance.client.from(table).stream(primaryKey: ['id']).map((data) {
          if (table == 'profiles') {
            final String currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
            return data.where((d) => d['is_approved'] == false && d['id'] != currentUid).toList();
          }
          return data.where((d) => d[filterColumn] == filterValue).toList();
        }),
        builder: (context, snapshot) {
          final count = snapshot.data?.length ?? 0;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.1)),
            ),
            child: Column(
              children: [
                Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 16)),
                Text(label, style: TextStyle(color: color.withValues(alpha: 0.6), fontSize: 9, fontWeight: FontWeight.bold)),
              ],
            ),
          );
        },
      ),
    );
  }


  Widget _renderQuickActionsGrid(BuildContext context, bool isAdmin, bool isTeacher, bool isWide) {
    final List<Map<String, dynamic>> actions = [
      if (isAdmin) 
        {'label': 'إشعار جماعي', 'icon': Icons.bolt_rounded, 'color': Colors.redAccent, 'onTap': () => _showAddUrgentAlert(context)},
      if (isAdmin) 
        {'label': 'إرسال خبر', 'icon': Icons.campaign_rounded, 'color': Colors.purpleAccent, 'onTap': () => _showAddAnnouncement(context)},
      if (isAdmin || isTeacher)
        {'label': 'بنك الأسئلة', 'icon': Icons.quiz_rounded, 'color': Colors.indigoAccent, 'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminQuizzesScreen()))},
      if (isAdmin)
        {'label': 'المجتمعات', 'icon': Icons.groups_rounded, 'color': Colors.deepPurpleAccent, 'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminCommunitiesTab()))},
      if (isAdmin || isTeacher)
        {'label': 'محادثات', 'icon': Icons.forum_rounded, 'color': Colors.teal, 'onTap': () {
          if (widget.onTabChange != null) widget.onTabChange!(4);
        }},
      if (isAdmin)
        {'label': 'عضو جديد', 'icon': Icons.person_add_rounded, 'color': Colors.orangeAccent, 'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAddStudentScreen()))},
      if (isAdmin)
        {'label': 'المالية', 'icon': Icons.account_balance_wallet_rounded, 'color': Colors.green, 'onTap': () {
          if (widget.onTabChange != null) widget.onTabChange!(2);
        }},
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isWide ? 6 : 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemBuilder: (context, index) {
        return _renderActionBtn(context, actions[index], index);
      },
    );
  }

  Widget _renderActionBtn(BuildContext context, Map<String, dynamic> act, int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = act['color'] as Color;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.12 : 0.06),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: color.withValues(alpha: 0.15), width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: act['onTap'],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (act['color'] as Color).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: Icon(act['icon'], color: act['color'], size: 24),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 32,
                    child: Center(
                      child: Text(
                        act['label'],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.visible,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideY(begin: 0.1);
  }

  Future<void> _approveAllRequests(BuildContext context) async {
    final confirm = await PremiumDialogs.showAction(
      context, 
      'تفعيل جماعي ✅', 
      'هل أنت متأكد من الموافقة على جميع طلبات الانضمام المعلقة؟',
      btnText: 'تأكيد التفعيل',
    );
    if (confirm != true) return;

    setState(() => _isActionLoading = true);
    try {
      final currentEmail = Supabase.instance.client.auth.currentUser?.email ?? '';
      // Approve all pending users (profiles table)
      await Supabase.instance.client.from('profiles')
          .update({'is_approved': true})
          .eq('is_approved', false)
          .neq('email', currentEmail);

      AdminService().logAction(
        action: 'تفعيل جماعي للطلاب ✅',
        details: {'count': 'all pending students'},
      );

      if (mounted) {
        PremiumDialogs.showSuccess(context, 'تم تفعيل جميع الطلاب بنجاح! 🎉', title: 'عملية ناجحة');
      }
    } catch (e) {
      if (mounted) PremiumDialogs.showError(context, 'فشل التفعيل الجماعي: $e');
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _approveRequest(BuildContext context, String table, String pk, String id, String name) async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);
    try {
      final Map<String, dynamic> updateData = table == 'course_complaints' 
          ? {'status': 'resolved'} 
          : {'is_approved': true};
          
      await Supabase.instance.client.from(table).update(updateData).eq(pk, id);
      
      AdminService().logAction(
        action: table == 'course_complaints' ? 'حل شكوى ✅' : 'موافقة على طلب ✅',
        details: {'target_id': id, 'name': name, 'table': table},
      );
      
      if (mounted) {
        final successMsg = table == 'course_complaints' ? 'تم حل الشكوى بنجاح ✅' : 'تمت الموافقة على "$name" بنجاح! ✨';
        PremiumDialogs.showSuccess(context, successMsg, title: 'تم التنفيذ');
      }
    } catch (e) {
      if (mounted) {
        PremiumDialogs.showError(context, 'فشل تنفيذ العملية: $e');
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _rejectRequest(BuildContext context, String table, String pk, String id, String name) async {
    final confirm = await PremiumDialogs.showAction(
      context, 
      'تأكيد الحذف 🗑️', 
      'هل أنت متأكد من حذف طلب "$name"؟ لا يمكن التراجع عن هذه الخطوة.',
      btnText: 'حذف نهائي',
      btnColor: Colors.redAccent,
    );
    
    if (confirm != true) return;

    try {
      if (table == 'chat_groups') {
        await Supabase.instance.client.from(table).delete().eq(pk, id);
      }

      AdminService().logAction(
        action: 'رفض/حذف طلب 🗑️',
        details: {'target_id': id, 'name': name, 'table': table},
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحذف بنجاح')));
      }
    } catch (e) {
      if (context.mounted) {
        PremiumDialogs.showError(context, 'حدث خطأ أثناء الحذف: $e');
      }
    }
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'منذ لحظات';
    final date = DateTime.tryParse(timestamp.toString()) ?? DateTime.now();
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays > 0) return 'منذ ${difference.inDays} يوم';
    if (difference.inHours > 0) return 'منذ ${difference.inHours} ساعة';
    if (difference.inMinutes > 0) return 'منذ ${difference.inMinutes} دقيقة';
    return 'قبل قليل';
  }

  void _showAddUrgentAlert(BuildContext context) {
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.bolt_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('إرسال إشعار جماعي 🚀', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, decoration: const InputDecoration(labelText: 'عنوان التنبيه', hintText: 'مثلاً: تأجيل المحاضرة')),
            const SizedBox(height: 12),
            TextField(controller: messageController, maxLines: 3, decoration: const InputDecoration(labelText: 'نص التنبيه', hintText: 'اكتب التفاصيل هنا...')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          StatefulBuilder(
            builder: (context, setDialogState) => ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: _isActionLoading ? null : () async {
                if (titleController.text.isNotEmpty && messageController.text.isNotEmpty) {
                  setDialogState(() => _isActionLoading = true);
                  setState(() => _isActionLoading = true);
                  try {
                    await AnnouncementService().sendAnnouncement(
                      title: titleController.text.trim(),
                      message: messageController.text.trim(),
                    );
                    if (context.mounted) {
                       Navigator.pop(context);
                       showSuccessSnackBar(context, 'تم بث التنبيه العاجل لجميع الطلاب! 🚀');
                    }
                  } catch (e) {
                    if (context.mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
                  } finally {
                    setDialogState(() => _isActionLoading = false);
                    if (mounted) setState(() => _isActionLoading = false);
                  }
                }
              },
              child: _isActionLoading 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('إرسال الإشعار الآن'),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddAnnouncement(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('نشر خبر جديد 📢', style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(controller: controller, maxLength: 200, decoration: const InputDecoration(hintText: 'اكتب نص الإعلان...')),
        actions: [
          TextButton(onPressed: () { controller.dispose(); Navigator.pop(context); }, child: const Text('إلغاء')),
          StatefulBuilder(
            builder: (context, setDialogState) => ElevatedButton(
              onPressed: _isActionLoading ? null : () async {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  setDialogState(() => _isActionLoading = true);
                  setState(() => _isActionLoading = true);
                  try {
                    await AnnouncementService().sendAnnouncement(
                      title: 'إعلان عام',
                      message: text,
                    );
                    if (context.mounted) {
                      Navigator.pop(context);
                      showSuccessSnackBar(context, 'تم نشر الخبر بنجاح! 📢');
                    }
                  } catch (e) {
                    if (context.mounted) showErrorSnackBar(context, 'فشل النشر: $e');
                  } finally {
                    setDialogState(() => _isActionLoading = false);
                    if (mounted) setState(() => _isActionLoading = false);
                  }
                }
              },
              child: _isActionLoading 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('نشر الآن'),
            ),
          ),
        ],
      ),
    );
  }
}
