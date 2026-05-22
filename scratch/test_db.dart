import 'package:supabase/supabase.dart';

void main() async {
  final supabaseUrl = 'https://gopolwcxcbmrxyyamuqv.supabase.co';
  final supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdvcG9sd2N4Y2Jtcnh5eWFtdXF2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzYyODI2NTUsImV4cCI6MjA5MTg1ODY1NX0.ufOqqo1DJsHgJODmjxH7p8ceoSZg02oyI5OrC0G1Pi0';

  final client = SupabaseClient(supabaseUrl, supabaseKey);

  print('1. Fetching targeting_nodes...');
  try {
    final response = await client.from('targeting_nodes').select();
    print('Fetch response length: ${response.length}');
    print('Fetched data: $response');
  } catch (e) {
    print('Error fetching: $e');
  }

  print('2. Trying to insert a test targeting node...');
  try {
    final insertResponse = await client.from('targeting_nodes').insert({
      'name': 'اختبار فئة رئيسية',
      'level': 0,
      'display_order': 0,
      'is_active': true,
    }).select().single();
    print('Insert response: $insertResponse');
  } catch (e) {
    print('Error inserting: $e');
  }
}
