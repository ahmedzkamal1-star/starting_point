import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';

class ManualExamDialog extends StatefulWidget {
  final Function(String quizId) onSaved;
  const ManualExamDialog({super.key, required this.onSaved});

  @override
  State<ManualExamDialog> createState() => _ManualExamDialogState();
}

class _ManualExamDialogState extends State<ManualExamDialog> {
  final _titleController = TextEditingController(text: 'اختبار الدرس / الوحدة');
  final _timeLimitController = TextEditingController(text: '10');
  final _passPercentageController = TextEditingController(text: '50');
  
  final List<Map<String, dynamic>> _questions = [];
  final List<String> _history = []; // For Undo functionality
  
  // Memory Management: Controller tracking
  final Map<int, TextEditingController> _questionControllers = {};
  final Map<int, List<TextEditingController>> _optionControllers = {};
  final Map<int, TextEditingController> _explanationControllers = {};
  
  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _timeLimitController.dispose();
    _passPercentageController.dispose();
    
    // Dispose all tracked controllers
    for (var c in _questionControllers.values) {
      c.dispose();
    }
    for (var list in _optionControllers.values) {
      for (var c in list) {
        c.dispose();
      }
    }
    for (var c in _explanationControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _saveToHistory() {
    final state = jsonEncode(_questions);
    if (_history.isEmpty || _history.last != state) {
      _history.add(state);
      if (_history.length > 20) _history.removeAt(0);
    }
  }

  void _undo() {
    if (_history.length < 2) return;
    _history.removeLast();
    final previousState = jsonDecode(_history.last) as List;
    setState(() {
      _questions.clear();
      for (var q in previousState) {
        _questions.add(Map<String, dynamic>.from(q));
      }
      _clearAllQuestionControllers();
    });
  }

  void _clearAllQuestionControllers() {
    for (var c in _questionControllers.values) c.dispose();
    for (var list in _optionControllers.values) {
      for (var c in list) c.dispose();
    }
    for (var c in _explanationControllers.values) c.dispose();
    _questionControllers.clear();
    _optionControllers.clear();
    _explanationControllers.clear();
  }

  void _addMCQ() {
    _saveToHistory();
    setState(() {
      _questions.add({
        'type': 'mcq',
        'text': '',
        'options': ['', '', '', ''],
        'correctOptionIndex': 0,
        'explanation': '',
      });
    });
  }

  void _addTrueFalse() {
    _saveToHistory();
    setState(() {
      _questions.add({
        'type': 'tf',
        'text': '',
        'options': ['صح', 'خطأ'],
        'correctOptionIndex': 0,
        'explanation': '',
      });
    });
  }

  Future<void> _exportQuiz() async {
    final quizData = {
      'title': _titleController.text,
      'time_limit': _timeLimitController.text,
      'pass_percentage': _passPercentageController.text,
      'questions': _questions,
    };
    final json = jsonEncode(quizData);
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ بيانات الاختبار للحافظة 📋'))
      );
    }
  }

  Future<void> _importQuiz() async {
    final data = await Clipboard.getData('text/plain');
    if (data?.text == null) return;
    try {
      final quizData = jsonDecode(data!.text!) as Map<String, dynamic>;
      _saveToHistory();
      setState(() {
        _titleController.text = quizData['title'] ?? '';
        _timeLimitController.text = quizData['time_limit']?.toString() ?? '10';
        _passPercentageController.text = quizData['pass_percentage']?.toString() ?? '50';
        _questions.clear();
        _questions.addAll(List<Map<String, dynamic>>.from(quizData['questions']));
        _clearAllQuestionControllers();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('بيانات غير صالحة للاستيراد ❌')));
      }
    }
  }

  Future<void> _saveQuiz() async {
    if (_questions.isEmpty) return;
    
    // Final Sync from controllers to Map before saving
    for (int i = 0; i < _questions.length; i++) {
      if (_questionControllers.containsKey(i)) {
        _questions[i]['text'] = _questionControllers[i]!.text;
      }
      if (_explanationControllers.containsKey(i)) {
        _questions[i]['explanation'] = _explanationControllers[i]!.text;
      }
      if (_optionControllers.containsKey(i)) {
        for (int j = 0; j < _optionControllers[i]!.length; j++) {
          _questions[i]['options'][j] = _optionControllers[i]![j].text;
        }
      }
    }

    setState(() => _isLoading = true);
    try {
      final quizId = const Uuid().v4();
      final timeLimit = int.tryParse(_timeLimitController.text) ?? 10;
      final passPercent = int.tryParse(_passPercentageController.text) ?? 50;
      
      await Supabase.instance.client.from('quizzes').insert({
        'id': quizId,
        'title': _titleController.text.trim(),
        'description': 'اختبار تعليمي',
        'time_limit_minutes': timeLimit,
        'pass_percentage': passPercent,
        'questions': _questions,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      widget.onSaved(quizId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('❌ Save Quiz Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Dialog.fullscreen(
        backgroundColor: Colors.transparent,
        child: Scaffold(
          backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
          body: Stack(
            children: [
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(isDark),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      child: Column(
                        children: [
                          _buildQuizSettingsCard(isDark),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('محتوى الاختبار (${_questions.length} أسئلة)', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                              Row(
                                children: [
                                  IconButton(icon: const Icon(Icons.undo), onPressed: _history.length > 1 ? _undo : null),
                                  IconButton(icon: const Icon(Icons.upload_file), onPressed: _importQuiz),
                                  IconButton(icon: const Icon(Icons.download), onPressed: _questions.isNotEmpty ? _exportQuiz : null),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_questions.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.note_add_rounded, size: 60, color: Colors.grey),
                            const SizedBox(height: 20),
                            const Text('ورقة الامتحان فارغة الآن 📝', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildQuestionCard(index, isDark),
                          childCount: _questions.length,
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              ),
              if (_isLoading) Container(color: Colors.black54, child: const Center(child: CircularProgressIndicator())),
            ],
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
          floatingActionButton: _buildPremiumToolbar(isDark),
        ),
      ),
    );
  }

  SliverAppBar _buildSliverAppBar(bool isDark) {
    return SliverAppBar(
      backgroundColor: Colors.transparent,
      expandedHeight: 80,
      pinned: true,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        if (_questions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ElevatedButton(
              onPressed: _saveQuiz,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('حفظ', style: TextStyle(color: Colors.white)),
            ),
          ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        title: Text('تصميم الاختبار 🚀', style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildQuizSettingsCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [AppTheme.surfaceDark, AppTheme.backgroundDark]
            : [Colors.white, const Color(0xFFF8FAFC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withValues(alpha: 0.3) : Colors.blue.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.settings_suggest_rounded, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text('الإعدادات الأساسية', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
            ],
          ),
          const SizedBox(height: 20),
          _buildPremiumTextField(controller: _titleController, label: 'عنوان الاختبار', icon: Icons.title_rounded, isDark: isDark),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildPremiumTextField(controller: _timeLimitController, label: 'الزمن (دقائق)', icon: Icons.timer_rounded, isDark: isDark)),
              const SizedBox(width: 16),
              Expanded(child: _buildPremiumTextField(controller: _passPercentageController, label: 'نسبة النجاح %', icon: Icons.percent_rounded, isDark: isDark)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumTextField({required TextEditingController controller, required String label, required IconData icon, required bool isDark}) {
    return TextField(
      controller: controller,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 20),
        filled: true,
        fillColor: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildQuestionCard(int index, bool isDark) {
    final q = _questions[index];
    bool isMCQ = q['type'] == 'mcq';
    
    _questionControllers[index] ??= TextEditingController(text: q['text'] as String);
    _explanationControllers[index] ??= TextEditingController(text: q['explanation'] as String? ?? '');
    if (isMCQ) {
      _optionControllers[index] ??= List.generate(4, (i) => TextEditingController(text: q['options'][i] as String));
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          BoxShadow(color: isDark ? Colors.black.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 5))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Text('سؤال ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                onPressed: () => setState(() {
                  _saveToHistory();
                  _questions.removeAt(index);
                  _clearAllQuestionControllers();
                })
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildPremiumTextField(controller: _questionControllers[index]!, label: 'نص السؤال', icon: Icons.help_outline_rounded, isDark: isDark),
          const SizedBox(height: 20),
          if (isMCQ) ...List.generate(4, (i) {
            final isCorrect = q['correctOptionIndex'] == i;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isCorrect ? Colors.green.withValues(alpha: 0.05) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isCorrect ? Colors.green.withValues(alpha: 0.3) : Colors.transparent),
              ),
              child: Row(
                children: [
                  Radio<int>(
                    value: i, 
                    groupValue: q['correctOptionIndex'], 
                    activeColor: Colors.green,
                    onChanged: (v) => setState(() { _saveToHistory(); q['correctOptionIndex'] = v; })
                  ),
                  Expanded(
                    child: TextField(
                      controller: _optionControllers[index]![i], 
                      style: TextStyle(fontSize: 13, color: isDark ? Colors.white : Colors.black87),
                      decoration: InputDecoration(
                        hintText: i == 0 ? 'الخيار (أ)' : i == 1 ? 'الخيار (ب)' : i == 2 ? 'الخيار (ج)' : 'الخيار (د)',
                        hintStyle: const TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                      )
                    )
                  ),
                ],
              ),
            );
          }) else Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() { _saveToHistory(); q['correctOptionIndex'] = 0; }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: q['correctOptionIndex'] == 0 ? Colors.green : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade100),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text('صح ✅', style: TextStyle(fontWeight: FontWeight.bold, color: q['correctOptionIndex'] == 0 ? Colors.white : Colors.grey)),
                    ),
                  )
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() { _saveToHistory(); q['correctOptionIndex'] = 1; }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: q['correctOptionIndex'] == 1 ? Colors.redAccent : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade100),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text('خطأ ❌', style: TextStyle(fontWeight: FontWeight.bold, color: q['correctOptionIndex'] == 1 ? Colors.white : Colors.grey)),
                    ),
                  )
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          _buildPremiumTextField(controller: _explanationControllers[index]!, label: 'شرح الإجابة (يظهر بعد الحل)', icon: Icons.lightbulb_outline_rounded, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildPremiumToolbar(bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white, 
        borderRadius: BorderRadius.circular(30), 
        boxShadow: [
          BoxShadow(color: isDark ? Colors.black.withValues(alpha: 0.5) : Colors.blue.withValues(alpha: 0.1), blurRadius: 20, offset: const Offset(0, 8))
        ],
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToolbarButton(Icons.list_alt_rounded, 'متعدد', _addMCQ, isDark),
          Container(height: 24, width: 1, color: Colors.grey.withValues(alpha: 0.3), margin: const EdgeInsets.symmetric(horizontal: 8)),
          _buildToolbarButton(Icons.fact_check_rounded, 'صح/خطأ', _addTrueFalse, isDark),
        ],
      ),
    );
  }

  Widget _buildToolbarButton(IconData icon, String label, VoidCallback onTap, bool isDark) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppTheme.primaryColor),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
