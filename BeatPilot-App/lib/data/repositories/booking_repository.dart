import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../domain/models/booking_draft.dart';
import '../local/master_cache_service.dart';
import '../remote/sync_api.dart';
import '../../presentation/providers/auth_provider.dart';

final syncApiProvider = Provider<SyncApi>((ref) {
  final client = ref.watch(apiClientProvider);
  return SyncApi(client);
});

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  final syncApi = ref.watch(syncApiProvider);
  final storage = ref.watch(secureStorageProvider);
  return BookingRepository(syncApi: syncApi, storage: storage);
});

class BookingRepository {
  final SyncApi syncApi;
  final SecureStorageService storage;
  static const String _kLegacyBookingsKey = 'beatpilot_cached_bookings_v2';
  static const String _kLocalBookingsPrefix = 'beatpilot_cached_bookings_v3_';
  static const String _kCancelledIdsPrefix = 'beatpilot_cancelled_ids_v1_';
  static const String _kPendingOpsPrefix = 'beatpilot_pending_ops_v1_';
  static const String _kSyncMetaPrefix = 'beatpilot_sync_meta_v1_';

  BookingRepository({
    required this.syncApi,
    required this.storage,
  });

  Future<bool> _isDemoSession() async {
    if (!AppConstants.isDemoAvailable) return false;
    try {
      final session = await storage.getUserSession();
      final token = session['token'];
      final userId = session['userId'];
      return (token?.startsWith('demo_') == true) || (userId?.startsWith('demo-') == true);
    } catch (_) {
      return false;
    }
  }

  /// Submit a booking draft online or offline
  Future<Map<String, dynamic>> saveAndSubmitBooking({
    required BookingDraft draft,
    required String executiveId,
    required String tenantId,
    String? remarks,
    double? collectionAmount,
  }) async {
    final bookingId = const Uuid().v4();
    final opId = const Uuid().v4();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceUid = await storage.getOrCreateDeviceUid();
    final resolvedAmount = ((collectionAmount ?? draft.collectionAmount) < 0)
        ? 0.0
        : double.parse((collectionAmount ?? draft.collectionAmount).toStringAsFixed(2));

    // Prepare items list
    final itemsList = draft.items.values.where((i) => i.hasSelection).map((i) {
      return {
        'item_id': const Uuid().v4(),
        'product_id': i.productId,
        'product_name': i.productName,
        'unit': i.unit,
        'pack_size': i.packSize,
        'secondary_unit': i.secondaryUnit,
        'quantity': i.quantity,
        'loose_quantity': i.looseQuantity,
        'total_pieces': i.totalPieces,
      };
    }).toList();

    // Create sync operation payload
    final op = {
      'op_id': opId,
      'type': 'booking.create',
      'booking_id': bookingId,
      'device_created_at': nowIso,
      'payload': {
        'party_id': draft.partyId,
        'remarks': remarks ?? draft.remarks,
        'collection_amount': resolvedAmount,
        'executive_id': executiveId,
        'items': itemsList,
      },
    };

    // Construct local booking record
    final localBooking = {
      'id': bookingId,
      'booking_no': 'Draft',
      'booking_date': DateTime.now().toIso8601String().substring(0, 10),
      'party_id': draft.partyId,
      'party_name': draft.partyName ?? 'Retailer',
      'beat_id': draft.beatId,
      'beat_name': draft.beatName ?? '',
      'area_id': draft.areaId,
      'area_name': draft.areaName ?? '',
      'remarks': remarks ?? draft.remarks,
      'collection_amount': resolvedAmount,
      'status': 'pending',
      'item_count': itemsList.length,
      'total_qty': draft.totalQuantity,
      'total_loose_qty': draft.totalLooseQuantity,
      'total_pieces': draft.totalPieces,
      'created_at': nowIso,
      'items': itemsList,
    };

    // Save locally first for offline safety
    await _saveLocalBooking(localBooking);

    // Try to sync with server
    try {
      final results = await syncApi.pushBatch(
        deviceUid: deviceUid,
        ops: [op],
      );

      if (results.isNotEmpty) {
        final firstResult = results.first;
        final status = firstResult['status'] as String? ?? 'applied';

        if (status == 'applied' || status == 'duplicate') {
          final assignedNo = firstResult['booking_no'] as String? ?? 'BB-2627-SAVED';
          localBooking['booking_no'] = assignedNo;
          localBooking['status'] = 'synced';
          await _updateLocalBooking(bookingId, localBooking);
          await _incrementSyncedCounter(1);

          return {
            'success': true,
            'is_online': true,
            'booking_id': bookingId,
            'booking_no': assignedNo,
            'message': 'Booking $assignedNo submitted successfully to server.',
          };
        } else {
          final errMsg = firstResult['message'] as String? ?? 'Server rejected booking.';
          localBooking['status'] = 'failed';
          await _updateLocalBooking(bookingId, localBooking);
          await _enqueuePendingOp({
            ...op,
            'id': opId,
            'status': status == 'conflict' ? 'conflict' : 'failed',
            'error_message': errMsg,
          });
          return {
            'success': false,
            'is_online': true,
            'booking_id': bookingId,
            'booking_no': 'Draft',
            'message': errMsg,
          };
        }
      }
    } catch (e) {
      if (e is DioException && e.response != null) {
        final data = e.response?.data;
        final errMsg = (data is Map && data['message'] != null)
            ? data['message'].toString()
            : 'Server rejected booking.';
        localBooking['status'] = 'failed';
        await _updateLocalBooking(bookingId, localBooking);
        await _enqueuePendingOp({
          ...op,
          'id': opId,
          'status': 'failed',
          'error_message': errMsg,
        });
        return {
          'success': false,
          'is_online': true,
          'booking_id': bookingId,
          'booking_no': 'Draft',
          'message': errMsg,
        };
      }

      // Offline fallback: keep in local store AND durable sync outbox for auto-sync
      localBooking['booking_no'] = 'Offline Pending';
      localBooking['status'] = 'pending';
      await _updateLocalBooking(bookingId, localBooking);
      await _enqueuePendingOp({
        ...op,
        'id': opId,
        'status': 'pending',
        'party_name': draft.partyName ?? 'Retailer',
      });

      return {
        'success': true,
        'is_online': false,
        'booking_id': bookingId,
        'booking_no': 'Offline Pending',
        'message': 'Order saved offline. Will auto-sync when internet returns.',
      };
    }

    return {
      'success': true,
      'is_online': true,
      'booking_id': bookingId,
      'booking_no': localBooking['booking_no'],
      'message': 'Booking saved successfully.',
    };
  }

