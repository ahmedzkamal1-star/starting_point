import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  print('--- Testing Supabase Tables ---');
  final client = Supabase.instance.client;
  
  try {
    final groups = await client.from('chat_groups').select().limit(1);
    print('chat_groups works: $groups');
  } catch (e) {
    print('chat_groups error: $e');
  }

  try {
    final roles = await client.from('member_roles').select().limit(1);
    print('member_roles works: $roles');
  } catch (e) {
    print('member_roles error: $e');
  }

  try {
    final direct = await client.from('direct_chats').select().limit(1);
    print('direct_chats works: $direct');
  } catch (e) {
    print('direct_chats error: $e');
  }
}
