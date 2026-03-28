import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:repo_master/services/repository.dart';
import '../data/prefernces.dart';
import '../database/car_action_dao.dart';
import '../database/car_master_dao.dart';
import '../database/car_master_table.dart';
import '../models/car_action_model.dart';
import '../models/car_master_model.dart';
import '../utils/util_class.dart';
import 'end_points.dart';
import '../database/car_master_dao.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
class CarApiService {
  // ✅ 1. GET ALL CARS (Initial load and sync)
  // ✅ 1. GET ALL CARS (Initial load and sync) - UPDATED TO POST
  static final ValueNotifier<String> syncStatus = ValueNotifier('');
  static final ValueNotifier<int> syncProgress = ValueNotifier(0);
  static Future<List<CarMasterModel>> fetchAllCarsOld() async {
    try {
      // Get user details for authentication
      final dataStr = await Preferences.getUserDetails();
      if (dataStr == null || dataStr.isEmpty) {
        print("❌ No user details found for fetching cars");
        throw Exception("No user details found");
      }

      final data = jsonDecode(dataStr);
      final deviceId = data["device_token"]?.toString() ?? "";
      final userId = data["admin_id"]?.toString() ?? "";

      if (deviceId.isEmpty || userId.isEmpty) {
        print("❌ Missing device_token or admin_id");
        throw Exception("Missing authentication data");
      }

      // Check internet connection
      final internet = await UtilClass.checkInternet();
      if (!internet) {
        print("❌ No internet connection");
        throw Exception("No internet connection");
      }

      print("🌐 Fetching all cars from backend...");

      // Use Repository.postApiRawService instead of http.get
      final response = await Repository.postApiRawService(
        EndPoints.getAllCarsMainData, // This should be your cars endpoint
        {'device_token': deviceId, 'admin_id': userId},
      );

      // Handle response
      dynamic parsed;
      if (response is String) {
        parsed = json.decode(response);
      } else {
        parsed = response;
      }
      print("sk fetchAllCars ${parsed}");

      // Check if response is successful
      if (parsed is Map && parsed["status"] == true) {
        // Safely access nested data
        final data = parsed["data"];
        if (data != null && data is Map) {
          final cars = data["cars"];

          if (cars != null && cars is List) {
            print("📥 Fetched ${cars.length} cars from backend");

            return cars
                .where((e) => e is Map)
                .map((e) => CarMasterModel.fromJson(e as Map<String, dynamic>))
                .toList();
          } else {
            print("❌ 'cars' is not a List or is null");
            throw Exception("Invalid cars data format");
          }
        } else {
          print("❌ 'data' is null or not a Map");
          throw Exception("Invalid response format");
        }
      } else {
        final errorMsg = parsed is Map
            ? parsed["message"]?.toString()
            : "Failed to load cars";
        print("❌ API returned error: $errorMsg");
        throw Exception(errorMsg ?? "Failed to load cars");
      }
    } catch (e, stackTrace) {
      print("❌ Error in fetchAllCars: $e");
      print("❌ Stack trace: $stackTrace");
      rethrow;
    }
  }

