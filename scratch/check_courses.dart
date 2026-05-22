import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  // We can't run this directly, but we can check the logic.
  // The goal is to verify if courses exist.
  final res = await Supabase.instance.client.from('courses').select().limit(5);
  print('Courses found: ${res.length}');
  for (var c in res) {
    print('Course: ${c['title']}, is_published: ${c['is_published']}, teacher_id: ${c['teacher_id']}');
  }
}
