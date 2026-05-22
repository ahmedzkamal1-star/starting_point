import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// ── Offline Mode Provider ──
/// يدير حالة الاتصال بالشبكة ويوفر معلومات عن ما إذا كان التطبيق متصلاً أم لا

final offlineModeProvider = StreamProvider<bool>((ref) {
  final connectivity = Connectivity();
  return connectivity.onConnectivityChanged.map((result) {
    final isOffline = result == ConnectivityResult.none;
    return isOffline;
  });
});

/// Provider to check initial connectivity status
final initialConnectivityProvider = FutureProvider<bool>((ref) async {
  final connectivity = Connectivity();
  final result = await connectivity.checkConnectivity();
  return result == ConnectivityResult.none;
});

/// Notifier to manage offline/online state
class OfflineStateNotifier extends StateNotifier<bool> {
  final Connectivity _connectivity = Connectivity();
  late final Stream<ConnectivityResult> _connectivityStream;

  OfflineStateNotifier() : super(false) {
    _initializeConnectivity();
  }

  void _initializeConnectivity() {
    _connectivityStream = _connectivity.onConnectivityChanged;
    _connectivityStream.listen((result) {
      state = result == ConnectivityResult.none;
    });
  }
}

/// State notifier provider for offline mode
final offlineStateProvider = StateNotifierProvider<OfflineStateNotifier, bool>((ref) {
  return OfflineStateNotifier();
});
