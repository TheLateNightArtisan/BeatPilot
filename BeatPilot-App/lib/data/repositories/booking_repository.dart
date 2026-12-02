import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../domain/models/booking_draft.dart';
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

  BookingRepository({
    required this.syncApi,
    required this.storage,
  });

  /// Submit a booking draft online or offline
  Future<Map<String, dynamic>> saveAndSubmitBooking({
    required BookingDraft draft,
    required String executiveId,
    required String tenantId,
    String? remarks,
  }) async {
    final bookingId = const Uuid().v4();
    final opId = const Uuid().v4();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceUid = await storage.getOrCreateDeviceUid();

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

          return {
            'success': true,
            'is_online': true,
            'booking_id': bookingId,
            'booking_no': assignedNo,
            'message': 'Booking $assignedNo submitted successfully to server.',
          };
        } else {
          localBooking['status'] = 'failed';
          await _updateLocalBooking(bookingId, localBooking);
          return {
            'success': false,
            'is_online': true,
            'booking_id': bookingId,
            'booking_no': 'Draft',
            'message': firstResult['message'] as String? ?? 'Server rejected booking.',
          };
        }
      }
    } catch (e) {
      // Offline fallback: keep in local store as pending sync
      localBooking['booking_no'] = 'Offline Pending';
      localBooking['status'] = 'pending';
      await _updateLocalBooking(bookingId, localBooking);

      return {
        'success': true,
        'is_online': false,
        'booking_id': bookingId,
        'booking_no': 'Offline Pending',
        'message': 'Booking saved locally on device. Will auto-sync when online.',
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

  /// Get list of bookings (merging local + remote), optionally scoped to an executive
  Future<List<Map<String, dynamic>>> getExecutiveBookings({String? executiveId}) async {
    final localBookings = await _getLocalBookings();

    try {
      final response = await syncApi.pullBookings(limit: 50);
      final rawItems = response['items'];
      final List<Map<String, dynamic>> remoteList = rawItems is List
          ? rawItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];

      // Merge: Remote takes precedence if synced; preserve any local pending
      final Map<String, Map<String, dynamic>> merged = {};

      for (final r in remoteList) {
        final id = r['id']?.toString() ?? '';
        if (id.isNotEmpty) merged[id] = r;
      }

      for (final l in localBookings) {
        final id = l['id']?.toString() ?? '';
        if (id.isNotEmpty && !id.startsWith('demo-') && !merged.containsKey(id)) {
          merged[id] = l;
        }
      }

      var result = merged.values.toList();
      result.sort((a, b) {
        final da = a['created_at']?.toString() ?? a['booking_date']?.toString() ?? '';
        final db = b['created_at']?.toString() ?? b['booking_date']?.toString() ?? '';
        return db.compareTo(da);
      });

      // Update local storage cache
      await _persistBookings(result);

      if (executiveId != null && executiveId.isNotEmpty) {
        result = result.where((b) {
          final execId = b['executive_id']?.toString() ?? b['created_by']?.toString();
          return execId == null || execId.isEmpty || execId == executiveId;
        }).toList();
      }

      return result;
    } catch (_) {
      // Return local cache on failure / offline
      if (executiveId != null && executiveId.isNotEmpty) {
        return localBookings.where((b) {
          final execId = b['executive_id']?.toString() ?? b['created_by']?.toString();
          return execId == null || execId.isEmpty || execId == executiveId;
        }).toList();
      }
      return localBookings;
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

  Future<String> _getScopedCacheKey() async {
    final session = await storage.getUserSession();
    final userId = session['userId'] ?? 'anon';
    final tenantId = session['tenantId'] ?? 'default';
    return '$_kLocalBookingsPrefix${tenantId}_$userId';
  }

  /// Clear all locally cached bookings (called on logout or account switch)
  static Future<void> clearAllLocalCaches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLegacyBookingsKey);
    final keysToRemove = prefs.getKeys().where((k) => k.startsWith(_kLocalBookingsPrefix)).toList();
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }
  }

  // Local storage persistence helpers
  Future<List<Map<String, dynamic>>> _getLocalBookings() async {
    final prefs = await SharedPreferences.getInstance();
    // Purge legacy unscoped key if present so previously leaked demo records are removed
    if (prefs.containsKey(_kLegacyBookingsKey)) {
      await prefs.remove(_kLegacyBookingsKey);
    }

    final key = await _getScopedCacheKey();
    final jsonStr = prefs.getString(key);
    if (jsonStr == null || jsonStr.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((b) => !(b['id']?.toString().startsWith('demo-') ?? false))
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

  Future<void> _persistBookings(List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getScopedCacheKey();
    await prefs.setString(key, jsonEncode(list));
  }
}
