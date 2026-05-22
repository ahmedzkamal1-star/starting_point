import 'package:flutter_riverpod/flutter_riverpod.dart';

class CalendarService {
  /// [V2 Architecture] تحويل التاريخ إلى مفتاح نصي ثابت (yyyy-MM-dd)
  /// هذا يحل مشكلة مقارنة الـ DateTime في الـ Maps
  String normalizeDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  /// [V2 Architecture] إضافة مهمة بشكل آمن
  Map<String, List<Map<String, dynamic>>> addEvent(
    Map<String, List<Map<String, dynamic>>> currentEvents,
    DateTime date,
    Map<String, dynamic> event,
  ) {
    final key = normalizeDate(date);
    final updatedEvents = Map<String, List<Map<String, dynamic>>>.from(currentEvents);
    updatedEvents[key] = [...(updatedEvents[key] ?? []), event];
    return updatedEvents;
  }

  /// [V2 Architecture] حذف مهمة بشكل آمن
  Map<String, List<Map<String, dynamic>>> removeEvent(
    Map<String, List<Map<String, dynamic>>> currentEvents,
    DateTime date,
    int index,
  ) {
    final key = normalizeDate(date);
    if (!currentEvents.containsKey(key)) return currentEvents;
    
    final updatedEvents = Map<String, List<Map<String, dynamic>>>.from(currentEvents);
    final list = List<Map<String, dynamic>>.from(updatedEvents[key]!);
    
    if (index >= 0 && index < list.length) {
      list.removeAt(index);
      updatedEvents[key] = list;
    }
    
    return updatedEvents;
  }
}

final calendarServiceProvider = Provider<CalendarService>((ref) => CalendarService());

// StateProvider لإدارة مهام التقويم بشكل تفاعلي
final calendarEventsProvider = StateProvider<Map<String, List<Map<String, dynamic>>>>((ref) {
  final service = ref.watch(calendarServiceProvider);
  final today = DateTime.now();
  
  // بيانات افتراضية أولية
  return {
    service.normalizeDate(today): [
      {'title': 'مراجعة تفاضل مكثفة 📗', 'type': 'study', 'time': '10:00 AM'},
      {'title': 'امتحان فيزياء تجريبى ⚡', 'type': 'exam', 'time': '02:00 PM'},
    ],
    service.normalizeDate(today.add(const Duration(days: 2))): [
      {'title': 'حل واجب الكيمياء 🧪', 'type': 'homework', 'time': '04:00 PM'},
    ],
  };
});