  // ✅ 2. SYNC CARS TO BACKEND (POST local updates)
  static Future<bool> syncCars(List<Map<String, dynamic>> cars) async {
    try {
      await CarMasterDao.printDuplicateRegNumbers();

      // ✅ GET LAST SYNC TIME FROM DB
      final lastSyncTime = await CarMasterDao.getLastSyncTime();
      // Get user details for authentication
      final dataStr = await Preferences.getUserDetails();
      if (dataStr == null || dataStr.isEmpty) {
        print("❌ No user details found for sync");
        return false;
      }

      final data = jsonDecode(dataStr);
      final deviceId = data["device_token"]?.toString() ?? "";
      final userId = data["admin_id"]?.toString() ?? "";

      if (deviceId.isEmpty || userId.isEmpty) {
        print("❌ Missing device_token or admin_id for sync");
        return false;
      }

      // Check internet connection
      final internet = await UtilClass.checkInternet();
      if (!internet) {
        print("❌ No internet connection for sync");
        return false;
      }

      // ✅ FILTER & FORMAT CARS FOR API
      final List<Map<String, dynamic>> formattedCars = cars.map((car) {
        print("555CarIDBI ${car["backend_car_id"]} ");
        print("555CarIDCCII ${car["car_id"]} ");

        // Format updated_at to required format
        String? formattedUpdatedAt;
        if (car["updated_at"] != null) {
          formattedUpdatedAt = _formatDateTimeForApi(car["updated_at"]);
        }

        return {
          "car_id": car["backend_car_id"] ?? car["car_id"], // IMPORTANT
          "status": car["status"],
          if (car["gps_location"] != null) "gps_location": car["gps_location"],
          if (car["location_details"] != null)
            "location_details": car["location_details"],
          if (car["notes"] != null) "notes": car["notes"],
          if (car["photo"] != null) "photo": car["photo"],
          if (formattedUpdatedAt != null) "updated_at": formattedUpdatedAt,
        };
      }).toList();

      if (formattedCars.isEmpty) {
        print("⚠️ No valid cars to sync");
        return true;
      }

      print("🔄 Syncing ${cars.length} cars to backend...");

      // Format last_sync to required format
      String? formattedLastSync;
      if (lastSyncTime != null && lastSyncTime != "Never") {
        formattedLastSync = _formatDateTimeForApi(lastSyncTime);
      }

      // Prepare sync payload
      final payload = {
        'device_token': deviceId,
        'admin_id': userId,
        if (formattedLastSync != null) "last_sync": formattedLastSync,
        'cars': formattedCars,
      };
      print("888masterPendings ${payload}");

      // Call your existing Repository method
      final response = await Repository.postApiRawService(
        EndPoints.syncMasterCarsEndpoint,
        payload,
      );

      // Handle response
      dynamic parsed;
      if (response is String) {
        parsed = json.decode(response);
      } else {
        parsed = response;
      }

      // Check if sync was successful
      if (parsed is Map && parsed["success"] == true) {
        print("888Successfully synced ${cars.length} master cars");
        return true;
      } else {
        final errorMsg = parsed is Map
            ? parsed["message"]?.toString()
            : "Sync failed";
        print("❌ Car sync failed: $errorMsg");
        return false;
      }
    } catch (e) {
      print("❌ Error syncing cars: $e");
      return false;
    }
  }

  // Helper method to format DateTime for API
  static String _formatDateTimeForApi(dynamic dateTimeValue) {
    try {
      DateTime dateTime;

      // Handle different input types
      if (dateTimeValue is DateTime) {
        dateTime = dateTimeValue;
      } else if (dateTimeValue is String) {
        // Try to parse ISO string first (2025-12-30T15:08:15.735504)
        dateTime =
            DateTime.tryParse(dateTimeValue) ??
            // Try to parse other formats
            DateTime.tryParse(dateTimeValue.replaceAll("T", " ")) ??
            // Return current time if parsing fails
            DateTime.now();
      } else {
        return DateTime.now().toLocal().toString().split('.')[0];
      }

      // Convert to local time and format
      final localDateTime = dateTime.toLocal();

      // Format: yyyy-MM-dd HH:mm:ss
      final year = localDateTime.year.toString().padLeft(4, '0');
      final month = localDateTime.month.toString().padLeft(2, '0');
      final day = localDateTime.day.toString().padLeft(2, '0');
      final hour = localDateTime.hour.toString().padLeft(2, '0');
      final minute = localDateTime.minute.toString().padLeft(2, '0');
      final second = localDateTime.second.toString().padLeft(2, '0');

      return '$year-$month-$day $hour:$minute:$second';
    } catch (e) {
      print("Error formatting date: $e");
      // Return current time in correct format as fallback
      final now = DateTime.now().toLocal();
      final year = now.year.toString().padLeft(4, '0');
      final month = now.month.toString().padLeft(2, '0');
      final day = now.day.toString().padLeft(2, '0');
      final hour = now.hour.toString().padLeft(2, '0');
      final minute = now.minute.toString().padLeft(2, '0');
      final second = now.second.toString().padLeft(2, '0');

      return '$year-$month-$day $hour:$minute:$second';
    }
  }

