import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

class WatermarkState {
  final double top;
  final double left;
  final double opacity;
  WatermarkState(this.top, this.left, this.opacity);
}

class DynamicWatermark extends StatefulWidget {
  final Widget child;
  final String studentName;
  final String? studentPhone;
  const DynamicWatermark({super.key, required this.child, required this.studentName, this.studentPhone});

  @override
  State<DynamicWatermark> createState() => _DynamicWatermarkState();
}

class _DynamicWatermarkState extends State<DynamicWatermark> {
  late final ValueNotifier<WatermarkState> _watermarkNotifier;
  Timer? _timer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _watermarkNotifier = ValueNotifier(WatermarkState(100, 100, 0.3));
    
    // تأخير البدء لضمان وجود السياق (Context) لحساب الحجم
    WidgetsBinding.instance.addPostFrameCallback((_) => _startTimer());
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (!mounted) return;
      
      final size = MediaQuery.of(context).size;
      // [PERFORMANCE] نقوم بتغيير القيمة فقط دون إعادة بناء الـ Stack بالكامل
      _watermarkNotifier.value = WatermarkState(
        _random.nextDouble() * (size.height - 100).clamp(0, size.height),
        _random.nextDouble() * (size.width - 150).clamp(0, size.width),
        _random.nextDouble() * 0.2 + 0.2,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watermarkNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final watermarkText = '${widget.studentName}${widget.studentPhone != null ? " • ${widget.studentPhone}" : ""}';
    
    return Stack(
      children: [
        widget.child, 
        IgnorePointer(
          child: ValueListenableBuilder<WatermarkState>(
            valueListenable: _watermarkNotifier,
            builder: (context, state, _) {
              return AnimatedPositioned(
                duration: const Duration(seconds: 3),
                top: state.top,
                left: state.left,
                child: AnimatedOpacity(
                  duration: const Duration(seconds: 3),
                  opacity: state.opacity,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Text(
                      '🔒 $watermarkText',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        shadows: const [
                          Shadow(color: Colors.black54, blurRadius: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
