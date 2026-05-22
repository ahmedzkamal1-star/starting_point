import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/system_state_config.dart';
import 'system_state_screen.dart';

/// شاشة عدم الاتصال - (النسخة الاحترافية الموحدة)
class PremiumOfflineScreen extends StatelessWidget {
  final VoidCallback onRetry;
  
  const PremiumOfflineScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SystemStateScreen(
      config: SystemStateConfig.offline(onRetry: onRetry),
    );
  }
}

/// Advanced Offline Indicator Widget
class OfflineIndicator extends ConsumerWidget {
  final Widget child;
  
  const OfflineIndicator({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivity = Connectivity();
    
    return StreamBuilder<ConnectivityResult>(
      stream: connectivity.onConnectivityChanged,
      builder: (context, snapshot) {
        final isOffline = snapshot.data == ConnectivityResult.none;
        
        return Stack(
          children: [
            child,
            if (isOffline)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: Colors.orange,
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off, color: Colors.white, size: 16),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'أنت الآن في وضع عدم الاتصال - يمكنك الاستمرار في المذاكرة من الملفات المحملة',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