  // Alternative using intl package (if you have it)
  // import 'package:intl/intl.dart';
  // static String _formatDateTimeForApi(dynamic dateTimeValue) {
  //   try {
  //     DateTime dateTime;
  //     if (dateTimeValue is DateTime) {
  //       dateTime = dateTimeValue;
  //     } else if (dateTimeValue is String) {
  //       dateTime = DateTime.tryParse(dateTimeValue) ?? DateTime.now();
  //     } else {
  //       dateTime = DateTime.now();
  //     }
  //
  //     final formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
  //     return formatter.format(dateTime.toLocal());
  //   } catch (e) {
  //     return DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
  //   }
  // }

  // Add this helper function at the top of your file
  String formatDateTimeForBackend(dynamic dateInput) {
    try {
      DateTime dateTime;

      if (dateInput is DateTime) {
        dateTime = dateInput;
      } else if (dateInput is String) {
        String dateStr = dateInput.toString();

        // Try different formats
        if (dateStr.contains('T')) {
          dateTime = DateTime.parse(dateStr);
        } else if (dateStr.contains(' ')) {
          dateTime = DateTime.parse(dateStr.replaceAll(' ', 'T'));
        } else if (dateStr.length == 13 && int.tryParse(dateStr) != null) {
          dateTime = DateTime.fromMillisecondsSinceEpoch(int.parse(dateStr));
        } else {
          dateTime = DateTime.now();
        }
      } else if (dateInput is int) {
        dateTime = DateTime.fromMillisecondsSinceEpoch(dateInput);
      } else {
        dateTime = DateTime.now();
      }

      // Format: YYYY-MM-DD HH:mm:ss
      return "${dateTime.year.toString().padLeft(4, '0')}-"
          "${dateTime.month.toString().padLeft(2, '0')}-"
          "${dateTime.day.toString().padLeft(2, '0')} "
          "${dateTime.hour.toString().padLeft(2, '0')}:"
          "${dateTime.minute.toString().padLeft(2, '0')}:"
          "${dateTime.second.toString().padLeft(2, '0')}";
    } catch (e) {
      print("Date formatting error: $e");
      final now = DateTime.now();
      return "${now.year.toString().padLeft(4, '0')}-"
          "${now.month.toString().padLeft(2, '0')}-"
          "${now.day.toString().padLeft(2, '0')} "
          "${now.hour.toString().padLeft(2, '0')}:"
          "${now.minute.toString().padLeft(2, '0')}:"
          "${now.second.toString().padLeft(2, '0')}";
    }
  }

