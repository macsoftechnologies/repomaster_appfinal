import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:repo_master/utils/my_colors.dart';
import '../../components/custom_app_header.dart';
import '../../models/matched_car_details.dart';
import '../../services/repository.dart';
import '../../services/end_points.dart';
import '../../utils/config.dart';
import '../../utils/util_class.dart';
import '../../data/prefernces.dart';

class MatchedCarDetailsScreen extends StatefulWidget {
  final String regNo;
  const MatchedCarDetailsScreen({super.key, required this.regNo});

  @override
  State<MatchedCarDetailsScreen> createState() =>
      _MatchedCarDetailsScreenState();
}

class _MatchedCarDetailsScreenState extends State<MatchedCarDetailsScreen> {
  late String regNo;

  MatchedCar? _car;
  List<SearchHistory> _history = [];

  String userName = "";
  String deviceId = "";
  String userId = "";

  // Pagination
  int _perPage = 10;
  int _currentPage = 1;
  bool _isLoading = false;
  bool _hasMore = true;
  int _totalPages = 1;

  // Platform detection
  bool get _isDesktop => kIsWeb || Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  @override
  void initState() {
    super.initState();
    loadUserData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)!.settings.arguments as Map?;
    regNo = args?["regNo"] ?? widget.regNo;
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _currentPage = 1;
      _history = [];
      _hasMore = true;
    });

    await _fetchData();
  }

  void loadUserData() async {
    final dataStr = await Preferences.getUserDetails();

    if (dataStr != null && dataStr.isNotEmpty) {
      final data = jsonDecode(dataStr);

      setState(() {
        userName = data["name"] ?? "";
        userId = data["admin_id"].toString();
        deviceId = data["device_token"].toString();
      });
    }
  }

  // Platform-specific alert dialog
  void _showPlatformAlertDialog({required BuildContext context, required String message}) {
    if (_isDesktop) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text("Information", style: TextStyle(fontSize: 14)),
          content: Text(message, style: TextStyle(fontSize: 12)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("OK", style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    } else {
      UtilClass.showAlertDialog(context: context, message: message);
    }
  }

  Future<void> _fetchData() async {
    if (!_hasMore) return;

    final internet = await UtilClass.checkInternet();

    if (!internet) {
      _showPlatformAlertDialog(
        context: context,
        message: Config.kNoInternet,
      );
      return;
    }

    final value = await Repository.postApiRawService(
      EndPoints.matchedCarsApi,
      {
        "reg_no": regNo,
        "device_token": deviceId.toString(),
        "page": _currentPage,
        'admin_id': userId.toString(),
      },
    );

    dynamic parsed = value is String ? json.decode(value) : value;

    final data = MatchedCarDetailResponse.fromJson(parsed);

    if (data.matchedCars.isNotEmpty) {
      setState(() {
        _car = data.matchedCars.first;

        // update perPage & totalPages from API
        _perPage = data.per_page;
        _totalPages = data.totalPages;

        // append API returned list
        _history.addAll(_car!.searchHistory);

        // update hasMore
        _hasMore = _currentPage < _totalPages;

        _isLoading = false;
        _currentPage += 1;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  String _formatDate(String dateString) {
    try {
      final dateTime = DateTime.parse(dateString);
      return "${dateTime.day}/${dateTime.month}/${dateTime.year}";
    } catch (e) {
      return dateString;
    }
  }

  String _formatDateTime(String dateString) {
    try {
      final dateTime = DateTime.parse(dateString);
      return "${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return dateString;
    }
  }

  // Helper function to get status color
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return Colors.green;
      case 'unverified':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final isDesktop = _isDesktop;

    return Scaffold(
      backgroundColor: isDesktop ? const Color(0xFFF8F9FA) : const Color(0xFFF1F4FF),
      body: Column(
        children: [
          CustomAppHeader(
            title:'${"matched_car_details_title".tr()}',
            onBack: () => Navigator.pop(context),
          ),

          Expanded(
            child: _isLoading
                ? Center(
              child: CircularProgressIndicator(
                color: Colors.deepPurple,
                strokeWidth: isDesktop ? 2 : 2,
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadInitialData,
              child: isDesktop
                  ? _buildDesktopContent(width, height)
                  : _buildMobileContent(width, height),
            ),
          ),
        ],
      ),
    );
  }

  // =========================== DESKTOP UI ===========================

  Widget _buildDesktopContent(double width, double height) {
  return SingleChildScrollView(
    physics: AlwaysScrollableScrollPhysics(),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: width * 0.03, // reduced
        vertical: height * 0.015, // reduced
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_car != null) _buildDesktopCarCard(width, height),
          SizedBox(height: 12), // reduced
          _buildDesktopSearchHistoryCard(width, height),
        ],
      ),
    ),
  );
}

Widget _buildDesktopCarCard(double width, double height) {
  final regNo = _car!.regNo.toString();
  final carMake = _car!.carMake.toString();
  final status = _car!.status.toString();
  final searchCount = _car!.searchHistory.length.toString();
  final createdAt = _car!.createdAt.toString();
  final formattedDate = _formatDate(createdAt);

  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10), // slightly reduced
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      children: [
        // Header
        Container(
          padding: EdgeInsets.all(12), // reduced
          decoration: BoxDecoration(
            color: MyColors.appThemeDark,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(10),
              topRight: Radius.circular(10),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "🚗 ${'car_details'.tr()}",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    "${'reg_no'.tr()}: $regNo",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(status),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Details
        Container(
          padding: EdgeInsets.all(12), // reduced
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDesktopDetailRow("${'reg_no'.tr()}", regNo, 13),
                    SizedBox(height: 8),
                    _buildDesktopDetailRow("${'car_model'.tr()}", carMake, 13),
                    SizedBox(height: 8),

                    // ✅ Bank Name (NULL SAFE, SAME LOGIC)
                    _buildDesktopDetailRow(
                      "${'bank_name'.tr()}",
                      (_car!.batchNumber ?? '')
                          .replaceAll(RegExp(r'[^a-zA-Z ]'), ''),
                      13,
                    ),

                    SizedBox(height: 8),
                    _buildDesktopDetailRow(
                        "${'created'.tr()}", formattedDate, 13),
                  ],
                ),
              ),

              SizedBox(width: 12),

              Expanded(
                flex: 1,
                child: Container(
                  padding: EdgeInsets.all(10), // reduced
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.blue[100]!),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.search,
                          size: 22, color: Colors.blue[600]),
                      SizedBox(height: 6),
                      Text(
                        "${'search_history'.tr()}",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[600],
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        "$searchCount",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.blue[600],
                        ),
                      ),
                      Text(
                        "Searches",
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildDesktopDetailRow(String label, String value, double fontSize) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: Colors.grey[600],
          fontWeight: FontWeight.w500,
        ),
      ),
      SizedBox(height: 3),
      Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6), // reduced
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Text(
          value,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: Color(0xFF333333),
          ),
        ),
      ),
    ],
  );
}

