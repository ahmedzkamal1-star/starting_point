import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/calendar_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

/// شاشة التقويم الدراسي المتطورة (Premium Academic Calendar)
class AcademicCalendarScreen extends ConsumerStatefulWidget {
  const AcademicCalendarScreen({super.key});

  @override
  ConsumerState<AcademicCalendarScreen> createState() => _AcademicCalendarScreenState();
}

class _AcademicCalendarScreenState extends ConsumerState<AcademicCalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('خطتي الدراسية 🗓️', style: TextStyle(fontWeight: FontWeight.bold)),
          elevation: 0,
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          foregroundColor: isDark ? Colors.white : Colors.black,
        ),
        body: Column(
          children: [
            _buildCalendar(isDark),
            const SizedBox(height: 16),
            _buildHeader(isDark),
            Expanded(child: _buildEventList(isDark)),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showAddEventDialog,
          backgroundColor: AppTheme.primaryColor,
          elevation: 5,
          icon: const Icon(Icons.add_task_rounded, color: Colors.white),
          label: const Text('مهمة جديدة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ).animate().scale(delay: 400.ms, curve: Curves.easeOutBack),
      ),
    );
  }

  Widget _buildCalendar(bool isDark) {
    return Container(
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 20)],
      ),
      child: TableCalendar(
        locale: 'ar_SA',
        firstDay: DateTime.utc(2024, 1, 1),
        lastDay: DateTime.utc(2030, 12, 31),
        focusedDay: _focusedDay,
        calendarFormat: _calendarFormat,
        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
        onDaySelected: (selectedDay, focusedDay) {
          setState(() {
            _selectedDay = selectedDay;
            _focusedDay = focusedDay;
          });
        },
        onFormatChanged: (format) {
          setState(() => _calendarFormat = format);
        },
        eventLoader: (day) {
          final service = ref.read(calendarServiceProvider);
          final events = ref.watch(calendarEventsProvider);
          return events[service.normalizeDate(day)] ?? [];
        },
        calendarStyle: CalendarStyle(
          todayDecoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.2), shape: BoxShape.circle),
          todayTextStyle: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
          selectedDecoration: const BoxDecoration(
            gradient: LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF818CF8)]),
            shape: BoxShape.circle,
          ),
          markerDecoration: const BoxDecoration(color: Colors.pinkAccent, shape: BoxShape.circle),
          outsideDaysVisible: false,
          defaultTextStyle: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
          weekendTextStyle: const TextStyle(color: Colors.redAccent),
        ),
        headerStyle: const HeaderStyle(
          formatButtonVisible: false,
          titleCentered: true,
          titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    ).animate().fadeIn().slideY(begin: -0.05);
  }

  Widget _buildHeader(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'مهام اليوم المحددة ✨',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Text(
              '${_selectedDay?.day}/${_selectedDay?.month}',
              style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventList(bool isDark) {
    final day = _selectedDay ?? _focusedDay;
    final service = ref.read(calendarServiceProvider);
    final eventsMap = ref.watch(calendarEventsProvider);
    final key = service.normalizeDate(day);
    final events = eventsMap[key] ?? [];

    if (events.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today_rounded, size: 60, color: Colors.grey.withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            const Text('لا توجد مهام حيوية لهذا اليوم', style: TextStyle(color: Colors.grey)),
          ],
        ),
      ).animate().fadeIn();
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        final Color typeColor = event['type'] == 'exam' ? Colors.redAccent : (event['type'] == 'homework' ? Colors.orange : Colors.green);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: typeColor.withValues(alpha: 0.1)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: typeColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(15)),
              child: Icon(
                event['type'] == 'exam' ? Icons.warning_rounded : (event['type'] == 'homework' ? Icons.edit_calendar_rounded : Icons.menu_book_rounded),
                color: typeColor,
              ),
            ),
            title: Text(event['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            subtitle: Row(
              children: [
                Icon(Icons.access_time_rounded, size: 12, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(event['time'], style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
              ],
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 20),
              onPressed: () {
                final service = ref.read(calendarServiceProvider);
                ref.read(calendarEventsProvider.notifier).update((state) => 
                  service.removeEvent(state, day, index)
                );
                showSuccessSnackBar(context, 'تم حذف المهمة');
              },
            ),
          ),
        ).animate().fadeIn(delay: (index * 100).ms).slideX(begin: 0.1);
      },
    );
  }

  void _showAddEventDialog() {
    final controller = TextEditingController();
    String selectedType = 'study';
    
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: ui.TextDirection.rtl,
        child: StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text('إضافة مهمة جديدة 📝', style: TextStyle(fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: 'مثلاً: مراجعة لغة عربية',
                    filled: true,
                    fillColor: Colors.grey.withValues(alpha: 0.05),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.grey.withValues(alpha: 0.05),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'study', child: Text('مذاكرة 📖')),
                    DropdownMenuItem(value: 'homework', child: Text('واجب 📝')),
                    DropdownMenuItem(value: 'exam', child: Text('امتحان ⚡')),
                  ],
                  onChanged: (val) => setState(() => selectedType = val!),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.isNotEmpty) {
                    final service = ref.read(calendarServiceProvider);
                    ref.read(calendarEventsProvider.notifier).update((state) => 
                      service.addEvent(state, _selectedDay ?? _focusedDay, {
                        'title': controller.text,
                        'type': selectedType,
                        'time': '${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                      })
                    );
                    Navigator.pop(context);
                    showSuccessSnackBar(this.context, 'تمت الإضافة بنجاح ✨');
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('حفظ المهمة', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