  // ✅ 3. SYNC ACTIONS TO BACKEND (POST local actions)
  static Future<bool> syncActions(List<Map<String, dynamic>> actions) async {
    try {
      // Get user details for authentication
      final dataStr = await Preferences.getUserDetails();
      if (dataStr == null || dataStr.isEmpty) {
        print("❌ No user details found for sync");
        return false;
      }

      final List<Map<String, dynamic>> formattedActions = actions.map((action) {
        // Format the searched_at field to match backend format
        String formattedSearchedAt = "";

        if (action["searched_at"] != null) {
          try {
            // Parse the existing date string
            DateTime? dateTime;

            // Handle different date string formats
            if (action["searched_at"] is DateTime) {
              dateTime = action["searched_at"];
            } else if (action["searched_at"] is String) {
              String dateStr = action["searched_at"].toString();

              // Try parsing ISO format first (2026-01-06T10:45:46.777764)
              if (dateStr.contains('T')) {
                dateTime = DateTime.tryParse(dateStr);
              }
              // Try parsing regular datetime format (2025-12-15 16:05:00)
              else if (dateStr.contains(' ')) {
                dateTime = DateTime.tryParse(dateStr.replaceAll(' ', 'T'));
              }
              // Try parsing as milliseconds since epoch
              else if (dateStr.length == 13 && int.tryParse(dateStr) != null) {
                dateTime = DateTime.fromMillisecondsSinceEpoch(int.parse(dateStr));
              }
            }

            // Format to YYYY-MM-DD HH:mm:ss
            if (dateTime != null) {
              formattedSearchedAt = "${dateTime.year.toString().padLeft(4, '0')}-"
                  "${dateTime.month.toString().padLeft(2, '0')}-"
                  "${dateTime.day.toString().padLeft(2, '0')} "
                  "${dateTime.hour.toString().padLeft(2, '0')}:"
                  "${dateTime.minute.toString().padLeft(2, '0')}:"
                  "${dateTime.second.toString().padLeft(2, '0')}";
            } else {
              // Fallback to current time if parsing fails
              final now = DateTime.now();
              formattedSearchedAt = "${now.year.toString().padLeft(4, '0')}-"
                  "${now.month.toString().padLeft(2, '0')}-"
                  "${now.day.toString().padLeft(2, '0')} "
                  "${now.hour.toString().padLeft(2, '0')}:"
                  "${now.minute.toString().padLeft(2, '0')}:"
                  "${now.second.toString().padLeft(2, '0')}";
            }
          } catch (e) {
            print("Error formatting date: $e");
            // Fallback to current time
            final now = DateTime.now();
            formattedSearchedAt = "${now.year.toString().padLeft(4, '0')}-"
                "${now.month.toString().padLeft(2, '0')}-"
                "${now.day.toString().padLeft(2, '0')} "
                "${now.hour.toString().padLeft(2, '0')}:"
                "${now.minute.toString().padLeft(2, '0')}:"
                "${now.second.toString().padLeft(2, '0')}";
          }
        } else {
          // If no searched_at, use current time
          final now = DateTime.now();
          formattedSearchedAt = "${now.year.toString().padLeft(4, '0')}-"
              "${now.month.toString().padLeft(2, '0')}-"
              "${now.day.toString().padLeft(2, '0')} "
              "${now.hour.toString().padLeft(2, '0')}:"
              "${now.minute.toString().padLeft(2, '0')}:"
              "${now.second.toString().padLeft(2, '0')}";
        }

        return {
          "reg_no": action["reg_no"].toString(),
          "car_id": action["backend_car_id"] ?? action["car_id"], // IMPORTANT
          "car_make": action["car_make"].toString(),
          "status": action["status"].toString(),
          if (action["photo"] != null) "photo": action["photo"],
          "found": action["found"] ?? 0,
          if (action["gps_location"] != null)
            "gps_location": action["gps_location"].toString(),
          if (action["location_details"] != null)
            "location_details": action["location_details"],
          if (action["notes"] != null) "notes": action["notes"].toString(),
          "searched_at": formattedSearchedAt.toString(), // ✅ Now formatted correctly
        };
      }).toList();

      if (formattedActions.isEmpty) {
        print("⚠️ No valid actions to sync");
        return true;
      }

      final data = jsonDecode(dataStr);
      final deviceId = data["device_token"]?.toString() ?? "";
      final userId = data["admin_id"]?.toString() ?? "";

      if (deviceId.isEmpty || userId.isEmpty) {
        print("❌ Missing device_token or admin_id for sync");
        return false;
      }

      // Check internet connection
      final internet = await UtilClass.checkInternet();
      if (!internet) {
        print("❌ No internet connection for sync");
        return false;
      }

      print("🔄 Syncing ${actions.length} actions to backend...");
      print("📅 Formatted dates: ${formattedActions.map((a) => a['searched_at']).toList()}");

      // Prepare sync payload
      final payload = {
        'device_token': deviceId,
        'admin_id': userId,
        'searches': formattedActions,
      };
      print("55carActionsPayload: $payload");

      // Call your existing Repository method
      final response = await Repository.postApiRawService(
        EndPoints.syncActionsEndpoint, // You'll need to add this endpoint
        payload,
      );

      print("888 offline searches response: $response");

      // Handle response
      dynamic parsed;
      if (response is String) {
        parsed = json.decode(response);
      } else {
        parsed = response;
      }

      // Check if sync was successful
      if (parsed is Map && parsed["success"] == true) {
        print("Successfully synced ${actions.length} car actions");
        return true;
      } else {
        final errorMsg = parsed is Map
            ? parsed["message"]?.toString()
            : "Sync failed";
        print("❌ Action sync failed: $errorMsg");
        return false;
      }
    } catch (e) {
      print("❌ Error syncing actions: $e");
      return false;
    }
  }

