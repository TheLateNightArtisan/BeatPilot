import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/storage/secure_storage_service.dart';
import '../remote/master_api.dart';
import '../../presentation/providers/auth_provider.dart';

final masterCacheServiceProvider = Provider<MasterCacheService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return MasterCacheService(storage: storage);
});

class MasterCacheService {
  final SecureStorageService storage;

  static const String _kMasterCachePrefix = 'beatpilot_master_cache_v1_';
  static const String _kMasterSyncedAtPrefix = 'beatpilot_master_synced_at_v1_';
  static const String _kDataEpochPrefix = 'beatpilot_data_epoch_v1_';

  MasterCacheService({required this.storage});

  Future<String> _scopedKey(String prefix) async {
    final session = await storage.getUserSession();
    final userId = session['userId'] ?? 'anon';
    final tenantId = session['tenantId'] ?? 'default';
    return '$prefix${tenantId}_$userId';
  }

  static Future<void> clearAllCaches() async {
    final prefs = await SharedPreferences.getInstance();
    final keysToRemove = prefs.getKeys().where((k) {
      return k.startsWith(_kMasterCachePrefix) ||
          k.startsWith(_kMasterSyncedAtPrefix) ||
          k.startsWith(_kDataEpochPrefix);
    }).toList();
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }
  }

  /// Returns true if the server data_epoch increased and stale master cache was purged.
  Future<bool> checkAndApplyServerEpoch(int serverEpoch) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _scopedKey(_kDataEpochPrefix);
    final stored = prefs.getInt(key);
    if (stored != null && stored != serverEpoch) {
      await prefs.remove(await _scopedKey(_kMasterCachePrefix));
      await prefs.remove(await _scopedKey(_kMasterSyncedAtPrefix));
      await prefs.setInt(key, serverEpoch);
      return true;
    }
    if (stored == null) {
      await prefs.setInt(key, serverEpoch);
    }
    return false;
  }

  Future<void> saveAll({
    List<Map<String, dynamic>>? beats,
    List<Map<String, dynamic>>? areas,
    List<Map<String, dynamic>>? parties,
    List<Map<String, dynamic>>? products,
  }) async {
    final existing = await loadAll();
    final payload = {
      'beats': beats ?? existing['beats'] ?? <Map<String, dynamic>>[],
      'areas': areas ?? existing['areas'] ?? <Map<String, dynamic>>[],
      'parties': parties ?? existing['parties'] ?? <Map<String, dynamic>>[],
      'products': products ?? existing['products'] ?? <Map<String, dynamic>>[],
    };

    final prefs = await SharedPreferences.getInstance();
    final key = await _scopedKey(_kMasterCachePrefix);
    final tsKey = await _scopedKey(_kMasterSyncedAtPrefix);
    await prefs.setString(key, jsonEncode(payload));
    await prefs.setString(tsKey, DateTime.now().toUtc().toIso8601String());
  }

  Future<Map<String, dynamic>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _scopedKey(_kMasterCachePrefix);
    final tsKey = await _scopedKey(_kMasterSyncedAtPrefix);
    final raw = prefs.getString(key);
    final syncedAt = prefs.getString(tsKey);

    List<Map<String, dynamic>> parseList(dynamic val) {
      if (val is List) {
        return val.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return <Map<String, dynamic>>[];
    }

    if (raw == null || raw.isEmpty) {
      return {
        'beats': <Map<String, dynamic>>[],
        'areas': <Map<String, dynamic>>[],
        'parties': <Map<String, dynamic>>[],
        'products': <Map<String, dynamic>>[],
        'synced_at': syncedAt,
      };
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          'beats': parseList(decoded['beats']),
          'areas': parseList(decoded['areas']),
          'parties': parseList(decoded['parties']),
          'products': parseList(decoded['products']),
          'synced_at': syncedAt,
        };
      }
    } catch (_) {}

    return {
      'beats': <Map<String, dynamic>>[],
      'areas': <Map<String, dynamic>>[],
      'parties': <Map<String, dynamic>>[],
      'products': <Map<String, dynamic>>[],
      'synced_at': syncedAt,
    };
  }

  Future<Map<String, dynamic>> syncFromApi(MasterApi masterApi) async {
    final results = await Future.wait([
      masterApi.getBeats(),
      masterApi.getAreas(),
      masterApi.getParties(),
      masterApi.getProducts(),
    ]);

    final beats = results[0];
    final areas = results[1];
    final parties = results[2];
    final products = results[3];

    await saveAll(
      beats: beats,
      areas: areas,
      parties: parties,
      products: products,
    );

    return {
      'beats': beats,
      'areas': areas,
      'parties': parties,
      'products': products,
    };
  }
}