  /// Cancel a booking (clears locally immediately and syncs cancellation to server)
  Future<Map<String, dynamic>> cancelBooking({
    required Map<String, dynamic> booking,
    required String reason,
  }) async {
    final bookingId = booking['id']?.toString() ?? '';
    if (bookingId.isEmpty) {
      return {'success': false, 'message': 'Invalid booking ID.'};
    }

    final status = (booking['status']?.toString() ?? '').toLowerCase();
    final cleanReason = reason.trim();

    if (status == 'pending') {
      await _removeLocalBooking(bookingId);
      await _removePendingOpsForBooking(bookingId);
      await _addCancelledId(bookingId);
      return {
        'success': true,
        'is_online': false,
        'message': 'Offline booking cancelled and cleared.',
      };
    }

    final bookingDate = booking['booking_date']?.toString();
    final baseVersion = (booking['version'] as num?)?.toInt() ??
        int.tryParse(booking['version']?.toString() ?? '') ??
        1;
    final opId = const Uuid().v4();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceUid = await storage.getOrCreateDeviceUid();

    final op = {
      'op_id': opId,
      'type': 'booking.cancel',
      'booking_id': bookingId,
      if (bookingDate != null && bookingDate.isNotEmpty) 'booking_date': bookingDate,
      'base_version': baseVersion,
      'device_created_at': nowIso,
      'payload': {
        'reason': cleanReason,
      },
    };

    try {
      final results = await syncApi.pushBatch(deviceUid: deviceUid, ops: [op]);
      if (results.isNotEmpty) {
        final first = results.first;
        final resStatus = first['status']?.toString() ?? '';
        if (resStatus == 'applied' || resStatus == 'duplicate') {
          await _removeLocalBooking(bookingId);
          await _removePendingOpsForBooking(bookingId);
          await _addCancelledId(bookingId);
          return {
            'success': true,
            'is_online': true,
            'message': 'Booking cancelled and cleared.',
          };
        }
        return {
          'success': false,
          'is_online': true,
          'message': first['message']?.toString() ?? 'Could not cancel booking.',
        };
      }
      return {'success': false, 'message': 'Unexpected empty server response.'};
    } catch (e) {
      if (e is DioException && e.response != null) {
        final data = e.response?.data;
        final msg = (data is Map && data['message'] != null)
            ? data['message'].toString()
            : 'Could not cancel booking on server.';
        return {'success': false, 'is_online': true, 'message': msg};
      }

      // Network offline: hide locally and queue cancel op for outbox sync
      await _enqueuePendingOp({
        ...op,
        'id': opId,
        'status': 'pending',
        'party_name': booking['party_name']?.toString() ?? 'Retailer',
      });
      await _removeLocalBooking(bookingId);
      await _addCancelledId(bookingId);
      return {
        'success': true,
        'is_online': false,
        'message': 'Booking cancelled offline. Will sync when online.',
      };
    }
  }