  // ✅ 4. EXISTING METHOD - GET AGENT SEARCH MASTER DATA
  static Future<void> getAgentSearchMasterData() async {
    try {
      // Get user details
      final dataStr = await Preferences.getUserDetails();
      if (dataStr == null || dataStr.isEmpty) {
        print("❌ No user details found");
        return;
      }

      final data = jsonDecode(dataStr);
      final deviceId = data["device_token"]?.toString() ?? "";
      final userId = data["admin_id"]?.toString() ?? "";

      if (deviceId.isEmpty || userId.isEmpty) {
        print("❌ Missing device_token or admin_id");
        return;
      }

      // Check internet connection
      final internet = await UtilClass.checkInternet();
      if (!internet) {
        print("❌ No internet connection");
        return;
      }

      print("🌐 Fetching agent search master data...");

      try {
        final value = await Repository.postApiRawService(
          EndPoints.getAgentSearchMainData,
          {'device_token': deviceId, 'admin_id': userId},
        );

        UtilClass.hideProgress();

        // Handle different response formats
        dynamic parsed;
        if (value is String) {
          parsed = json.decode(value);
        } else {
          parsed = value;
        }

        // Check if parsed is Map and has status
        if (parsed is Map && parsed["status"] == true) {
          // Safely access nested data
          final data = parsed["data"];
          if (data != null && data is Map) {
            final cars = data["cars"];

            if (cars != null && cars is List) {
              final actions = cars
                  .where((e) => e is Map)
                  .map(
                    (e) => CarActionModel.fromJson(e as Map<String, dynamic>),
                  )
                  .toList();

              await CarActionDao.insertBackendActions(
                actions,
              ); // Updated method name
              print("✅ ${actions.length} search actions saved locally");
            } else {
              print("❌ 'cars' is not a List or is null");
            }
          } else {
            print("❌ 'data' is null or not a Map");
          }
        } else {
          final errorMsg = parsed is Map
              ? parsed["message"]?.toString()
              : "Failed to load matched cars";
          print("❌ API returned error: ${errorMsg ?? 'Unknown error'}");
        }
      } catch (e, stackTrace) {
        UtilClass.hideProgress();
        print("❌ API Error: $e");
        print("❌ Stack trace: $stackTrace");
        rethrow;
      }
    } catch (e) {
      UtilClass.hideProgress();
      print("❌ Error in getAgentSearchMasterData: $e");
      rethrow;
    }
  }

  // ✅ 5. HELPER METHOD - Get authentication token
  static Future<Map<String, String>> _getAuthHeaders() async {
    final dataStr = await Preferences.getUserDetails();
    if (dataStr == null || dataStr.isEmpty) {
      return {};
    }

    final data = jsonDecode(dataStr);
    final deviceId = data["device_token"]?.toString() ?? "";
    final userId = data["admin_id"]?.toString() ?? "";

    return {'device_token': deviceId, 'admin_id': userId};
  }

  // ✅ 6. COMPATIBILITY METHOD - Keep your existing code working
  static Future<List<CarMasterModel>> fetchCars() async {
    // Call the new method for compatibility
    return await fetchAllCarsOld();
  }

  //get new  and update master data cars

  // Add this method to CarApiService class

