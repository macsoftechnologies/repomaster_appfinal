import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../components/custom_app_header.dart';
import 'package:repo_master/utils/my_colors.dart';
import '../../data/prefernces.dart';
import '../../helpers/smart_sync_manager.dart';
import '../../services/end_points.dart';
import '../../services/repository.dart';
import '../../utils/config.dart';
import '../../utils/util_class.dart';

class MatchedCarsScreen extends StatefulWidget {
  const MatchedCarsScreen({super.key});

  @override
  State<MatchedCarsScreen> createState() => _MatchedCarsScreenState();
}

class _MatchedCarsScreenState extends State<MatchedCarsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;

  String userName = "";
  String deviceId = "";
  String userId = "";

  // Pagination variables
  List<dynamic> _data = [];
  List<dynamic> _batches = [];
  int _currentPage = 1;
  int _totalPages = 0;
  int _totalCount = 0;
  int _totalSearched = 0;
  bool _isLoading = false;
  bool _hasError = false;
  bool _hasMore = true;
  String _errorMessage = '';

  // Cache platform detection
  late final bool _isDesktop;

  // Cached filtered data
  List<dynamic> _filteredData = [];

  void _updateFilteredData() {
    if (_searchController.text.isEmpty) {
      _filteredData = _data;
    } else {
      final query = _searchController.text.toLowerCase();
      _filteredData = _data.where((item) {
        final regNo = item['reg_no']?.toString().toLowerCase() ?? '';
        return regNo.contains(query);
      }).toList();
    }
  }

  @override
  void initState() {
    super.initState();
    _isDesktop = kIsWeb || Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    _scrollController.addListener(_onScroll);
    _searchController.addListener(_onSearchChanged);
    _initAsync();
  }

  void _onSearchChanged() {
    // Debounce search to avoid excessive rebuilds
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _updateFilteredData();
        });
      }
    });
  }

  Future<void> _initAsync() async {
    await loadUserData();
    if (!mounted) return;
    
    // Run session check and data load in parallel for faster loading
    await Future.wait([
      _checkSession(),
      _loadInitialData(),
    ]);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  Future<void> loadUserData() async {
    final dataStr = await Preferences.getUserDetails();
    if (!mounted) return;

    if (dataStr != null && dataStr.isNotEmpty) {
      final data = jsonDecode(dataStr);
      setState(() {
        userName = data["name"] ?? "";
        userId = data["admin_id"].toString();
        deviceId = data["device_token"].toString();
      });
    }
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _currentPage = 1;
      _data = [];
      _batches = [];
      _filteredData = [];
    });

    await _fetchData(page: 1, isInitial: true);
  }

  void _loadMoreData() {
    if (!_isLoading && _hasMore && _currentPage < _totalPages) {
      _fetchData(page: _currentPage + 1);
    }
  }

  // Platform-specific alert dialog
  void _showPlatformAlertDialog({required BuildContext context, required String message}) {
    if (_isDesktop) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Information", style: TextStyle(fontSize: 14)),
          content: Text(message, style: const TextStyle(fontSize: 12)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK", style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    } else {
      UtilClass.showAlertDialog(context: context, message: message);
    }
  }

  Future<void> _fetchData({required int page, bool isInitial = false}) async {
    if (_isLoading && !isInitial) return; // Prevent duplicate calls

    setState(() {
      _isLoading = true;
      if (isInitial) {
        _hasError = false;
      }
    });

    final internet = await UtilClass.checkInternet();

    if (!internet) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = Config.kNoInternet;
      });
      if (isInitial) {
        _showPlatformAlertDialog(context: context, message: Config.kNoInternet);
      }
      return;
    }

    try {
      final requestBody = {
        'device_token': deviceId,
        'admin_id': userId,
        "page": page,
      };

      final value = await Repository.postApiRawService(
        EndPoints.matchedCarsApi,
        requestBody,
      );

      if (!mounted) return;

      // Handle different response formats
      dynamic parsed;
      if (value is String) {
        parsed = json.decode(value);
      } else {
        parsed = value;
      }

      if (parsed["success"] == true) {
        final newData = List.from(parsed["matched_cars"] ?? []);
        final batches = List.from(parsed["batches"] ?? []);
        final totalPages = parsed["total_pages"] ?? 1;
        final totalSearched = int.tryParse(parsed["total_searched"]?.toString() ?? "0") ?? 0;

        if (!mounted) return;

        setState(() {
          if (page == 1) {
            _data = newData;
            _batches = batches;
          } else {
            _data.addAll(newData);
          }
          _currentPage = page;
          _totalPages = totalPages;
          _totalSearched = totalSearched;
          _totalCount = _data.length;
          _hasMore = page < totalPages;
          _isLoading = false;
          _hasError = false;
          _updateFilteredData();
        });
      } else {
        if (!mounted) return;
        final errorMsg = parsed["message"] ?? "Failed to load matched cars";
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = errorMsg;
        });
      }
    } catch (e, stackTrace) {
      debugPrint("❌ API Error: $e");
      debugPrint("❌ Stack trace: $stackTrace");
      
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = "Connection error: ${e.toString()}";
      });
      if (isInitial) {
        _showPlatformAlertDialog(context: context, message: e.toString());
      }
    }
  }

  Future<void> _checkSession() async {
    try {
      final value = await Repository.postApiRawService(
        EndPoints.sessionCheckEndpoint,
        {
          'device_token': deviceId,
          'admin_id': userId,
        },
      ).timeout(const Duration(seconds: 5)); // Add timeout to prevent blocking

      if (!mounted) return;

      // Handle different response formats
      dynamic parsed;
      if (value is String) {
        parsed = json.decode(value);
      } else {
        parsed = value;
      }

      if (parsed is Map && parsed.containsKey('code')) {
        final String code = parsed['code']?.toString() ?? '';
        if (code == 'AUTH_02') {
          SimpleSyncManager().stop();
          await Preferences.clearPreference();

          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                parsed["message"] ?? "Session terminated due to login from another device.",
                style: const TextStyle(fontSize: 14),
              ),
              duration: const Duration(seconds: 2),
              backgroundColor: Colors.red,
            ),
          );

          await Future.delayed(const Duration(seconds: 2));

          if (!mounted) return;
          Navigator.pushNamedAndRemoveUntil(
            context,
            Config.loginRouteName,
            (route) => false,
          );
        }
      }
    } catch (e) {
      // Silently fail session check to not block the UI
      debugPrint("⚠️ Session check failed: $e");
    }
  }

  void _resetSearch() {
    setState(() {
      _searchController.clear();
      _updateFilteredData();
    });
  }

  void _retryAPI() {
    _loadInitialData();
  }

  void _refreshData() {
    _loadInitialData();
  }

  Widget _buildLoadingIndicator() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(
              color: MyColors.appThemeDark,
            ),
            const SizedBox(height: 10),
            const Text(
              "Loading more cars...",
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF444444),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEndOfList() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: Text(
          _data.isEmpty ? "No cars available" : "All cars loaded",
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF666666),
          ),
        ),
      ),
    );
  }

  // Helper function to format date
  String _formatDate(String dateString) {
    try {
      final dateTime = DateTime.parse(dateString);
      return "${dateTime.day}/${dateTime.month}/${dateTime.year}";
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

  // Helper function to get status color for car
  Color _getStatusColorForCar(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return Colors.green;
      case 'unverified':
        return MyColors.appThemeDark;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;

    // Platform-specific dimensions
    final double horizontalPadding = _isDesktop ? 16.0 : width * 0.04;
    final double verticalSpacing = _isDesktop ? 12.0 : height * 0.01;
    final double cardSpacing = _isDesktop ? 12.0 : height * 0.0075;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F4FF),
      body: Column(
        children: [
          CustomAppHeader(
            title: "matched_cars_title".tr(),
            onBack: () {
              Navigator.pop(context);
            },
          ),

          // Desktop-specific summary bar - Compact version
          if (_isDesktop && _filteredData.isNotEmpty && !_isLoading)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 8, horizontal: horizontalPadding),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Colors.grey[200]!, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.search, size: 12, color: Colors.blue[600]),
                            const SizedBox(width: 4),
                            Text(
                              "Total Searched: $_totalSearched",
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.blue[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.car_rental, size: 12, color: Colors.green[600]),
                            const SizedBox(width: 4),
                            Text(
                              "Matched: ${_data.length}",
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.green[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Text(
                          "Page $_currentPage of $_totalPages",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Mobile-specific stats (original)
          if (!_isDesktop && _filteredData.isNotEmpty && !_isLoading)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: width * 0.04, vertical: height * 0.01),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Total: $_totalSearched searched",
                    style: TextStyle(
                      fontSize: width * 0.032,
                      color: const Color(0xFF666666),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    "Page $_currentPage of $_totalPages",
                    style: TextStyle(
                      fontSize: width * 0.032,
                      color: const Color(0xFF666666),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    "Loaded: ${_data.length} cars",
                    style: TextStyle(
                      fontSize: width * 0.032,
                      color: const Color(0xFF666666),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

          SizedBox(height: verticalSpacing),

          // Loading Indicator for initial load
          if (_isLoading && _data.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: MyColors.appThemeDark,
                      strokeWidth: 2,
                    ),
                    SizedBox(height: height * 0.02),
                    Text(
                      "Loading matched cars...",
                      style: TextStyle(
                        fontSize: _isDesktop ? 14 : width * 0.04,
                        color: const Color(0xFF444444),
                      ),
                    ),
                    SizedBox(height: height * 0.01),
                    Text(
                      "Page $_currentPage of $_totalPages",
                      style: TextStyle(
                        fontSize: _isDesktop ? 12 : width * 0.03,
                        color: const Color(0xFF666666),
                      ),
                    ),
                  ],
                ),
              ),
            )
          // Error State
          else if (_hasError && _data.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: _isDesktop ? 60 : width * 0.25,
                      color: Colors.red[400],
                    ),
                    SizedBox(height: height * 0.02),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: _isDesktop ? 60 : width * 0.1),
                      child: Text(
                        _errorMessage,
                        style: TextStyle(
                          fontSize: _isDesktop ? 14 : width * 0.04,
                          color: const Color(0xFF444444),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    SizedBox(height: height * 0.02),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Container(
                        decoration: BoxDecoration(
                          color: MyColors.appThemeDark,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: _isDesktop
                              ? [
                                  BoxShadow(
                                    color: MyColors.appThemeDark.withOpacity(0.3),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _retryAPI,
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: _isDesktop ? 24 : width * 0.06,
                                vertical: _isDesktop ? 10 : height * 0.015,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.refresh, color: Colors.white, size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Retry",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: _isDesktop ? 12 : width * 0.035,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          // Main Content
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  _refreshData();
                },
                child: _isDesktop
                    ? _buildDesktopContent(width, height, horizontalPadding, cardSpacing)
                    : _buildMobileContent(width, height, horizontalPadding, cardSpacing),
              ),
            ),
        ],
      ),
    );
  }

  // =========================== DESKTOP UI ===========================

  Widget _buildDesktopContent(double width, double height, double horizontalPadding, double cardSpacing) {
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(horizontalPadding),
            child: Column(
              children: [
                // Desktop Header Summary - Compact version
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: MyColors.appThemeDark,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: MyColors.appThemeDark.withOpacity(0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "🚗 ${"matched_cars_title".tr()}",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: MyColors.redColorLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "Matched: ${_data.length}",
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Found ${_data.length} matching vehicles out of $_totalSearched total searches",
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Desktop Search Row - Compact version
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  color: Colors.white,
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  decoration: InputDecoration(
                                    hintText: "Search by registration number...",
                                    hintStyle: TextStyle(color: Colors.grey[600], fontSize: 13),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    prefixIcon: Icon(Icons.search, color: Colors.grey[600], size: 18),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Search Button with hover
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0a8dff),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      FocusScope.of(context).unfocus();
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.search, size: 16, color: Colors.white),
                                          const SizedBox(width: 6),
                                          Text(
                                            "search".tr(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Reset Button with hover
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey[600],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: _resetSearch,
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.refresh, size: 16, color: Colors.white),
                                          const SizedBox(width: 6),
                                          Text(
                                            "reset".tr(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),

        // Cars List
        if (_filteredData.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 4),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final item = _filteredData[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _buildDesktopCarCard(item, width, height),
                  );
                },
                childCount: _filteredData.length,
              ),
            ),
          )
        else if (!_isLoading)
          SliverToBoxAdapter(
            child: _buildDesktopNoCarsView(width, height, horizontalPadding),
          ),

        // Loading more indicator
        if (_isLoading && _data.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      color: MyColors.appThemeDark,
                      strokeWidth: 2,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "Loading more cars...",
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF444444),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // End of list indicator
        if (!_hasMore && _data.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  "All ${_data.length} cars loaded",
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF666666),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopCarCard(dynamic item, double width, double height) {
    final regNo = item['reg_no']?.toString() ?? 'N/A';
    final carMake = item['car_make']?.toString() ?? 'No model information';
    final status = item['status']?.toString() ?? 'Unverified';
    final searchCount = item['search_count']?.toString() ?? '0';
    final bankName = item['bank_name']?.toString() ?? '-';
    final createdAt = item['created_at']?.toString() ?? '';
    final formattedDate = _formatDate(createdAt);
    final batch = item['batch_number']?.toString() ?? '-';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(color: Colors.grey[200]!, width: 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              Navigator.pushNamed(
                context,
                Config.matchedCarDetailsRouteName,
                arguments: {'regNo': regNo},
              );
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Left side: Icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: MyColors.cardBackColor5.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: MyColors.appThemeDark1.withOpacity(0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.car_rental,
                        size: 20,
                        color: _getStatusColorForCar(status),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Middle: regNo, carMake, batch/bank
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          regNo,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF333333),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Text(
                            carMake,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF666666),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(
  "Bank Name: $bankName",
  style: const TextStyle(
    fontSize: 12,
    color: Color(0xFF666666),
    fontWeight: FontWeight.w500,
  ),
),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Right side: date
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 12, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        formattedDate,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),

                  // Status
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      status,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Search count
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[100]!),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search, size: 12, color: Colors.blue[600]),
                        const SizedBox(width: 4),
                        Text(
                          searchCount,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopNoCarsView(double width, double height, double horizontalPadding) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.all(horizontalPadding),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.car_repair,
            size: 50,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 12),
          Text(
            _data.isEmpty ? "🚫 No Matched Cars Found" : "🚫 No Matching Results",
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _data.isEmpty
                ? "There are currently no matched cars in the system."
                : "No cars match your search criteria.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 16),
          if (_hasError)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                decoration: BoxDecoration(
                  color: MyColors.appThemeDark,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _retryAPI,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh, color: Colors.white, size: 14),
                          SizedBox(width: 6),
                          Text(
                            "Try Again",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================== MOBILE UI (ORIGINAL) ===========================

  Widget _buildMobileContent(double width, double height, double horizontalPadding, double cardSpacing) {
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        // Header Summary Section
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(horizontalPadding),
            child: Column(
              children: [
                // -------- Header summary section ----------
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(width * 0.05),
                  decoration: BoxDecoration(
                    color: MyColors.appThemeDark,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "matched_cars_title".tr(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: height * 0.01),
                      Text(
                        "Matched ${_data.length} out of $_totalSearched searched cars",
                        style: TextStyle(
                          fontSize: width * 0.04,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: height * 0.01),
                      Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            vertical: height * 0.008,
                            horizontal: width * 0.04,
                          ),
                          decoration: BoxDecoration(
                            color: MyColors.redColorLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "${"total".tr()}: ${_data.length}",
                            style: TextStyle(
                              fontSize: width * 0.05,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    ],
                  ),
                ),

                SizedBox(height: height * 0.02),

                // -------- Search Row ----------
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: "Search by reg no ",
                          hintStyle: const TextStyle(color: Colors.grey),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: EdgeInsets.all(width * 0.03),
                          fillColor: Colors.white,
                          filled: true,
                        ),
                      ),
                    ),
                    SizedBox(width: width * 0.03),
                    Container(
                      padding: EdgeInsets.all(width * 0.03),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0a8dff),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text("search".tr(), style: const TextStyle(color: Colors.white)),
                    ),
                    SizedBox(width: width * 0.02),
                    GestureDetector(
                      onTap: _resetSearch,
                      child: Container(
                        padding: EdgeInsets.all(width * 0.03),
                        decoration: BoxDecoration(
                          color: Colors.grey,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text("reset".tr(), style: const TextStyle(color: Colors.white)),
                      ),
                    )
                  ],
                ),

                SizedBox(height: height * 0.015),
              ],
            ),
          ),
        ),

        // Cars List
        if (_filteredData.isNotEmpty)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return _buildMobileCarCard(_filteredData[index], width, height);
              },
              childCount: _filteredData.length,
            ),
          )
        else if (!_isLoading)
          SliverToBoxAdapter(
            child: _buildMobileNoCarsView(width, height),
          ),

        // Loading more indicator
        if (_isLoading && _data.isNotEmpty)
          SliverToBoxAdapter(
            child: _buildLoadingIndicator(),
          ),

        // End of list indicator
        if (!_hasMore && _data.isNotEmpty)
          SliverToBoxAdapter(
            child: _buildEndOfList(),
          ),
      ],
    );
  }

  Widget _buildMobileCarCard(dynamic item, double width, double height) {
  final regNo = item['reg_no']?.toString() ?? 'N/A';
  final carMake = item['car_make']?.toString() ?? 'No model information';
  final status = item['status']?.toString() ?? 'Unverified';
  final searchCount = item['search_count']?.toString() ?? '0';
  final bankName = item['bank_name']?.toString() ?? '-';
  final createdAt = item['created_at']?.toString() ?? '';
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
      margin: EdgeInsets.symmetric(horizontal: width * 0.04, vertical: height * 0.0075),
      padding: EdgeInsets.all(width * 0.04),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 3),
        ],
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
                    vertical: height * 0.004, horizontal: width * 0.03),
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
            style: TextStyle(
              fontSize: width * 0.038,
              color: Colors.black54,
            ),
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
                  const Icon(Icons.calendar_today,
                      size: 18, color: Colors.black54),
                  const SizedBox(width: 6),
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
                  fontSize: width * 0.04,
                  color: Colors.blue,
                ),
              )
            ],
          )
        ],
      ),
    ),
  );
}

  Widget _buildMobileNoCarsView(double width, double height) {
    return Center(
      child: Container(
        padding: EdgeInsets.all(width * 0.05),
        margin: EdgeInsets.all(width * 0.04),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE6E6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          _data.isEmpty ? "🚫 No matched cars found!" : "🚫 No matching results!",
          style: TextStyle(
            fontSize: width * 0.04,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFD60000),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}