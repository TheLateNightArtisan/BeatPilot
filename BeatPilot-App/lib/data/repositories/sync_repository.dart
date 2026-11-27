import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../../core/storage/secure_storage_service.dart';
import '../remote/sync_api.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncRepository {
  final SyncApi syncApi;
  final SecureStorageService storage;

  SyncRepository({
    required this.syncApi,
    required this.storage,
  });

  /// Push pending operations in outbox to backend API with full idempotency
  Future<Map<String, dynamic>> pushOutbox(List<Map<String, dynamic>> pendingOps) async {
    if (pendingOps.isEmpty) {
      return {'pushed': 0, 'applied': 0, 'conflicts': 0, 'failed': 0};
    }

    final deviceUid = await storage.getOrCreateDeviceUid();

    // Prepare batch (up to 50 operations)
    final batch = pendingOps.take(50).toList();

    try {
      final results = await syncApi.pushBatch(
        deviceUid: deviceUid,
        ops: batch,
      );

      int applied = 0;
      int conflicts = 0;
      int failed = 0;

      for (final res in results) {
        final status = res['status'] as String?;
        if (status == 'applied' || status == 'duplicate') {
          applied++;
        } else if (status == 'conflict') {
          conflicts++;
        } else {
          failed++;
        }
      }

      return {
        'pushed': batch.length,
        'applied': applied,
        'conflicts': conflicts,
        'failed': failed,
        'results': results,
      };
    } catch (e) {
      rethrow;
    }
  }

  /// Pull master data updates with keyset cursor and tombstone processing
  Future<Map<String, dynamic>> syncMasterData({String? cursor}) async {
    final data = await syncApi.pullMaster(cursor: cursor);
    return data;
  }
}