  // ✅ FETCH NEW AND UPDATED CARS FROM BACKEND
  static Future<List<CarMasterModel>> fetchNewAndUpdatedMasterCars({
    String? lastCreatedAt,
    String? lastUpdatedAt,
  }) async {
    try {
      // Get user details for authentication
      final dataStr = await Preferences.getUserDetails();
      if (dataStr == null || dataStr.isEmpty) {
        print("❌ No user details found");
        throw Exception("No user details found");
      }

      final data = jsonDecode(dataStr);
      final deviceId = data["device_token"]?.toString() ?? "";
      final userId = data["admin_id"]?.toString() ?? "";

      if (deviceId.isEmpty || userId.isEmpty) {
        print("❌ Missing device_token or admin_id");
        throw Exception("Missing authentication data");
      }

      // Check internet connection
      final internet = await UtilClass.checkInternet();
      if (!internet) {
        print("❌ No internet connection");
        throw Exception("No internet connection");
      }

      print("🌐 Fetching new/updated cars from backend...");

      // Prepare request body
      final Map<String, dynamic> requestBody = {
        'device_token': deviceId.toString(),
        'admin_id': userId.toString(),
      };

      // ✅ CRITICAL FIX: Determine which endpoint to call
      final bool isInitialFetch =
          (lastCreatedAt == null || lastCreatedAt.isEmpty) &&
          (lastUpdatedAt == null || lastUpdatedAt.isEmpty);

      String endpoint;

      if (isInitialFetch) {
        // 🆕 FIRST-TIME SYNC: Fetch all records
        endpoint = EndPoints.getAllCarsMainData; // Your "get all cars" endpoint
        print("🔄 Initial fetch: Getting ALL cars (no timestamps available)");
      } else {
        // 🔄 SUBSEQUENT SYNC: Fetch only new/updated records
        endpoint = EndPoints.getMasterUpdateCars; // Your "get updates" endpoint

        // Add timestamps to the request
        if (lastCreatedAt != null && lastCreatedAt.isNotEmpty) {
          requestBody['created_at'] = lastCreatedAt.toString();
        }
        if (lastUpdatedAt != null && lastUpdatedAt.isNotEmpty) {
          requestBody['updated_at'] = lastUpdatedAt.toString();
        }
        print(
          "📤 Fetching updates since: created_at=$lastCreatedAt, updated_at=$lastUpdatedAt",
        );
      }

      print("2Request bodyMD: $requestBody");
      print("2endpoint ${endpoint}");

      // Use Repository.postApiRawService
      final response = await Repository.postApiRawService(
        endpoint, // Your API endpoint
        requestBody,
      );

      // Handle response
      dynamic parsed;
      if (response is String) {
        parsed = json.decode(response);
      } else {
        parsed = response;
      }

      print(
        "📥 API Response: ${parsed is Map ? parsed["status"] : "Invalid format"}",
      );

      // Check if response is successful
      if (parsed is Map && parsed["status"] == true) {
        final responseData = parsed["data"];

        if (responseData != null && responseData is List) {
          print("✅ Fetched ${responseData.length} new/updated cars");

          return responseData
              .where((e) => e is Map)
              .map((e) => CarMasterModel.fromJson(e as Map<String, dynamic>))
              .toList();
        } else {
          print("⚠️ No data in response");
          return [];
        }
      } else {
        final errorMsg = parsed is Map
            ? parsed["message"]?.toString()
            : "Failed to fetch updates";
        print("❌ API error: $errorMsg");
        throw Exception(errorMsg ?? "Failed to fetch updates");
      }
    } catch (e, stackTrace) {
      print("❌ Error fetching new/updated cars: $e");
      print("❌ Stack trace: $stackTrace");
      rethrow;
    }
  }

