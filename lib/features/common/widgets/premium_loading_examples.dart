import 'package:flutter/material.dart';
import 'premium_loading.dart';

// ═══════════════════════════════════════════════════════════════
// 📚 أمثلة عملية شاملة لـ PremiumLoading
// ═══════════════════════════════════════════════════════════════

class AllExamplesMainScreen extends StatelessWidget {
  const AllExamplesMainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final examples = [
      ('الاستخدام الأساسي', const BasicLoadingExample()),
      ('جميع الأنماط', const AllLoadingStylesExample()),
      ('التحكم الكامل', const FullCustomizationExample()),
      ('استخدام Extensions', const ExtensionMethodsExample()),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('أمثلة PremiumLoading')),
      body: ListView.builder(
        itemCount: examples.length,
        itemBuilder: (context, index) {
          return ListTile(
            title: Text(examples[index].$1),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => examples[index].$2)),
          );
        },
      ),
    );
  }
}

class BasicLoadingExample extends StatelessWidget {
  const BasicLoadingExample({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: PremiumLoading(message: 'جاري التحميل...')));
}

class AllLoadingStylesExample extends StatelessWidget {
  const AllLoadingStylesExample({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('جميع الأنماط')),
    body: ListView(
      children: LoadingStyle.values.map((s) => Column(
        children: [
          Text(s.name.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 120, child: Center(child: PremiumLoading(style: s, message: 'تحميل بنمط ${s.name}'))),
          const Divider(),
        ],
      )).toList(),
    ),
  );
}

class ExtensionMethodsExample extends StatelessWidget {
  const ExtensionMethodsExample({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: ElevatedButton(
      onPressed: () async {
        context.showPremiumLoading(message: 'انتظر 3 ثوانٍ...');
        await Future.delayed(const Duration(seconds: 3));
        if (context.mounted) context.hidePremiumLoading();
      },
      child: const Text('ابدأ التحميل عبر Extension'),
    )),
  );
}

class FullCustomizationExample extends StatelessWidget {
  const FullCustomizationExample({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: PremiumLoading(
      message: 'تحميل ملون ومخصص',
      primaryColor: Colors.orange,
      size: 100,
      style: LoadingStyle.pulse,
      textSize: 18,
    )),
  );
}
