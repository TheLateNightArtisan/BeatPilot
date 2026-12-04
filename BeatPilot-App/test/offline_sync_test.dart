import 'package:beatpilot_mobile/core/network/api_client.dart';
import 'package:beatpilot_mobile/core/storage/secure_storage_service.dart';
import 'package:beatpilot_mobile/data/local/master_cache_service.dart';
import 'package:beatpilot_mobile/data/remote/sync_api.dart';
import 'package:beatpilot_mobile/data/repositories/booking_repository.dart';
import 'package:beatpilot_mobile/domain/models/booking_draft.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecureStorageService extends SecureStorageService {
  final String _userId;
  final String _tenantId;

  _FakeSecureStorageService({
    String userId = 'exec-1',
    String tenantId = 'tenant-1',
  })  : _userId = userId,
        _tenantId = tenantId;

  @override
  Future<String> getOrCreateDeviceUid() async => 'DEV-TEST-001';

  @override
  Future<Map<String, String?>> getUserSession() async => {
        'token': 'fake-token',
        'role': 'executive',
        'userId': _userId,
        'tenantId': _tenantId,
        'tenantName': 'Test Distributor',
        'name': 'Test Exec',
        'username': 'test_exec',
        'phone': null,
      };
}

class _FakeSyncApi extends SyncApi {
  bool isOffline = false;
  List<Map<String, dynamic>> pushedOps = [];
  List<Map<String, dynamic>> remoteBookings = [];

  _FakeSyncApi() : super(ApiClient(storage: _FakeSecureStorageService()));