Widget _buildDesktopSearchHistoryCard(double width, double height) {
  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(12), // reduced
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(10),
              topRight: Radius.circular(10),
            ),
            border: Border(
              bottom: BorderSide(color: Colors.grey[200]!),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "📋 ${"search_history".tr()}",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                "${_history.length} Records",
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),

        Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              if (_history.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    "No Search History Found",
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ),

              if (_history.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 14,
                    headingRowHeight: 36,
                    dataRowHeight: 44,
                    columns: [
                      DataColumn(label: Text("${'s_no'.tr()}")),
                      DataColumn(label: Text("${'registration_no'.tr()}")),
                      DataColumn(label: Text("${'location_details'.tr()}")),
                      DataColumn(label: Text("${'notes'.tr()}")),
                      DataColumn(label: Text("${'searched_at'.tr()}")),
                    ],
                    rows: _history.asMap().entries.map((entry) {
                      final i = entry.key;
                      final h = entry.value;
                      return DataRow(
                        cells: [
                          DataCell(Text("${i + 1}")),
                          DataCell(Text(h.regNo ?? "-")),
                          DataCell(Text(h.locationDetails ?? "-")),
                          DataCell(Text(h.notes ?? "-")),
                          DataCell(
                              Text(_formatDateTime(h.searchedAt ?? "-"))),
                        ],
                      );
                    }).toList(),
                  ),
                ),

              if (_hasMore && _history.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: InkWell(
                    onTap: _fetchData,
                    child: Text(
                      "Load More History",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue[600],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}


  // =========================== MOBILE UI (ORIGINAL) ===========================

  Widget _buildMobileContent(double width, double height) {
    return SingleChildScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_car != null) _buildMobileCarCard(width, height),

          SizedBox(height: 12),

          _buildMobileSearchHistoryCard(width, height),
        ],
      ),
    );
  }

  Widget _buildMobileCarCard(double width, double height) {
  final regNo = _car!.regNo.toString();
  final carMake = _car!.carMake.toString();
  final status = _car!.status.toString();
  final searchCount = _car!.searchHistory.length.toString();
  final createdAt = _car!.createdAt.toString();
  final bankName = (_car!.batchNumber ?? '')
    .replaceAll(RegExp(r'[^a-zA-Z ]'), '');
  final formattedDate = _formatDate(createdAt);

  return GestureDetector(
    onTap: () {
      Navigator.pushNamed(
        context,
        Config.matchedCarDetailsRouteName,
        arguments: {
          'regNo': regNo,
        },
      );
    },
    child: Container(
      margin: EdgeInsets.symmetric(
        horizontal: width * 0.04,
        vertical: height * 0.0075,
      ),
      padding: EdgeInsets.all(width * 0.04),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // reg + badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                regNo,
                style: TextStyle(
                  fontSize: width * 0.05,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  vertical: height * 0.004,
                  horizontal: width * 0.03,
                ),
                decoration: BoxDecoration(
                  color: _getStatusColor(status),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: width * 0.033,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: height * 0.008),

          Text(
            carMake,
            style: TextStyle(fontSize: width * 0.038, color: Colors.black54),
          ),

          SizedBox(height: height * 0.006),

          /// ✅ Added Bank Name Here
          Text(
            "Bank Name: $bankName",
            style: TextStyle(
              fontSize: width * 0.038,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),

          SizedBox(height: height * 0.008),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_today,
                      size: 18, color: Colors.black54),
                  SizedBox(width: 6),
                  Text(
                    formattedDate,
                    style: TextStyle(
                      fontSize: width * 0.04,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
              Text(
                "🔍 $searchCount ${"searches".tr()}",
                style: TextStyle(
                    fontSize: width * 0.04, color: Colors.blue),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

  Widget _buildMobileSearchHistoryCard(double width, double height) {
    return Container(
      margin: EdgeInsets.all(width * 0.04),
      padding: EdgeInsets.all(width * 0.045),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 3)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${"search_history".tr()}",
            style: TextStyle(
              fontSize: width * 0.05,
              fontWeight: FontWeight.bold,
            ),
          ),

          SizedBox(height: 12),

          if (_history.isEmpty)
            Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text("No search history found"),
              ),
            ),

          // 🔥 List of Cards
          ListView.builder(
            physics: NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemCount: _history.length,
            itemBuilder: (context, index) {
              return _buildMobileHistoryItem(
                index: index,
                h: _history[index],
                width: width,
                height: height,
              );
            },
          ),

          if (_hasMore)
            Center(
              child: TextButton(
                onPressed: _fetchData,
                child: Text("Load more"),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileHistoryItem({
    required int index,
    required SearchHistory h,
    required double width,
    required double height,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: MyColors.appThemeLight,
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 3,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🔥 S. No Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${"s_no".tr()}: ${index + 1}",
                style: TextStyle(
                  fontSize: width * 0.04,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              Text(
                _formatDate(h.searchedAt ?? "-"),
                style: TextStyle(
                  fontSize: width * 0.036,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),

          SizedBox(height: 8),

          _mobileItemRow("${"reg_num".tr()}", h.regNo ?? "-"),
          _mobileItemRow("${"location".tr()}", h.locationDetails ?? "No details"),
          _mobileItemRow("${"notes".tr()}", h.notes ?? "No remarks"),
        ],
      ),
    );
  }

  Widget _mobileItemRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text("$title:")),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}