  /// Flush pending offline sync operations (all pending, or a specific retried opId)
  Future<Map<String, dynamic>> flushPendingOps({String? onlyOpId}) async {
    final allOps = await _getPendingOps();
    final targetOps = allOps.where((o) {
      final opId = (o['op_id'] ?? o['id'])?.toString() ?? '';
      if (onlyOpId != null) {
        return opId == onlyOpId;
      }
      final st = (o['status']?.toString() ?? 'pending').toLowerCase();
      return st == 'pending';
    }).toList();

    if (targetOps.isEmpty) {
      return {'pushed': 0, 'applied': 0, 'conflicts': 0, 'failed': 0};
    }

    final batch = targetOps.take(50).map((o) {
      final clean = Map<String, dynamic>.from(o);
      clean.remove('id');
      clean.remove('status');
      clean.remove('error_message');
      clean.remove('party_name');
      return clean;
    }).toList();

    final deviceUid = await storage.getOrCreateDeviceUid();
    final results = await syncApi.pushBatch(deviceUid: deviceUid, ops: batch);

    int applied = 0;
    int conflicts = 0;
    int failed = 0;

    final Map<String, Map<String, dynamic>> byOpId = {};
    for (final res in results) {
      final id = res['op_id']?.toString() ?? '';
      if (id.isNotEmpty) byOpId[id] = res;
    }

    final List<Map<String, dynamic>> remaining = [];
    final localBookings = await _getLocalBookings();

    for (final op in allOps) {
      final opId = (op['op_id'] ?? op['id'])?.toString() ?? '';
      final res = byOpId[opId];
      if (res == null) {
        remaining.add(op);
        continue;
      }

      final resStatus = res['status']?.toString() ?? '';
      final bookingId = op['booking_id']?.toString() ?? '';
      final opType = op['type']?.toString() ?? '';

      if (resStatus == 'applied' || resStatus == 'duplicate') {
        applied++;
        if (opType == 'booking.create' && bookingId.isNotEmpty) {
          final assignedNo = res['booking_no']?.toString() ?? 'Synced';
          final idx = localBookings.indexWhere((b) => b['id']?.toString() == bookingId);
          if (idx != -1) {
            localBookings[idx] = {
              ...localBookings[idx],
              'booking_no': assignedNo,
              'status': 'synced',
            };
          }
        } else if (opType == 'booking.cancel' && bookingId.isNotEmpty) {
          localBookings.removeWhere((b) => b['id']?.toString() == bookingId);
          await _addCancelledId(bookingId);
        }
      } else {
        final isConflict = resStatus == 'conflict';
        if (isConflict) {
          conflicts++;
        } else {
          failed++;
        }
        remaining.add({
          ...op,
          'id': opId,
          'status': isConflict ? 'conflict' : 'failed',
          'error_message': res['message']?.toString() ?? 'Sync failed',
        });
        if (opType == 'booking.create' && bookingId.isNotEmpty) {
          final idx = localBookings.indexWhere((b) => b['id']?.toString() == bookingId);
          if (idx != -1) {
            localBookings[idx] = {
              ...localBookings[idx],
              'status': isConflict ? 'conflict' : 'failed',
            };
          }
        }
      }
    }

    await _persistBookings(localBookings);
    await _persistPendingOps(remaining);
    await _incrementSyncedCounter(applied, updateTimestamp: true);

    return {
      'pushed': batch.length,
      'applied': applied,
      'conflicts': conflicts,
      'failed': failed,
    };
  }

  Future<Map<String, dynamic>> getSyncMetrics() async {
    final ops = await _getPendingOps();
    final meta = await _getSyncMeta();
    int pending = 0;
    int conflict = 0;
    int failed = 0;
    final formattedOps = ops.map((o) {
      final st = (o['status']?.toString() ?? 'pending').toLowerCase();
      if (st == 'conflict') {
        conflict++;
      } else if (st == 'failed') {
        failed++;
      } else {
        pending++;
      }
      return {
        ...o,
        'id': o['id'] ?? o['op_id'] ?? '',
        'status': st,
      };
    }).toList();

    return {
      'pendingCount': pending,
      'syncedCount': (meta['synced_count'] as num?)?.toInt() ?? 0,
      'conflictCount': conflict,
      'failedCount': failed,
      'lastSyncTime': meta['last_sync_at']?.toString(),
      'operations': formattedOps,
    };
  }

