import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/local/master_cache_service.dart';
import '../../data/remote/master_api.dart';
import '../../data/repositories/booking_repository.dart';
import 'auth_provider.dart';
import 'booking_provider.dart';

class SyncCenterState {
  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final int syncedCount;
  final int conflictCount;
  final int failedCount;
  final String? lastSyncTime;
  final List<Map<String, dynamic>> operations;

  const SyncCenterState({
    this.isOnline = true,
    this.isSyncing = false,
    this.pendingCount = 0,
    this.syncedCount = 0,
    this.conflictCount = 0,
    this.failedCount = 0,
    this.lastSyncTime,
    this.operations = const [],
  });

  SyncCenterState copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    int? syncedCount,
    int? conflictCount,
    int? failedCount,
    String? lastSyncTime,
    List<Map<String, dynamic>>? operations,
  }) {
    return SyncCenterState(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      syncedCount: syncedCount ?? this.syncedCount,
      conflictCount: conflictCount ?? this.conflictCount,
      failedCount: failedCount ?? this.failedCount,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      operations: operations ?? this.operations,
    );
  }
}

class SyncController extends StateNotifier<SyncCenterState> {
  final BookingRepository _bookingRepo;
  final MasterCacheService _masterCache;
  final MasterApi _masterApi;
  final Ref _ref;
  final bool _isAuthenticated;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _wasOffline = false;

  SyncController({
    required BookingRepository bookingRepo,
    required MasterCacheService masterCache,
    required MasterApi masterApi,
    required Ref ref,
    required bool isAuthenticated,
  })  : _bookingRepo = bookingRepo,
        _masterCache = masterCache,
        _masterApi = masterApi,
        _ref = ref,
        _isAuthenticated = isAuthenticated,
        super(const SyncCenterState()) {
    if (_isAuthenticated) {
      _initSync();
    }
  }

  Future<void> _initSync() async {
    await refreshMetrics();
    try {
      final results = await Connectivity().checkConnectivity();
      final online = results.any((r) => r != ConnectivityResult.none);
      _wasOffline = !online;
      if (mounted) state = state.copyWith(isOnline: online);

      _connSub = Connectivity().onConnectivityChanged.listen((list) {
        final nowOnline = list.any((r) => r != ConnectivityResult.none);
        if (mounted) state = state.copyWith(isOnline: nowOnline);
        if (nowOnline && (_wasOffline || state.pendingCount > 0)) {
          syncNow(silent: true);
        }
        _wasOffline = !nowOnline;
      });

      if (online) {
        await syncNow(silent: true);
      }
    } catch (_) {}
  }

  Future<void> refreshMetrics() async {
    if (!_isAuthenticated) return;
    final metrics = await _bookingRepo.getSyncMetrics();
    if (!mounted) return;
    state = state.copyWith(
      pendingCount: (metrics['pendingCount'] as int?) ?? 0,
      syncedCount: (metrics['syncedCount'] as int?) ?? 0,
      conflictCount: (metrics['conflictCount'] as int?) ?? 0,
      failedCount: (metrics['failedCount'] as int?) ?? 0,
      lastSyncTime: metrics['lastSyncTime']?.toString(),
      operations: (metrics['operations'] as List<Map<String, dynamic>>?) ?? [],
    );
  }

  Future<Map<String, dynamic>> syncNow({bool silent = false}) async {
    if (!_isAuthenticated) {
      return {'pushed': 0, 'applied': 0};
    }
    if (state.isSyncing) {
      return {'pushed': 0, 'applied': 0};
    }

    state = state.copyWith(isSyncing: true);
    int applied = 0;

    try {
      final pushRes = await _bookingRepo.flushPendingOps();
      applied = (pushRes['applied'] as int?) ?? 0;

      try {
        final masterSnap = await _bookingRepo.syncApi.pullMaster(limit: 1);
        final rawEpoch = masterSnap['data_epoch'];
        final epoch = rawEpoch is int ? rawEpoch : int.tryParse(rawEpoch?.toString() ?? '');
        if (epoch != null) {
          final purged = await _masterCache.checkAndApplyServerEpoch(epoch);
          if (purged) {
            await _bookingRepo.clearSyncedBookingsKeepPending();
            _ref.read(bookingRevisionProvider.notifier).state++;
          }
        }
      } catch (_) {}

      await _masterCache.syncFromApi(_masterApi);

      if (mounted) {
        state = state.copyWith(isOnline: true);
      }
      if (applied > 0) {
        _ref.read(bookingRevisionProvider.notifier).state++;
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(isOnline: false);
      }
    } finally {
      await refreshMetrics();
      if (mounted) {
        state = state.copyWith(isSyncing: false);
      }
    }

    return {'applied': applied};
  }

  Future<void> retryOperation(String opId) async {
    if (!_isAuthenticated || state.isSyncing) return;
    state = state.copyWith(isSyncing: true);
    try {
      final res = await _bookingRepo.flushPendingOps(onlyOpId: opId);
      if ((res['applied'] as int? ?? 0) > 0) {
        _ref.read(bookingRevisionProvider.notifier).state++;
      }
      if (mounted) state = state.copyWith(isOnline: true);
    } catch (_) {
      if (mounted) state = state.copyWith(isOnline: false);
    } finally {
      await refreshMetrics();
      if (mounted) state = state.copyWith(isSyncing: false);
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}

final syncProvider = StateNotifierProvider<SyncController, SyncCenterState>((ref) {
  final auth = ref.watch(authNotifierProvider);
  final bookingRepo = ref.watch(bookingRepositoryProvider);
  final masterCache = ref.watch(masterCacheServiceProvider);
  final masterApi = ref.watch(masterApiProvider);
  return SyncController(
    bookingRepo: bookingRepo,
    masterCache: masterCache,
    masterApi: masterApi,
    ref: ref,
    isAuthenticated: auth.isAuthenticated,
  );
});
