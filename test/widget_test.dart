import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:one_pixel/main.dart';

void main() {
  testWidgets('One Pixel App Smoke Test', (WidgetTester tester) async {
    // 1. Initialize Supabase with dummy values for the test environment
    // This prevents the app from crashing when calling Supabase.instance
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      anonKey: 'test-key',
    );

    // 2. Build our app and trigger a frame.
    // Wrap with ProviderScope as OnePixelApp uses Riverpod
    await tester.pumpWidget(const ProviderScope(child: OnePixelApp()));

    // 3. Trigger a frame to allow initState to run
    await tester.pump();

    // 4. Verify that the app title or splash screen text is present.
    // Since it's a real app, it doesn't have the default counter widgets.
    // We search for 'One Pixel' which is in the MaterialApp title and SplashScreen footer.
    expect(find.textContaining('One Pixel'), findsOneWidget);
  });
}
