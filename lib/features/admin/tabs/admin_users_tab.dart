import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../common/chat_screen.dart';
import '../screens/user_detail_screen.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import '../screens/admin_add_student_screen.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import '../../chat/community_chat_tab.dart';

// 🏛️ Models & Enums
enum RiskLevel { low, medium, high, critical }

class AdminStatusColors {
  static const success = Color(0xFF10B981);
  static const danger = Color(0xFFEF4444);
  static const warning = Color(0xFFF59E0B);
  static const info = Color(0xFF3B82F6);
}

class UserLogicEngine {
  static Map<String, dynamic> calculateRisk(Map<String, dynamic> u) {
    int violations = u['violations_count'] ?? 0;
    int reports = u['reports_count'] ?? 0;
    double score = (violations * 25.0) + (reports * 10.0);
    RiskLevel level = RiskLevel.low;
    Color color = AdminStatusColors.success;
    if (score > 80) { level = RiskLevel.critical; color = AdminStatusColors.danger; }
    else if (score > 50) { level = RiskLevel.high; color = AdminStatusColors.warning; }
    else if (score > 20) { level = RiskLevel.medium; color = Colors.yellow; }
    return {'score': score.clamp(0, 100), 'level': level, 'color': color};
  }

  static bool isOnline(String? lastSeen) {
    if (lastSeen == null) return false;
    final dt = DateTime.tryParse(lastSeen);
    if (dt == null) return false;
    return DateTime.now().difference(dt).inMinutes < 5;
  }
}
class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> with SingleTickerProviderStateMixin {
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  late TabController _tabController;
  final List<String> _tabLabels = ['الطلاب 👨‍🎓', 'المدرسين 👨‍🏫', 'المعلقين ⏳'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: _buildAppBar(isDark, bgColor),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAddStudentScreen())),
          backgroundColor: AppTheme.primaryColor,
          elevation: 10,
          icon: const Icon(Icons.person_add_rounded, color: Colors.white),
          label: const Text('إضافة عضو جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _UsersListView(role: 'student', query: _searchQuery),
            _UsersListView(role: 'teacher', query: _searchQuery),
            _UsersListView(role: null, query: _searchQuery, onlyPending: true),
          ],
        ),
      ),
    );
  }

  Widget _buildTabWithBadge(String label, String? role, {bool onlyPending = false}) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('profiles').stream(primaryKey: ['id']).map((data) {
        final String currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';
        return data.where((d) {
          if (d['id'] == currentUid) return false;
          if (onlyPending) return d['is_approved'] == false;
          return d['role'] == role && d['is_approved'] == true;
        }).toList();
      }),
      builder: (context, snapshot) {
        final count = snapshot.data?.length ?? 0;
        return Tab(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: const TextStyle(fontSize: 12)),
              if (count > 0 && onlyPending) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark, Color bgColor) {
    return AppBar(
      backgroundColor: bgColor, 
      elevation: 0, 
      toolbarHeight: 90,
      centerTitle: true,
      title: _isSearching
          ? Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'ابحث بالاسم، الهاتف، أو البريد...', 
                  border: InputBorder.none,
                  hintStyle: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
              ),
            )
          : Column(
              children: [
                const Text('إدارة الكوادر والمجتمع 👥', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                Text('تحكم في حسابات الطلاب والمعلمين', style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.black38, fontWeight: FontWeight.bold)),
              ],
            ),
      actions: [
        IconButton(
          icon: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded, color: AppTheme.primaryColor),
          onPressed: () => setState(() { _isSearching = !_isSearching; if (!_isSearching) _searchQuery = ''; _searchCtrl.clear(); }),
        ),
        const SizedBox(width: 8),
      ],
      bottom: TabBar(
        controller: _tabController,
        indicatorColor: AppTheme.primaryColor,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: AppTheme.primaryColor,
        unselectedLabelColor: Colors.grey,
        tabs: [
          _buildTabWithBadge('الطلاب 👨‍🎓', 'student'),
          _buildTabWithBadge('المدرسين 👨‍🏫', 'teacher'),
          _buildTabWithBadge('المعلقين ⏳', null, onlyPending: true),
        ],
      ),
    );
  }
}

