import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

/// العلامة المائية المتحركة (Dynamic Watermark)
///
/// تعرض اسم الطالب بشكل عشوائي فوق مشغل الفيديو بحيث تتحرك باستمرار
/// مما يجعل تسجيل الشاشة عديم الفائدة لأنها تكشف هوية المسجل.
class DynamicWatermark extends StatefulWidget {
  final String studentName;
  final Widget child;

  const DynamicWatermark({
    super.key,
    required this.studentName,
    required this.child,
  });

  @override
  State<DynamicWatermark> createState() => _DynamicWatermarkState();
}

class _DynamicWatermarkState extends State<DynamicWatermark> {
  double _top = 20;
  double _left = 20;
  double _opacity = 0.3;
  Timer? _timer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        setState(() {
          _top = _random.nextDouble() * 0.7; 
          _left = _random.nextDouble() * 0.6; 
          _opacity = 0.15 + (_random.nextDouble() * 0.1); 
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        // طبقة 1: الشبكة المتكررة الثابتة (أكثر أماناً)
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.08, // شفافية منخفضة جداً لعدم الإزعاج
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 2,
                ),
                itemBuilder: (context, index) => Center(
                  child: Transform.rotate(
                    angle: -0.2,
                    child: Text(
                      widget.studentName,
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w300, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // طبقة 2: العلامة المائية المتحركة
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 1000),
                      curve: Curves.easeInOut,
                      top: _top * constraints.maxHeight,
                      left: _left * constraints.maxWidth,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 1000),
                        opacity: _opacity,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            widget.studentName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