  @override
  Future<List<Map<String, dynamic>>> pushBatch({
    required String deviceUid,
    required List<Map<String, dynamic>> ops,
  }) async {
    if (isOffline) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(path: 'sync/push'),
        reason: 'No internet connection',
      );
    }
    pushedOps.addAll(ops);
    return ops.map((op) {
      return {
        'op_id': op['op_id'],
        'status': 'applied',
        'booking_id': op['booking_id'],
        'booking_no': 'BB-2627-000042',
      };
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> pullBookings({
    String? fy,
    String? fromDate,
    String? toDate,
    int limit = 100,
  }) async {
    if (isOffline) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(path: 'sync/bookings'),
        reason: 'No internet connection',
      );
    }
    return {'items': remoteBookings};
  }

  @override
  Future<List<Map<String, dynamic>>> quarantineRescue({
    required String userId,
    required String deviceUid,
    required List<Map<String, dynamic>> ops,
  }) async {
    return ops
        .map((op) => {
              'op_id': op['op_id'],
              'status': 'quarantined',
              'booking_id': op['booking_id'],
              'booking_no': 'BB-2627-Q0001',
            })
        .toList();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Offline Master Cache & Durable Outbox Sync Tests', () {
    test('MasterCacheService persists scoped beats, areas, parties, and products and clears cleanly', () async {
      final storageA = _FakeSecureStorageService(userId: 'u1', tenantId: 't1');
      final storageB = _FakeSecureStorageService(userId: 'u2', tenantId: 't2');
      final cacheA = MasterCacheService(storage: storageA);
      final cacheB = MasterCacheService(storage: storageB);

      await cacheA.saveAll(
        beats: [
          {'id': 'b1', 'name': 'North Beat'},
        ],
        areas: [
          {'id': 'a1', 'beat_id': 'b1', 'name': 'Station Area'},
        ],
        parties: [
          {'id': 'p1', 'beat_id': 'b1', 'area_id': 'a1', 'name': 'Alpha Mart'},
        ],
        products: [
          {'id': 'pr1', 'name': 'Rice 5kg', 'unit': 'box', 'pack_size': 12, 'secondary_unit': 'Nos'},
        ],
      );

      final loadedA = await cacheA.loadAll();
      expect((loadedA['beats'] as List).length, 1);
      expect((loadedA['products'] as List).first['name'], 'Rice 5kg');

      // Different tenant cannot see Tenant A's cached master data
      final loadedB = await cacheB.loadAll();
      expect((loadedB['beats'] as List), isEmpty);

      await BookingRepository.clearAllLocalCaches();
      final afterClear = await cacheA.loadAll();
      expect((afterClear['beats'] as List), isEmpty);
    });

    test('Offline booking save queues durable outbox op and flushes cleanly when back online', () async {
      final storage = _FakeSecureStorageService();
      final syncApi = _FakeSyncApi()..isOffline = true;
      final repo = BookingRepository(syncApi: syncApi, storage: storage);

      final draft = BookingDraft();
      draft.setParty(
        bId: 'beat-1',
        bName: 'North Beat',
        aId: 'area-1',
        aName: 'Market Area',
        pId: 'party-1',
        pName: 'Shree Mart',
      );
      draft.updateQuantity('prod-1', 'Sugar Bag', 'bag', 2, packSize: 10, secondaryUnit: 'Nos', looseQuantity: 3);

      // Submit while offline
      final offlineRes = await repo.saveAndSubmitBooking(
        draft: draft,
        executiveId: 'exec-1',
        tenantId: 'tenant-1',
        remarks: 'Morning delivery',
      );

      expect(offlineRes['success'], true);
      expect(offlineRes['is_online'], false);
      expect(offlineRes['booking_no'], 'Offline Pending');

      final metricsOffline = await repo.getSyncMetrics();
      expect(metricsOffline['pendingCount'], 1);
      expect((metricsOffline['operations'] as List).first['type'], 'booking.create');

      // Visible in local bookings while offline
      final offlineList = await repo.getExecutiveBookings(executiveId: 'exec-1');
      expect(offlineList.length, 1);
      expect(offlineList.first['status'], 'pending');

      // Network comes back online -> flushPendingOps syncs to server
      syncApi.isOffline = false;
      final flushRes = await repo.flushPendingOps();
      expect(flushRes['applied'], 1);
      expect(syncApi.pushedOps.length, 1);

      final metricsAfter = await repo.getSyncMetrics();
      expect(metricsAfter['pendingCount'], 0);
      expect(metricsAfter['syncedCount'], 1);

      final syncedList = await repo.getExecutiveBookings(executiveId: 'exec-1');
      expect(syncedList.first['status'], 'synced');
      expect(syncedList.first['booking_no'], 'BB-2627-000042');
    });

    test('Cancelling a pending offline booking clears both local cache and pending outbox', () async {
      final storage = _FakeSecureStorageService();
      final syncApi = _FakeSyncApi()..isOffline = true;
      final repo = BookingRepository(syncApi: syncApi, storage: storage);

      final draft = BookingDraft()
        ..setParty(
          bId: 'beat-1',
          bName: 'North Beat',
          aId: 'area-1',
          aName: 'Market Area',
          pId: 'party-1',
          pName: 'Shree Mart',
        )
        ..updateQuantity('prod-1', 'Sugar Bag', 'bag', 1);

      await repo.saveAndSubmitBooking(
        draft: draft,
        executiveId: 'exec-1',
        tenantId: 'tenant-1',
      );

      final listBeforeCancel = await repo.getExecutiveBookings(executiveId: 'exec-1');
      expect(listBeforeCancel.length, 1);

      final cancelRes = await repo.cancelBooking(
        booking: listBeforeCancel.first,
        reason: 'Retailer cancelled',
      );
      expect(cancelRes['success'], true);

      final listAfterCancel = await repo.getExecutiveBookings(executiveId: 'exec-1');
      expect(listAfterCancel, isEmpty);

      final metrics = await repo.getSyncMetrics();
      expect(metrics['pendingCount'], 0);
      expect(syncApi.pushedOps, isEmpty);
    });

    test('MasterCacheService checkAndApplyServerEpoch purges stale cache on epoch bump', () async {
      final storage = _FakeSecureStorageService();
      final cache = MasterCacheService(storage: storage);

      await cache.saveAll(beats: [
        {'id': 'b1', 'name': 'Old Beat'},
      ]);
      expect(await cache.checkAndApplyServerEpoch(1), false);
      expect((await cache.loadAll())['beats'], hasLength(1));

      // Same epoch keeps cache
      expect(await cache.checkAndApplyServerEpoch(1), false);
      expect((await cache.loadAll())['beats'], hasLength(1));

      // Bumped epoch after DB truncate purges master cache
      expect(await cache.checkAndApplyServerEpoch(2), true);
      expect((await cache.loadAll())['beats'], isEmpty);
    });

    test('getPendingCreateOps & clearSyncedBookingsKeepPending isolate pending offline orders cleanly', () async {
      final storage = _FakeSecureStorageService();
      final syncApi = _FakeSyncApi();
      final repo = BookingRepository(syncApi: syncApi, storage: storage);

      // Submit 1st order online (becomes synced)
      final onlineDraft = BookingDraft()
        ..setParty(
          bId: 'b1',
          bName: 'North Beat',
          aId: 'a1',
          aName: 'Station Area',
          pId: 'p1',
          pName: 'Synced Store',
        )
        ..updateQuantity('prod-1', 'Tea', 'box', 2);
      await repo.saveAndSubmitBooking(
        draft: onlineDraft,
        executiveId: 'exec-1',
        tenantId: 'tenant-1',
      );

      // Submit 2nd order offline (stays pending)
      syncApi.isOffline = true;
      final offlineDraft = BookingDraft()
        ..setParty(
          bId: 'b1',
          bName: 'North Beat',
          aId: 'a1',
          aName: 'Station Area',
          pId: 'p2',
          pName: 'Pending Store',
        )
        ..updateQuantity('prod-1', 'Tea', 'box', 5);
      await repo.saveAndSubmitBooking(
        draft: offlineDraft,
        executiveId: 'exec-1',
        tenantId: 'tenant-1',
      );

      final pendingOps = await repo.getPendingCreateOps();
      expect(pendingOps, hasLength(1));
      expect(pendingOps.first['type'], 'booking.create');

      await repo.clearSyncedBookingsKeepPending();
      final remainingLocal = await repo.getExecutiveBookings(executiveId: 'exec-1');
      expect(remainingLocal, hasLength(1));
      expect(remainingLocal.first['party_name'], 'Pending Store');
    });
  });
}