  /// Returns unsynced offline booking.create ops eligible for Option B quarantine rescue.
  Future<List<Map<String, dynamic>>> getPendingCreateOps() async {
    final ops = await _getPendingOps();
    return ops
        .where((o) =>
            (o['type']?.toString() ?? '') == 'booking.create' &&
            (o['status']?.toString() ?? 'pending').toLowerCase() == 'pending')
        .map((o) {
          final clean = Map<String, dynamic>.from(o);
          clean.remove('id');
          clean.remove('status');
          clean.remove('error_message');
          clean.remove('party_name');
          return clean;
        })
        .toList();
  }

  /// Drops already-synced local bookings after a server data_epoch wipe while preserving offline pending items.
  Future<void> clearSyncedBookingsKeepPending() async {
    final local = await _getLocalBookings();
    final pendingOnly = local.where((b) => (b['status']?.toString() ?? '') == 'pending').toList();
    await _persistBookings(pendingOnly);
  }

  /// Get list of active/pending bookings (merging local + remote), excluding cancelled orders
  Future<List<Map<String, dynamic>>> getExecutiveBookings({String? executiveId}) async {
    final localBookings = await _getLocalBookings();
    final cancelledIds = await _getCancelledIds();

    try {
      final response = await syncApi.pullBookings(limit: 50);
      final rawItems = response['items'];
      final List<Map<String, dynamic>> remoteList = rawItems is List
          ? rawItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];

      // Merge: Remote takes precedence if synced; preserve any local pending
      final Map<String, Map<String, dynamic>> merged = {};
      bool cancelledUpdated = false;

      for (final r in remoteList) {
        final id = r['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final status = (r['status']?.toString() ?? '').toLowerCase();
        if (status == 'cancelled') {
          if (cancelledIds.add(id)) cancelledUpdated = true;
          merged.remove(id);
          continue;
        }
        if (!cancelledIds.contains(id)) {
          merged[id] = r;
        }
      }

      final isDemo = await _isDemoSession();
      for (final l in localBookings) {
        final id = l['id']?.toString() ?? '';
        final status = (l['status']?.toString() ?? '').toLowerCase();
        if (id.isEmpty || (!isDemo && id.startsWith('demo-'))) continue;
        if (status == 'cancelled' || cancelledIds.contains(id)) continue;
        if (!merged.containsKey(id)) {
          merged[id] = l;
        }
      }

      if (cancelledUpdated) {
        await _persistCancelledIds(cancelledIds);
      }

      var result = merged.values.toList();
      result.sort((a, b) {
        final da = a['created_at']?.toString() ?? a['booking_date']?.toString() ?? '';
        final db = b['created_at']?.toString() ?? b['booking_date']?.toString() ?? '';
        return db.compareTo(da);
      });

      // Update local storage cache without cancelled entries
      await _persistBookings(result);

      if (executiveId != null && executiveId.isNotEmpty) {
        result = result.where((b) {
          final execId = b['executive_id']?.toString() ?? b['created_by']?.toString();
          return execId == null || execId.isEmpty || execId == executiveId;
        }).toList();
      }

      return result;
    } catch (_) {
      // Return local cache on failure / offline (still excluding cancelled entries)
      final filteredLocal = localBookings.where((b) {
        final id = b['id']?.toString() ?? '';
        final status = (b['status']?.toString() ?? '').toLowerCase();
        return status != 'cancelled' && !cancelledIds.contains(id);
      }).toList();
      if (executiveId != null && executiveId.isNotEmpty) {
        return filteredLocal.where((b) {
          final execId = b['executive_id']?.toString() ?? b['created_by']?.toString();
          return execId == null || execId.isEmpty || execId == executiveId;
        }).toList();
      }
      return filteredLocal;
    }
  }

  /// Get today's bookings summary
  Future<Map<String, dynamic>> getTodaySummary({String? executiveId}) async {
    final bookings = await getExecutiveBookings(executiveId: executiveId);
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    final todayBookings = bookings.where((b) {
      final date = b['booking_date']?.toString() ?? '';
      return date.startsWith(todayStr);
    }).toList();

    int totalUnits = 0;
    int totalLoose = 0;
    for (final b in todayBookings) {
      totalUnits += (b['total_qty'] as num?)?.toInt() ?? int.tryParse(b['total_qty']?.toString() ?? '') ?? 0;
      totalLoose += (b['total_loose_qty'] as num?)?.toInt() ?? int.tryParse(b['total_loose_qty']?.toString() ?? '') ?? 0;
    }

    return {
      'count': todayBookings.length,
      'total_units': totalUnits,
      'total_loose': totalLoose,
      'recent': bookings.take(5).toList(),
    };
  }

