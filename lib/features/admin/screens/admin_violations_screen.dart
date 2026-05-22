import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'admin_security_screen.dart';

class AdminViolationsScreen extends StatefulWidget {
  final String? communityId; // اختياري: لو نعطيني community_id معين، يعرض مخالفات مجتمع واحد
  final String? communityName;

  const AdminViolationsScreen({
    super.key,
    this.communityId,
    this.communityName,
  });

  @override
  State<AdminViolationsScreen> createState() => _AdminViolationsScreenState();
}

class _AdminViolationsScreenState extends State<AdminViolationsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  List<Map<String, dynamic>> _violations = [];
  List<Map<String, dynamic>> _bans = [];
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  String? _selectedUserId;
  String? _selectedCommunityId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadViolations(),
      _loadBans(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadViolations() async {
    try {
      var query = Supabase.instance.client
          .from('violations')
          .select('*, profiles!violations_user_id_fkey(name, photo_url)')
          .eq('is_cleared', false);
      
      if (widget.communityId != null) {
        query = query.eq('community_id', widget.communityId!);
      }
      
      final data = await query.order('created_at', ascending: false);
      if (mounted) setState(() => _violations = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _loadBans() async {
    try {
      var query = Supabase.instance.client
          .from('bans')
          .select('*, profiles!bans_user_id_fkey(name, photo_url)')
          .eq('is_active', true);
      
      if (widget.communityId != null) {
        query = query.eq('community_id', widget.communityId!);
      }
      
      final data = await query.order('expires_at', ascending: true);
      if (mounted) setState(() => _bans = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  // ✅ [SECURITY] Search-based user loading to prevent mass data exposure
  Future<void> _searchUsers(String query) async {
    if (query.trim().isEmpty) { setState(() => _users = []); return; }
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('id, name, photo_url, role')
          .neq('role', 'admin')
          .ilike('name', '%${query.trim()}%')
          .limit(20);
      if (mounted) setState(() => _users = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  // ✅ [SECURITY] Atomic ban via RPC — updates bans + profiles in one transaction
  Future<void> _banUser(String userId, String userName, Duration duration, String reason) async {
    try {
      await Supabase.instance.client.rpc('ban_user_v1', params: {
        'p_user_id': userId,
        'p_community_id': widget.communityId,
        'p_reason': reason,
        'p_duration_hours': duration.inHours,
      });
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم حظر $userName بنجاح ✅');
        _loadBans();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل الحظر');
    }
  }

  // ✅ [SECURITY] Atomic unban via RPC
  Future<void> _unbanUser(String banId, String userId, String userName) async {
    try {
      await Supabase.instance.client.rpc('unban_user_v1', params: {
        'p_ban_id': banId,
        'p_user_id': userId,
      });
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم رفع الحظر عن $userName ✅');
        _loadBans();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل رفع الحظر');
    }
  }

  Future<void> _clearUserViolations(String userId, String userName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح المخالفات'),
        content: Text('هل أنت متأكد من مسح جميع مخالفات $userName؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    
    if (confirm != true) return;
    
    try {
      // ✅ [SECURITY] Soft Delete — preserve violation history for auditing
      var query = Supabase.instance.client
          .from('violations')
          .update({'is_cleared': true})
          .eq('user_id', userId);
      
      if (widget.communityId != null) {
        query = query.eq('community_id', widget.communityId!);
      }
      
      await query;
      
      if (mounted) {
        showSuccessSnackBar(context, 'تم مسح مخالفات $userName ✅');
        _loadViolations();
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'فشل المسح: $e');
    }
  }

  void _showBanDialog(Map<String, dynamic> user) {
    final reasonCtrl = TextEditingController();
    Duration selectedDuration = const Duration(hours: 1);
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              top: 20,
              left: 20,
              right: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('حظر مستخدم 🚫', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'سبب الحظر',
                    hintText: 'مثال: تكرار إرسال روابط',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('مدة الحظر:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('ساعة'),
                        selected: selectedDuration == const Duration(hours: 1),
                        onSelected: (_) => setSheetState(() => selectedDuration = const Duration(hours: 1)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('يوم'),
                        selected: selectedDuration == const Duration(days: 1),
                        onSelected: (_) => setSheetState(() => selectedDuration = const Duration(days: 1)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('أسبوع'),
                        selected: selectedDuration == const Duration(days: 7),
                        onSelected: (_) => setSheetState(() => selectedDuration = const Duration(days: 7)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _banUser(
                            user['id'],
                            user['name'] ?? 'المستخدم',
                            selectedDuration,
                            reasonCtrl.text.isNotEmpty ? reasonCtrl.text : 'حظر بواسطة الأدمن',
                          );
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        child: const Text('حظر', style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  String _getViolationTypeIcon(String type) {
    switch (type) {
      case 'banned_word': return '🔞';
      case 'link': return '🔗';
      case 'phone': return '📞';
      case 'spam': return '📨';
      default: return '⚠️';
    }
  }

  String _getViolationTypeName(String type) {
    switch (type) {
      case 'banned_word': return 'كلمات ممنوعة';
      case 'link': return 'روابط خارجية';
      case 'phone': return 'أرقام هواتف';
      case 'spam': return 'تكرار/سبام';
      default: return 'مخالفة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            widget.communityName != null 
                ? 'إدارة مخالفات ${widget.communityName}' 
                : 'إدارة المخالفات والحظر 👑',
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.security_rounded),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminSecurityScreen()),
                );
              },
              tooltip: 'إعدادات الأمان',
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: '📋 المخالفات', icon: Icon(Icons.warning_rounded)),
              Tab(text: '🚫 المحظورين', icon: Icon(Icons.block_rounded)),
              Tab(text: '👥 المستخدمين', icon: Icon(Icons.people_rounded)),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildViolationsTab(isDark),
                  _buildBansTab(isDark),
                  _buildUsersTab(isDark),
                ],
              ),
        floatingActionButton: null,
      ),
    );
  }

  Widget _buildViolationsTab(bool isDark) {
    if (_violations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, size: 64, color: Colors.green.withValues(alpha: 0.3)),
            const SizedBox(height: 16),
            const Text('لا توجد مخالفات مسجلة', style: TextStyle(fontSize: 16)),
            const Text('النظام يعمل بشكل طبيعي ✅', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _violations.length,
      itemBuilder: (context, index) {
        final v = _violations[index];
        final user = v['profiles'] as Map<String, dynamic>?;
        final userName = user?['name'] ?? 'مستخدم';
        final userPhoto = user?['photo_url'];
        final type = v['violation_type'] ?? 'unknown';
        
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: userPhoto != null ? CachedNetworkImageProvider(userPhoto) : null,
              child: userPhoto == null ? Text(userName.isNotEmpty ? userName[0] : '?') : null,
            ),
            title: Text(
              '$userName ${_getViolationTypeIcon(type)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v['message'] ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_getViolationTypeName(type)} • ${_formatDate(v['created_at'])}',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
            trailing: PopupMenuButton(
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'ban', child: Text('🚫 حظر هذا المستخدم')),
                const PopupMenuItem(value: 'clear', child: Text('🗑️ مسح مخالفات هذا المستخدم')),
              ],
              onSelected: (value) async {
                if (value == 'ban') {
                  _showBanDialog({'id': v['user_id'], 'name': userName});
                } else if (value == 'clear') {
                  await _clearUserViolations(v['user_id'], userName);
                }
              },
            ),
          ),
        ).animate().fadeIn(delay: (index * 30).ms).slideX(begin: 0.05);
      },
    );
  }

  Widget _buildBansTab(bool isDark) {
    if (_bans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified_user_rounded, size: 64, color: Colors.green.withValues(alpha: 0.3)),
            const SizedBox(height: 16),
            const Text('لا يوجد أعضاء محظورين حالياً', style: TextStyle(fontSize: 16)),
            const Text('النظام آمن ✅', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _bans.length,
      itemBuilder: (context, index) {
        final ban = _bans[index];
        final user = ban['profiles'] as Map<String, dynamic>?;
        final userName = user?['name'] ?? 'مستخدم';
        final userPhoto = user?['photo_url'];
        
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: Colors.red.withValues(alpha: 0.05),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: userPhoto != null ? CachedNetworkImageProvider(userPhoto) : null,
              child: userPhoto == null ? Text(userName.isNotEmpty ? userName[0] : '?') : null,
              backgroundColor: Colors.red.withValues(alpha: 0.1),
            ),
            title: Text(userName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('السبب: ${ban['reason'] ?? "غير محدد"}', style: const TextStyle(fontSize: 12)),
                Text('ينتهي: ${_formatDate(ban['expires_at'])}', style: TextStyle(fontSize: 11, color: Colors.red)),
              ],
            ),
            trailing: IconButton(
              icon: const Icon(Icons.verified_rounded, color: Colors.green),
              onPressed: () => _unbanUser(ban['id'].toString(), ban['user_id'], userName),
              tooltip: 'رفع الحظر',
            ),
          ),
        );
      },
    );
  }

  Widget _buildUsersTab(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'ابحث عن مستخدم بالاسم...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (val) => _searchUsers(val),
          ),
        ),
        if (_users.isEmpty)
          const Expanded(child: Center(child: Text('اكتب اسم المستخدم للبحث عنه 🔍')))
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _users.length,
              itemBuilder: (context, index) {
                final user = _users[index];
                final userName = user['name'] ?? 'مستخدم';
                final userPhoto = user['photo_url'];
                
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundImage: userPhoto != null ? CachedNetworkImageProvider(userPhoto) : null,
                      child: userPhoto == null ? Text(userName.isNotEmpty ? userName[0] : '?') : null,
                    ),
                    title: Text(userName),
                    subtitle: Text('دور: ${user['role'] ?? "طالب"}'),
                    trailing: PopupMenuButton(
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'ban', child: Text('🚫 حظر المستخدم')),
                        const PopupMenuItem(value: 'violations', child: Text('📋 عرض المخالفات')),
                      ],
                      onSelected: (value) {
                        if (value == 'ban') {
                          _showBanDialog(user);
                        } else if (value == 'violations') {
                          _showUserViolations(user);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _showUserViolations(Map<String, dynamic> user) {
    final userViolations = _violations.where((v) => v['user_id'] == user['id']).toList();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (ctx, scrollCtrl) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text('مخالفات ${user['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              if (userViolations.isEmpty)
                const Expanded(child: Center(child: Text('لا توجد مخالفات لهذا المستخدم'))),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: userViolations.length,
                  itemBuilder: (ctx, i) {
                    final v = userViolations[i];
                    return ListTile(
                      leading: Text(_getViolationTypeIcon(v['violation_type'] ?? '')),
                      title: Text(_getViolationTypeName(v['violation_type'] ?? '')),
                      subtitle: Text(v['message'] ?? ''),
                      trailing: Text(_formatDate(v['created_at']), style: const TextStyle(fontSize: 10)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(dynamic dateTime) {
    if (dateTime == null) return '';
    try {
      final d = DateTime.parse(dateTime.toString()).toLocal();
      final now = DateTime.now();
      final diff = now.difference(d);
      
      if (diff.inMinutes < 1) return 'الآن';
      if (diff.inHours < 1) return 'منذ ${diff.inMinutes} دقيقة';
      if (diff.inDays < 1) return 'منذ ${diff.inHours} ساعة';
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return '';
    }
  }
}
