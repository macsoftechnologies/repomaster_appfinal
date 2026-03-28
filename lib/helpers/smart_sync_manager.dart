import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/prefernces.dart';
import '../database/car_action_dao.dart';
import '../database/car_master_dao.dart';
import '../services/car_api_service.dart';
import '../services/end_points.dart';
import '../services/repository.dart';
import '../utils/util_class.dart';

class SimpleSyncManager {
  static final SimpleSyncManager _instance = SimpleSyncManager._internal();
  factory SimpleSyncManager() => _instance;
  SimpleSyncManager._internal();

  Timer? _syncTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;


  bool _isSyncing = false;
  static final ValueNotifier<bool> isSyncing = ValueNotifier(false);
  bool _initialized = false;

  final Duration _syncInterval = const Duration(minutes: 15);
  final String lastSyncKey = 'last_sync_time';

  /// ✅ INITIALIZE (CALL ONCE FROM main.dart)
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    print("Ji Ji SimpleSyncManager initializing...");

    // 1️⃣ Start periodic sync (30 min)
    _startPeriodicSync();

    // 2️⃣ Listen to internet changes
    _listenToConnectivity();

    // 3️⃣ Initial sync after app start
    _initialDelayedSync();

    print("✅ SimpleSyncManager initialized");
  }

  /// ⏱ PERIODIC SYNC (EVERY 30 MIN)
  void _startPeriodicSync() {
    _syncTimer?.cancel();

    _syncTimer = Timer.periodic(_syncInterval, (_) async {
      print("Periodic sync triggered");
      await _triggerSync();
    });
  }

  /// 📶 INTERNET CONNECTIVITY LISTENER
  void _listenToConnectivity() {
    _connectivitySub?.cancel();

    _connectivitySub =
        Connectivity().onConnectivityChanged.listen(
              (List<ConnectivityResult> results) async {
            final hasInternet =
            results.any((r) => r != ConnectivityResult.none);

            if (hasInternet) {
              print("📶 Internet available → triggering sync");
              await _triggerSync();
            } else {
              print("📴 Internet lost");
            }
          },
        );

  }

  /// 🔁 INITIAL SYNC (10 SEC AFTER APP START)
  void _initialDelayedSync() {
    Future.delayed(const Duration(seconds: 10), () async {
      print("🔄 Initial delayed sync");
      await _triggerSync();
    });
  }

  /// 🔄 CORE SYNC TRIGGER
  Future<void> _triggerSync() async {
    print("🔥 _triggerSync CALLED");
    String userName="";
    String deviceId = "";
    String userId = "";

    final dataStr = await Preferences.getUserDetails();

    if (dataStr != null && dataStr.isNotEmpty) {
      final data = jsonDecode(dataStr);
        userName = data["name"] ?? "";
        userId = data["admin_id"].toString();
        deviceId = data["device_token"].toString();

    }
    if (_isSyncing) {
      print("⏳ Sync already running, skipping...");
      return;
    }

    final hasInternet = await _hasInternet();
    if (!hasInternet) {
      print("📴 No internet → waiting");
      return;
    }

    _isSyncing = true;
    SimpleSyncManager.isSyncing.value = true;
    final start = DateTime.now();
    ////////////////
    try {
      print("device: $deviceId");

      final value = await Repository.postApiRawService(
          EndPoints.sessionCheckEndpoint,
          {
            'device_token': deviceId.toString(),
            'admin_id': userId.toString(),

          }
      );

      UtilClass.hideProgress();


      // Handle different response formats
      dynamic parsed;
      if (value is String) {
        parsed = json.decode(value);
      } else {
        parsed = value;
      }
      print("yyy22sess ${value}");//parsed["success"] == true


      if (parsed is Map && parsed['status'] == true) {

        print("yyy${parsed}");
        try {
          print("🔄 Sync started at ${start.toIso8601String()}");

          // STEP 1️⃣ PUSH LOCAL DATA
          await pushLocalChanges();

          // STEP 2️⃣ PULL BACKEND DATA
          await pullFromBackend();

          await saveLastSyncTime();

          print("✅ Sync completed in ${DateTime.now().difference(start).inSeconds}s");
        } catch (e) {
          print("❌ Sync error: $e");
        } finally {
          _isSyncing = false;
        }

      }  else if (parsed is Map && parsed.containsKey('code')) {

        final String code = parsed['code']?.toString() ?? '';
        if (code == 'AUTH_02') {
          print("⚠️ Session expiration not handled by Repository, handling now");
          SimpleSyncManager().stop();
          // clear locally stored user data
          await Preferences.clearPreference();
          return;

        }
      }
    } catch (e, stackTrace) {
      UtilClass.hideProgress();
      print("❌ API Error: $e");
    }
    finally {
      _isSyncing = false;
      await Future.delayed(const Duration(seconds: 3));
      SimpleSyncManager.isSyncing.value = false; 
      print("🔓 Sync lock released");
    }
    ////end

  }

  /// 🌐 INTERNET CHECK
  Future<bool> _hasInternet() async {
    final result = await Connectivity().checkConnectivity();
    return result != ConnectivityResult.none;
  }

  /// ⬆️ PUSH LOCAL CHANGES
  static Future<void> pushLocalChanges() async {
    print("⬆️ Pushing local changes");

    // Cars
    final pendingCars = await CarMasterDao.getPendingSyncCars();
    print("🚨 PENDING CARS COUNT: ${pendingCars.length}");
print("🚨 PENDING CARS DATA: $pendingCars");
    if (pendingCars.isNotEmpty) {
      final success = await CarApiService.syncCars(pendingCars);
      if (success) {
        final regNos =
        pendingCars.map((e) => e['reg_no'].toString()).toList();
        await CarMasterDao.markCarsAsSynced(regNos);
        //await CarMasterDao.deleteCarsByRegNumbers(regNos);
        await CarMasterDao.forceDeleteCarsByRegNumbers(regNos);

        print("999Synced Master data${pendingCars.length} cars");
      }
    }else{
      print("I am in else of getPendingSyncCarsMaster");
    }

    // Actions
    final pendingActions = await CarActionDao.getPendingSyncActions();
    print("pendingActionsAgentData${pendingActions}");
    if (pendingActions.isNotEmpty) {
      final success = await CarApiService.syncActions(pendingActions);
      if (success) {
        await CarActionDao.markActionsAsSynced(pendingActions);
        print("999Synced Car actions${pendingActions.length} actions");
      }
    }else{
      print("I am in else of getPendingSyncActionsAgent");
    }
  }

  /// ⬇️ PULL UPDATED DATA
  // static Future<void> pullFromBackend() async {
  //   print("⬇️ Pulling backend updates");

  //   final lastCreatedAt = await CarMasterDao.getLatestCreatedAt();
  //   final lastUpdatedAt = await CarMasterDao.getLatestUpdatedAt();
  //   print("444LastCreDate ${lastCreatedAt}");
  //   print("444LastUpdDate ${lastUpdatedAt}");

  //   // Option 1")
  //   final bool isLocalDataEmpty = (lastCreatedAt == null && lastUpdatedAt == null);
  //   if (isLocalDataEmpty) {
  //     print("📭 Local DB empty. Performing initial full sync...");
  //     // Option 1: Call a dedicated "initial sync" method
  //     final allCars = await CarApiService.fetchAllCarsOld(); // Your existing method
  //     if (allCars.isNotEmpty) {
  //       await CarMasterDao.insertInitialCars(allCars); // Use initial insert
  //       print("✅ Initial sync complete: ${allCars.length} cars loaded");
  //     }
  //     return; // Exit, as we've done a full sync
  //   }

  //   final cars = await CarApiService.fetchNewAndUpdatedMasterCars(
  //     lastCreatedAt: lastCreatedAt,
  //     lastUpdatedAt: lastUpdatedAt,
  //   );
  //   print("44NewCars${cars.length}");

  //   if (cars.isNotEmpty) {
  //     await CarMasterDao.mergeCarsFromBackend(cars);
  //     print("📥 Merged ${cars.length} cars from backend");
  //   }else{
  //     print("fetchNewAndUpdatedMasterCars");
  //   }
  // }
  static Future<void> pullFromBackend() async {
    print("⬇️ Pulling backend updates");

    final lastCreatedAt = await CarMasterDao.getLatestCreatedAt();
    final lastUpdatedAt = await CarMasterDao.getLatestUpdatedAt();
    print("444LastCreDate ${lastCreatedAt}");
    print("444LastUpdDate ${lastUpdatedAt}");

    final bool isLocalDataEmpty = (lastCreatedAt == null && lastUpdatedAt == null);
    if (isLocalDataEmpty) {
      // ✅ Use paginated sync instead of old one-shot fetch
      print("📭 Local DB empty — running paginated sync...");
      await CarApiService.fetchAndInsertAllCarsPaginated();
      return;
    }

    // ✅ Delta sync — only new/updated cars since last sync
    final cars = await CarApiService.fetchNewAndUpdatedMasterCars(
      lastCreatedAt: lastCreatedAt,
      lastUpdatedAt: lastUpdatedAt,
    );
    print("44NewCars${cars.length}");

    if (cars.isNotEmpty) {
      await CarMasterDao.mergeCarsFromBackend(cars);
      print("📥 Merged ${cars.length} cars from backend");
    } else {
      print("✅ No new updates from backend");
    }
  }

  /// 💾 SAVE LAST SYNC TIME
  Future<void> saveLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(lastSyncKey, DateTime.now().toIso8601String());
  }

  /// 🛑 STOP (LOGOUT / APP CLOSE)
  void stop() {
    _syncTimer?.cancel();
    _connectivitySub?.cancel();
    _syncTimer = null;
    _connectivitySub = null;
    _initialized = false;

    print("🛑 SimpleSyncManager stopped");
  }
}