  Future<String> _getScopedKey(String prefix) async {
    final session = await storage.getUserSession();
    final userId = session['userId'] ?? 'anon';
    final tenantId = session['tenantId'] ?? 'default';
    return '$prefix${tenantId}_$userId';
  }

  /// Clear all locally cached bookings (called on logout or account switch)
  static Future<void> clearAllLocalCaches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLegacyBookingsKey);
    final keysToRemove = prefs.getKeys().where((k) {
      return k.startsWith(_kLocalBookingsPrefix) ||
          k.startsWith(_kCancelledIdsPrefix) ||
          k.startsWith(_kPendingOpsPrefix) ||
          k.startsWith(_kSyncMetaPrefix);
    }).toList();
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }
    await MasterCacheService.clearAllCaches();
  }

  Future<Set<String>> _getCancelledIds() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kCancelledIdsPrefix);
    final raw = prefs.getStringList(key) ?? const [];
    return raw.toSet();
  }

  Future<void> _addCancelledId(String bookingId) async {
    final ids = await _getCancelledIds();
    if (ids.add(bookingId)) {
      await _persistCancelledIds(ids);
    }
  }

  Future<void> _persistCancelledIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kCancelledIdsPrefix);
    await prefs.setStringList(key, ids.toList());
  }

  Future<List<Map<String, dynamic>>> _getPendingOps() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kPendingOpsPrefix);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _enqueuePendingOp(Map<String, dynamic> op) async {
    final ops = await _getPendingOps();
    final opId = (op['op_id'] ?? op['id'])?.toString() ?? '';
    final idx = ops.indexWhere((o) => (o['op_id'] ?? o['id'])?.toString() == opId);
    if (idx != -1 && opId.isNotEmpty) {
      ops[idx] = op;
    } else {
      ops.add(op);
    }
    await _persistPendingOps(ops);
  }

  Future<void> _persistPendingOps(List<Map<String, dynamic>> ops) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kPendingOpsPrefix);
    await prefs.setString(key, jsonEncode(ops));
  }

  Future<Map<String, dynamic>> _getSyncMeta() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kSyncMetaPrefix);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  Future<void> _incrementSyncedCounter(int delta, {bool updateTimestamp = false}) async {
    final meta = await _getSyncMeta();
    final current = (meta['synced_count'] as num?)?.toInt() ?? 0;
    final next = {
      'synced_count': current + delta,
      'last_sync_at': updateTimestamp
          ? DateTime.now().toLocal().toString().substring(0, 16)
          : (meta['last_sync_at'] ?? DateTime.now().toLocal().toString().substring(0, 16)),
    };
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kSyncMetaPrefix);
    await prefs.setString(key, jsonEncode(next));
  }

  Future<void> _removePendingOpsForBooking(String bookingId) async {
    final ops = await _getPendingOps();
    final filtered = ops.where((o) => o['booking_id']?.toString() != bookingId).toList();
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kPendingOpsPrefix);
    await prefs.setString(key, jsonEncode(filtered));
  }

  // Local storage persistence helpers
  Future<List<Map<String, dynamic>>> _getLocalBookings() async {
    final prefs = await SharedPreferences.getInstance();
    // Purge legacy unscoped key if present so previously leaked demo records are removed
    if (prefs.containsKey(_kLegacyBookingsKey)) {
      await prefs.remove(_kLegacyBookingsKey);
    }

    final key = await _getScopedKey(_kLocalBookingsPrefix);
    final jsonStr = prefs.getString(key);
    if (jsonStr == null || jsonStr.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        final isDemo = await _isDemoSession();
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((b) => isDemo || !(b['id']?.toString().startsWith('demo-') ?? false))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocalBooking(Map<String, dynamic> booking) async {
    final list = await _getLocalBookings();
    list.insert(0, booking);
    await _persistBookings(list);
  }

  Future<void> _updateLocalBooking(String id, Map<String, dynamic> updated) async {
    final list = await _getLocalBookings();
    final idx = list.indexWhere((b) => b['id'] == id);
    if (idx != -1) {
      list[idx] = updated;
    } else {
      list.insert(0, updated);
    }
    await _persistBookings(list);
  }

  Future<void> _removeLocalBooking(String id) async {
    final list = await _getLocalBookings();
    list.removeWhere((b) => b['id']?.toString() == id);
    await _persistBookings(list);
  }

  Future<void> _persistBookings(List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedKey(_kLocalBookingsPrefix);
    await prefs.setString(key, jsonEncode(list));
  }
}
