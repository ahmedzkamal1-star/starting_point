import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/core/theme/app_theme.dart';

class InviteCodeManagementDialog extends StatefulWidget {
  final String courseId;
  final String courseTitle;

  const InviteCodeManagementDialog({
    super.key,
    required this.courseId,
    required this.courseTitle,
  });

  @override
  State<InviteCodeManagementDialog> createState() => _InviteCodeManagementDialogState();
}

class _InviteCodeManagementDialogState extends State<InviteCodeManagementDialog> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  List<Map<String, dynamic>> _codes = [];
  
  final _countController = TextEditingController(text: '10');
  final _maxUsesController = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _fetchCodes();
  }

  Future<void> _fetchCodes() async {
    setState(() => _isLoading = true);
    try {
      final res = await _supabase
          .from('course_invites')
          .select()
          .eq('course_id', widget.courseId)
          .order('created_at', ascending: false);
      
      setState(() => _codes = List<Map<String, dynamic>>.from(res));
    } catch (e) {
      debugPrint('❌ Error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  String _generateRandomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure(); // ✅ Cryptographically Secure
    String code = Iterable.generate(8, (i) => chars[rnd.nextInt(chars.length)]).join();
    return '1PX-${code.substring(0, 4)}-${code.substring(4)}'; // ✅ Rebranded to 1PX
  }

  Future<void> _generateCodes() async {
    final count = int.tryParse(_countController.text) ?? 1;
    final maxUses = int.tryParse(_maxUsesController.text) ?? 1;
    
    setState(() => _isLoading = true);
    try {
      final List<Map<String, dynamic>> newCodes = [];
      for (int i = 0; i < count; i++) {
        newCodes.add({
          'course_id': widget.courseId,
          'code': _generateRandomCode(),
          'max_uses': maxUses,
          'current_uses': 0,
          'is_active': true,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      await _supabase.from('course_invites').insert(newCodes);
      await _fetchCodes();
    } catch (e) {
      debugPrint('❌ Gen Error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteCode(String id) async {
    try {
      await _supabase.from('course_invites').delete().eq('id', id);
      await _fetchCodes();
    } catch (e) {
      debugPrint('❌ Delete Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('أكواد الوصول 🔐'),
          actions: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))],
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text('كورس: ${widget.courseTitle}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: TextField(controller: _countController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الأكواد'))),
                  const SizedBox(width: 12),
                  Expanded(child: TextField(controller: _maxUsesController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مرات الاستخدام'))),
                  const SizedBox(width: 12),
                  ElevatedButton(onPressed: _isLoading ? null : _generateCodes, child: const Text('توليد')),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: _isLoading && _codes.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _codes.length,
                      itemBuilder: (context, index) {
                        final code = _codes[index];
                        return ListTile(
                          title: Text(code['code'], style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
                          subtitle: Text('الاستخدام: ${code['current_uses']} / ${code['max_uses']}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: code['code']))),
                              IconButton(icon: const Icon(Icons.delete, size: 18, color: Colors.red), onPressed: () => _deleteCode(code['id'])),
                            ],
                          ),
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
}