  // ✅ FETCH ALL CARS (For initial sync)
  static Future<List<CarMasterModel>> fetchAllCars() async {
    // This is your existing method, keep it as is
    // Used for first-time sync only
    return await fetchNewAndUpdatedMasterCars(
      lastCreatedAt: null,
      lastUpdatedAt: null,
    );
  }
  // NEW: Paginated fetch with cursor
static Future<void> fetchAndInsertAllCarsPaginated() async {
    final prefs = await SharedPreferences.getInstance();
    final dataStr = await Preferences.getUserDetails();
    
    if (dataStr == null || dataStr.isEmpty) {
        throw Exception("No user details found");
    }
    
    final data = jsonDecode(dataStr);
    final deviceId = data["device_token"]?.toString() ?? "";
    final userId = data["admin_id"]?.toString() ?? "";
    
    // Resume from last saved car_id if interrupted
    // int lastCarId = prefs.getInt('sync_last_car_id') ?? 0;
    // bool hasMore = true;
    // int totalInserted = 0;
    // int pageNumber = 0;
    
    // print("📥 Starting paginated sync from car_id > $lastCarId");
    int lastCarId = prefs.getInt('sync_last_car_id') ?? 0;
bool hasMore = true;
int totalInserted = 0;
int pageNumber = 0;
int totalCars = 0;

syncStatus.value = "Starting sync...";
syncProgress.value = 0;

print("📥 Starting paginated sync from car_id > $lastCarId");
    
    while (hasMore) {
        try {
            pageNumber++;
            
            final response = await Repository.postApiRawService(
                EndPoints.getAllCarsMainData,
                {
                    'device_token': deviceId,
                    'admin_id': userId,
                    'last_car_id': lastCarId,
                    'limit': 10000,
                },
            );
            
            dynamic parsed;
            if (response is String) {
                parsed = json.decode(response);
            } else {
                parsed = response;
            }
            
            // if (parsed is! Map || parsed['status'] != true) {
            //     throw Exception(parsed['message'] ?? "API error");
            // }
            print("🔍 RAW PARSED: $parsed"); // ✅ ADD
print("🔍 STATUS: ${parsed['status']}"); // ✅ ADD
print("🔍 DATA TYPE: ${parsed['data'].runtimeType}"); // ✅ ADD

if (parsed is! Map || parsed['status'] != true) {
    print("❌ FAILED — full response: $parsed"); // ✅ ADD
    throw Exception(parsed['message'] ?? "API error");
}
            
//             final responseData = parsed['data'];
//             print("🔍 responseData: $responseData"); // ✅ ADD
// print("🔍 cars count: ${(responseData['cars'] as List).length}"); // ✅ ADD
// print("🔍 has_more: ${responseData['has_more']}"); // ✅ ADD
// print("🔍 last_car_id: ${responseData['last_car_id']}"); // ✅ ADD
//             final carsList = responseData['cars'] as List;
//             hasMore = responseData['has_more'] as bool;
//             lastCarId = responseData['last_car_id'] as int;
            final responseData = parsed['data'];
final carsList = responseData['cars'] as List;
hasMore = responseData['has_more'] as bool;
lastCarId = responseData['last_car_id'] as int;

// ✅ Get total from first page only
if (pageNumber == 1) {
    totalCars = (responseData['total_cars'] as int?) ?? 0;
    print("📊 Total cars to sync: $totalCars");
}
            if (carsList.isNotEmpty) {
                final cars = carsList
                    .where((e) => e is Map)
                    .map((e) => CarMasterModel.fromJson(e as Map<String, dynamic>))
                    .toList();
                
                // await CarMasterDao.insertInitialCars(cars);
                // totalInserted += cars.length;
                
                // // ✅ Save progress after every page
                // await prefs.setInt('sync_last_car_id', lastCarId);
                
                // print("📄 Page $pageNumber done — "
                //       "$totalInserted cars inserted, has_more=$hasMore");
                await CarMasterDao.insertInitialCars(cars);
totalInserted += cars.length;

// ✅ Update progress
final percent = totalCars > 0
    ? ((totalInserted / totalCars) * 100).clamp(0, 100).toInt()
    : 0;
syncProgress.value = percent;
syncStatus.value = "Syncing... $percent% ";

await prefs.setInt('sync_last_car_id', lastCarId);

print("📄 Page $pageNumber — $percent% — $totalInserted/$totalCars");
            }
            
            // Small delay — be kind to server with 100 users
            if (hasMore) {
                await Future.delayed(const Duration(milliseconds: 300));
            }
            
        // } catch (e) {
        //     print("❌ Paginated sync failed on page $pageNumber: $e");
        //     // Progress saved — will resume next launch
        //     rethrow;
        // }
        } catch (e) {
    syncStatus.value = "Sync incomplete — will retry on next launch";
    print("❌ Paginated sync failed on page $pageNumber: $e");
    rethrow;
}
    }
    
    // ✅ Only reaches here if ALL pages complete successfully
    // await prefs.remove('sync_last_car_id');        // clear page tracker
    // await prefs.setBool('initial_sync_complete', true); // mark fully done
    
    // print("✅ Paginated sync complete: $totalInserted total cars");
    syncProgress.value = 100;
syncStatus.value = "Sync complete! ✅";
await prefs.remove('sync_last_car_id');
await prefs.setBool('initial_sync_complete', true);

print("✅ Paginated sync complete: $totalInserted total cars");
}
}