class _UsersListView extends StatelessWidget {
  final String? role; final String query; final bool onlyPending;
  const _UsersListView({this.role, required this.query, this.onlyPending = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sb = Supabase.instance.client;

    final filterBuilder = sb.from('profiles').stream(primaryKey: ['id']);
    SupabaseStreamBuilder stream;
    
    if (role != null) {
      stream = filterBuilder.eq('role', role!);
    } else {
      stream = filterBuilder;
    }

    return Center(
      child: SizedBox(
        width: MediaQuery.of(context).size.width > 1200 ? 1100 : MediaQuery.of(context).size.width,
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: stream.order('name', ascending: true),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
            if (snapshot.hasError) return Center(child: Text('خطأ: ${snapshot.error}'));
            
            var docs = snapshot.data ?? [];
    
            // ✅ استثناء المستخدم الحالي من القائمة (لا يمكن للآدمن إدارة نفسه)
            final String currentUid = sb.auth.currentUser?.id ?? '';
            docs = docs.where((d) => d['id'] != currentUid).toList();
    
            if (onlyPending) {
              docs = docs.where((d) => (d['is_approved'] == false)).toList();
            }
            
            if (query.isNotEmpty) {
              final q = query.toLowerCase();
              docs = docs.where((d) {
                final name = (d['name'] ?? '').toString().toLowerCase();
                final phone = (d['phone'] ?? '').toString().toLowerCase();
                final email = (d['email'] ?? '').toString().toLowerCase();
                return name.contains(q) || phone.contains(q) || email.contains(q);
              }).toList();
            }
    
            if (docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.people_outline_rounded, size: 80, color: Colors.grey.withValues(alpha: 0.2)),
                    const SizedBox(height: 16),
                    const Text('لا توجد نتائج مطابقة حالياً', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                  ],
                ),
              );
            }
            
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 100),
              physics: const BouncingScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 3 : (MediaQuery.of(context).size.width > 800 ? 2 : 1),
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: MediaQuery.of(context).size.width > 800 ? 2.8 : 2.4,
              ),
              itemCount: docs.length,
              itemBuilder: (context, i) => _UserCard(data: docs[i], isDark: isDark, index: i),
            );
          },
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> data; final bool isDark; final int index;
  const _UserCard({required this.data, required this.isDark, required this.index});

  @override
  Widget build(BuildContext context) {
    final name = data['name'] ?? 'بدون اسم';
    final isApproved = data['is_approved'] ?? false;
    final isFrozen = data['is_frozen'] ?? false;
    final id = data['id'];
    final year = data['year'] ?? 'غير محدد';
    
    final riskData = UserLogicEngine.calculateRisk(data);
    final isOnline = UserLogicEngine.isOnline(data['last_seen']?.toString());
    
    Color statusColor = isFrozen ? Colors.redAccent : (isOnline ? Colors.greenAccent : Colors.grey.shade400);
    bool shouldPulse = isOnline;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              top: -30, left: -30,
              child: Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [statusColor.withValues(alpha: 0.1), Colors.transparent],
                  ),
                ),
              ),
            ),
            
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserDetailScreen(uid: id, userData: data))),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          if (shouldPulse)
                            Container(
                              width: 68, height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 1.5),
                              ),
                            ).animate(onPlay: (c) => c.repeat()).scale(
                              begin: const Offset(1.0, 1.0), 
                              end: const Offset(1.2, 1.2), 
                              duration: 1.5.seconds, 
                              curve: Curves.easeInOut
                            ).fadeOut(),
                          
                          Container(
                            width: 58, height: 58,
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: statusColor.withValues(alpha: 0.5), width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: (data['photo_url'] != null && data['photo_url'].toString().startsWith('http'))
                                ? Image.network(data['photo_url'], fit: BoxFit.cover)
                                : Container(
                                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                                    child: Center(child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?', 
                                      style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 22))),
                                  ),
                            ),
                          ),
                          
                          Positioned(
                            bottom: 2, right: 2,
                            child: Container(
                              width: 14, height: 14,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                                border: Border.all(color: isDark ? AppTheme.surfaceDark : Colors.white, width: 2.5),
                                boxShadow: [
                                  if (shouldPulse) BoxShadow(color: statusColor.withValues(alpha: 0.5), blurRadius: 8, spreadRadius: 2)
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(width: 18),
                      
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(name, 
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: -0.5),
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                if (riskData['level'] != RiskLevel.low) ...[
                                  const SizedBox(width: 6),
                                  _riskBadge(riskData['level'], riskData['color']),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(year, style: TextStyle(fontSize: 10, color: isDark ? Colors.white54 : Colors.black54, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 8),
                                if (isFrozen) 
                                  const Text('❄️ مجمد', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _quickActionBtn(Icons.chat_bubble_outline_rounded, Colors.blue, () {
                             // Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(chatId: id, otherUserName: name)));
                             CommunityChatTab.openPrivateChat(context, id, name, data['photo_url']);
                          }),
                          const SizedBox(width: 8),
                          if (!isApproved)
                             _quickActionBtn(Icons.check_circle_rounded, Colors.green, () async {
                                try {
                                  await Supabase.instance.client.from('profiles').update({'is_approved': true}).eq('id', id);
                                  if (context.mounted) showSuccessSnackBar(context, 'تم تفعيل الحساب ✅');
                                } catch (e) {
                                  if (context.mounted) showErrorSnackBar(context, 'فشل التفعيل: $e');
                                }
                             })
                          else
                            _quickActionBtn(Icons.chevron_left_rounded, isDark ? Colors.white24 : Colors.grey.shade400, () {
                               Navigator.push(context, MaterialPageRoute(builder: (_) => UserDetailScreen(uid: id, userData: data)));
                            }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 40).ms).slideX(begin: 0.1, curve: Curves.easeOutQuad);
  }

  Widget _riskBadge(RiskLevel level, Color color) {
    String label = level == RiskLevel.critical ? 'حرج' : (level == RiskLevel.high ? 'عالي' : 'متوسط');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6), border: Border.all(color: color.withValues(alpha: 0.5), width: 0.5)),
      child: Text(label, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w900)),
    );
  }


  Widget _quickActionBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}
