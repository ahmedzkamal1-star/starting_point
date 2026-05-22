import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class AppCacheService {
  static const String _dataBoxName = 'app_data_cache';
  
  /// Initialize Hive for the app
  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_dataBoxName);
  }

  /// Save data to local cache
  static Future<void> saveData(String key, dynamic data) async {
    try {
      final box = Hive.box(_dataBoxName);
      await box.put(key, jsonEncode(data));
    } catch (e) {
      debugPrint('Cache Save Error ($key): $e');
    }
  }

  /// Get data from local cache
  static dynamic getData(String key) {
    try {
      final box = Hive.box(_dataBoxName);
      final data = box.get(key);
      if (data != null) {
        return jsonDecode(data);
      }
    } catch (e) {
      debugPrint('Cache Read Error ($key): $e');
    }
    return null;
  }

  /// Clear a specific cache key
  static Future<void> clear(String key) async {
    final box = Hive.box(_dataBoxName);
    await box.delete(key);
  }

  /// Check if the device is currently online
  static Future<bool> isOnline() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return !connectivityResult.contains(ConnectivityResult.none);
  }
}

/// A wrapper for fetching data with automatic offline fallback
mixin OfflineFallback {
  Future<T> fetchWithFallback<T>({
    required String cacheKey,
    required Future<T> Function() remoteFetcher,
    required T Function(dynamic json) fromJson,
  }) async {
    try {
      // 1. Try to get fresh data from remote
      final data = await remoteFetcher();
      
      // 2. Save to cache for future offline use
      await AppCacheService.saveData(cacheKey, data);
      
      return data;
    } catch (e) {
      debugPrint('Remote Fetch Failed, falling back to cache: $e');
      
      // 3. Fallback to local cache
      final cachedJson = AppCacheService.getData(cacheKey);
      if (cachedJson != null) {
        return fromJson(cachedJson);
      }
      
      // 4. If no cache and no internet, rethrow
      rethrow;
    }
  }
}
