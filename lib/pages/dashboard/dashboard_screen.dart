import 'dart:io' show Platform;
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'package:repo_master/utils/my_colors.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../components/custom_app_header.dart';
import '../../data/prefernces.dart';
import '../../helpers/smart_sync_manager.dart';
import '../../models/dashboard_model.dart';
import '../../services/end_points.dart';
import '../../services/repository.dart';
import '../../utils/config.dart';
import '../../utils/util_class.dart';

final String carIcon = "assets/images/sedan.png";
final String checkIcon = "assets/images/checked.png";
final String speedIcon = "assets/images/dashboardImg.png";
final String calendarIcon = "assets/images/calendar.png";
final String warningIcon = "assets/images/warning.png";

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardModel? dashboardModel;
  bool isLoading = true;

  String userName = "";
  String deviceId = "";
  String userId = "";

  @override
  void initState() {
    super.initState();
    _initAsync(); // 👈 async wrapper
  }

  Future<void> _initAsync() async {
    await loadUserData();        // ✅ must finish first
    if (!mounted) return; // 🚨 IMPORTANT
    await _checkSession();       // ✅ depends on user data
    if (!mounted) return; // 🚨 IMPORTANT
    await getDashboardDataAPI(); // ✅ after session check
  }

  Future <void> loadUserData() async {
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

  Future<void> _checkSession() async {
    final internet = await UtilClass.checkInternet();
    if (!internet) {

      return;
    }
    print("check session");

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

      }  else if (parsed is Map && parsed.containsKey('code')) {
        SimpleSyncManager().stop();
        // clear locally stored user data
        await Preferences.clearPreference();
        final String code = parsed['code']?.toString() ?? '';
        if (code == 'AUTH_02') {
          print("⚠️ Session expiration not handled by Repository, handling now");
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(value["message"] ?? "Session terminated due to login from another device..", style: TextStyle(fontSize: 14)),
              duration: Duration(seconds: 2),
              backgroundColor: Colors.green,
            ),
          );

          // Wait for snackbar
          await Future.delayed(const Duration(seconds: 2));

          // Reset navigation stack & go to Login
          Navigator.pushNamedAndRemoveUntil(
            context,
            Config.loginRouteName,
                (route) => false,
          );
        }
      }
    } catch (e, stackTrace) {
      UtilClass.hideProgress();
      print("❌ API Error: $e");


    }
  }

  Future <void> getDashboardDataAPI() async {
    setState(() {
      isLoading = true;
    });

    final internet = await UtilClass.checkInternet();
    final deviceId = await Preferences.getDeviceId();
    print("deviceID ${deviceId}");

    if (!internet) {
      setState(() {
        isLoading = false;
      });
      UtilClass.showAlertDialog(context: context, message: Config.kNoInternet);
      return;
    }

    try {
      final value = await Repository.postApiRawService(
        EndPoints.dashboardApi,
        {
          "device_token": deviceId.toString(),
          'admin_id': userId.toString(),
        },
      );

      print("Dashboard Response: $value");

      if (value["success"] == true) {
        setState(() {
          dashboardModel = DashboardModel.fromJson(value["data"]);
          isLoading = false;
        });

      } else {
        // Handle false status

        setState(() {
          isLoading = false;
        });
        UtilClass.showAlertDialog(
            context: context,
            message: value["message"] ?? "Failed to load dashboard data"
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      print(e);
      UtilClass.showAlertDialog(context: context, message: e.toString());
    }
  }

  // Platform detection helper
  bool get isWindows {
    if (kIsWeb) return false;
    return Platform.isWindows;
  }

  bool get isDesktop {
    if (kIsWeb) return false;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isDesktop)
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(MyColors.appThemeDark1),
                  ),
                )
              else
                const CircularProgressIndicator(),
              SizedBox(height: 12),
              Text(
                'loading_data'.tr(),
                style: TextStyle(
                  fontSize: isDesktop ? 14 : 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 2️⃣ Empty / No data state (API not hit / failed)
    if (dashboardModel == null) {
      return Scaffold(
        appBar: isDesktop ? null : PreferredSize(
          preferredSize: Size.fromHeight(MediaQuery.of(context).size.height * 0.085),
          child: CustomAppHeader(
            title: '${"agent_dashboard_title".tr()}',
            onBack: () {
              Navigator.pushNamed(context, Config.homeRegRouteName);
            },
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/no-data.png',
                width: isDesktop ? 120 : MediaQuery.of(context).size.width * 0.55,
                height: isDesktop ? 90 : MediaQuery.of(context).size.height * 0.25,
                opacity: const AlwaysStoppedAnimation(0.8),
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 16),
              Text(
                "no_data_available".tr(),
                style: TextStyle(
                  fontSize: isDesktop ? 16 : 16,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: getDashboardDataAPI,
                style: isDesktop ? ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ) : null,
                child: Text(
                  "retry".tr(),
                  style: TextStyle(
                    fontSize: isDesktop ? 14 : 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Return appropriate UI based on platform
    if (isDesktop) {
      return _buildDesktopUI();
    } else {
      return _buildMobileUI();
    }
  }

  // Mobile UI (existing code - unchanged)
  Widget _buildMobileUI() {
    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;

    bool isPaid = dashboardModel!.isPaid == "1";
    int days = dashboardModel!.daysLeft;

    Color badgeColor;

    if (days >= 15) {
      badgeColor = const Color(0xFF10A5F5); // Blue
    } else if (days < 7) {
      badgeColor = const Color(0xFFE63946); // Red
    } else if (days < 15) {
      badgeColor = const Color(0xFFFFA500); // Orange
    } else {
      badgeColor = const Color(0xFF10A5F5); // default
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(height * 0.085),
        child: CustomAppHeader(
          title: '${"agent_dashboard_title".tr()}',
          onBack: () {
            Navigator.pushNamed(context, Config.homeRegRouteName);
          },
        ),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              SizedBox(height: height * 0.02),

              // ---------------------------------------------------
              // TOP STATUS CARD
              // ---------------------------------------------------
              Container(
                width: width * 0.85,
                padding: EdgeInsets.symmetric(
                  vertical: height * 0.03,
                  horizontal: width * 0.05,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isPaid
                        ? [MyColors.appThemeLight1, MyColors.appThemeLight]
                        : [MyColors.appThemeLight1, MyColors.appThemeLight],
                  ),
                  borderRadius: BorderRadius.circular(width * 0.06),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(speedIcon,
                            width: width * 0.08, height: width * 0.08),
                        SizedBox(width: width * 0.03),
                        Text(
                          '${"agent_dashboard_title".tr()}',
                          style: TextStyle(
                            fontSize: width * 0.065,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: height * 0.02),

                    if (isPaid)
                      StatusBadge(
                        label: '${"paid_account".tr()}',
                        iconPath: checkIcon,
                        bgColor: const Color(0xFF1DBF73),
                        isDesktop: false,
                      ),

                    if (!isPaid)
                      StatusBadge(
                        label: "${"expired_on".tr()} ${dashboardModel?.formattedExpiry ?? "-"}, ${"renew_now".tr()}",
                        iconPath: warningIcon,
                        bgColor: const Color(0xFFE63946),
                        isDesktop: false,
                      ),

                    StatusBadge(
                      label: isPaid
                          ? "${"valid_until".tr()} ${dashboardModel!.formattedExpiry}"
                          : '${"you_are_in_grace_period_for_14_days".tr()}',
                      iconPath: calendarIcon,
                      bgColor: badgeColor,
                      isDesktop: false,
                    ),
                  ],
                ),
              ),

              SizedBox(height: height * 0.035),

              // SHOW EXPIRY WARNING CARD
              if (days <= 15 && days >= 1)
                Container(
                  width: width * 0.85,
                  padding: EdgeInsets.symmetric(
                    vertical: height * 0.025,
                    horizontal: width * 0.05,
                  ),
                  margin: EdgeInsets.only(bottom: height * 0.02),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(width * 0.05),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFFC371),
                        Color(0xFFFF5F6D),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Icon
                      Container(
                        padding: EdgeInsets.all(width * 0.03),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: width * 0.08,
                        ),
                      ),

                      SizedBox(width: width * 0.04),

                      // Texts
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${"plan_message1".tr()} ${dashboardModel!.formattedExpiry}",
                              style: TextStyle(
                                fontSize: width * 0.045,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: height * 0.006),

                            Text(
                              "${"plan_message2".tr()}",
                              style: TextStyle(
                                fontSize: width * 0.038,
                                color: Colors.white.withOpacity(0.95),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // ---------------------------------------------------
              // BOTTOM CARDS
              // ---------------------------------------------------
              Container(
                width: width * 0.85,
                child: Column(
                  children: [
                    InfoCard(
                      title: "${"sudhah_tarik".tr()}",
                      count: dashboardModel!.recovered,
                      iconPath: carIcon,
                      bgColor: const Color(0xFF1AA056),
                      isDesktop: false,
                    ),
                    InfoCard(
                      title: "${"got_sticker_others".tr()}",
                      count: dashboardModel!.completed,
                      iconPath: checkIcon,
                      bgColor: const Color(0xFF0A7BFF),
                      isDesktop: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Windows/Desktop UI - Optimized for less space
  Widget _buildDesktopUI() {
    final size = MediaQuery.of(context).size;
    final width = size.width;
    final isWideScreen = width > 1200;

    bool isPaid = dashboardModel!.isPaid == "1";
    int days = dashboardModel!.daysLeft;

    Color badgeColor;
    if (days >= 15) {
      badgeColor = const Color(0xFF10A5F5);
    } else if (days < 7) {
      badgeColor = const Color(0xFFE63946);
    } else if (days < 15) {
      badgeColor = const Color(0xFFFFA500);
    } else {
      badgeColor = const Color(0xFF10A5F5);
    }

    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(
          '${"agent_dashboard_title".tr()}',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white
          ),
        ),
        backgroundColor: MyColors.appThemeDark,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, size: 20,color: Colors.white),
          onPressed: () {
            Navigator.pushNamed(context, Config.homeRegRouteName);
          },
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              children: [
                Icon(Icons.person_outline, size: 16, color: Colors.grey[700]),
                SizedBox(width: 6),
                Text(
                  userName.isNotEmpty ? userName : 'User',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWideScreen ? 1000 : 800),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome Section - Reduced size
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'welcome_back'.tr(),
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              userName.isNotEmpty ? userName : 'User',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: MyColors.appThemeDark1,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '${"last_updated".tr()} ${DateTime.now().toString().substring(0, 16)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [MyColors.appThemeLight, MyColors.appThemeDark1],
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: TextButton(
                            onPressed: getDashboardDataAPI,
                            child: Row(
                              children: [
                                Icon(Icons.refresh, color: Colors.white, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  'refresh_data'.tr(),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 16),

                  // Status Cards Row - Optimized for compact layout
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 700) {
                        // Mobile-like layout for small windows
                        return Column(
                          children: [
                            // Main Status Card
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(14),
                              margin: EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isPaid
                                      ? [MyColors.appThemeLight, MyColors.appThemeDark1]
                                      : [Color(0xFFE63946), Color(0xFFF4A261)],
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 4,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Image.asset(
                                          speedIcon,
                                          width: 20,
                                          height: 20,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        '${"account_status".tr()}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 12),
                                  Column(
                                    children: [
                                      if (isPaid)
                                        DesktopStatusBadge(
                                          label: '${"paid_account".tr()}',
                                          icon: Icons.check_circle,
                                          bgColor: Color(0xFF1DBF73),
                                          size: 14,
                                        ),
                                      if (!isPaid)
                                        DesktopStatusBadge(
                                          label: "${"expired_on".tr()} ${dashboardModel?.formattedExpiry ?? "-"}",
                                          icon: Icons.warning,
                                          bgColor: Color(0xFFE63946),
                                          size: 14,
                                        ),
                                      SizedBox(height: 6),
                                      DesktopStatusBadge(
                                        label: isPaid
                                            ? "${"valid_until".tr()} ${dashboardModel!.formattedExpiry}"
                                            : '${"you_are_in_grace_period_for_14_days".tr()}',
                                        icon: Icons.calendar_today,
                                        bgColor: badgeColor,
                                        size: 14,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Warning Card (if applicable)
                            if (days <= 15 && days >= 1)
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(14),
                                margin: EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFFFFC371),
                                      Color(0xFFFF5F6D),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.2),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.warning,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "${"plan_expiring_soon".tr()}",
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              SizedBox(height: 4),
                                              Text(
                                                "${"plan_message1".tr()} ${dashboardModel!.formattedExpiry}",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white.withOpacity(0.95),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      } else {
                        // Desktop layout for wider windows - Optimized for compactness
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Main Status Card
                            Expanded(
                              flex: 2,
                              child: Container(
                                padding: EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isPaid
                                        ? [MyColors.appThemeLight, MyColors.appThemeDark1]
                                        : [Color(0xFFE63946), Color(0xFFF4A261)],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black12,
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Image.asset(
                                            speedIcon,
                                            width: 22,
                                            height: 22,
                                            color: Colors.white,
                                          ),
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          '${"account_status".tr()}',
                                          style: TextStyle(
                                            fontSize: 18,
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 12),
                                    // Status badges
                                    Column(
                                      children: [
                                        if (isPaid)
                                          DesktopStatusBadge(
                                            label: '${"paid_account".tr()}',
                                            icon: Icons.check_circle,
                                            bgColor: Color(0xFF1DBF73),
                                            size: 14,
                                          ),
                                        if (!isPaid)
                                          DesktopStatusBadge(
                                            label: "${"expired_on".tr()} ${dashboardModel?.formattedExpiry ?? "-"}",
                                            icon: Icons.warning,
                                            bgColor: Color(0xFFE63946),
                                            size: 14,
                                          ),
                                        SizedBox(height: 6),
                                        DesktopStatusBadge(
                                          label: isPaid
                                              ? "${"valid_until".tr()} ${dashboardModel!.formattedExpiry}"
                                              : '${"you_are_in_grace_period_for_14_days".tr()}',
                                          icon: Icons.calendar_today,
                                          bgColor: badgeColor,
                                          size: 14,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            SizedBox(width: 12),

                            // Warning Card (if applicable) - Compact version
                            if (days <= 15 && days >= 1)
                              Expanded(
                                child: Container(
                                  padding: EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFFFFC371),
                                        Color(0xFFFF5F6D),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black12,
                                        blurRadius: 4,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withOpacity(0.2),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.warning,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              "${"plan_expiring_soon".tr()}",
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        "${"plan_message1".tr()} ${dashboardModel!.formattedExpiry}",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white.withOpacity(0.95),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      }
                    },
                  ),

                  SizedBox(height: 20),

                  // Statistics Section - Reduced font size
                  Text(
                    '${"statistics".tr()}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                  SizedBox(height: 12),

                  // Statistics Cards - Compact layout
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 700) {
                        // Stack cards vertically on small screens
                        return Column(
                          children: [
                            DesktopInfoCard(
                              title: "${"sudhah_tarik".tr()}",
                              count: dashboardModel!.recovered,
                              icon: Icons.directions_car,
                              bgColor: Color(0xFF1AA056),
                              trend: dashboardModel!.recovered > 0 ? '+12%' : '0%',
                              isCompact: true,
                            ),
                            SizedBox(height: 12),
                            DesktopInfoCard(
                              title: "${"got_sticker_others".tr()}",
                              count: dashboardModel!.completed,
                              icon: Icons.check_circle_outline,
                              bgColor: Color(0xFF0A7BFF),
                              trend: dashboardModel!.completed > 0 ? '+8%' : '0%',
                              isCompact: true,
                            ),
                          ],
                        );
                      } else {
                        // Show cards side by side on larger screens - Reduced spacing
                        return Row(
                          children: [
                            Expanded(
                              child: DesktopInfoCard(
                                title: "${"sudhah_tarik".tr()}",
                                count: dashboardModel!.recovered,
                                icon: Icons.directions_car,
                                bgColor: Color(0xFF1AA056),
                                trend: dashboardModel!.recovered > 0 ? '+12%' : '0%',
                                isCompact: true,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: DesktopInfoCard(
                                title: "${"got_sticker_others".tr()}",
                                count: dashboardModel!.completed,
                                icon: Icons.check_circle_outline,
                                bgColor: Color(0xFF0A7BFF),
                                trend: dashboardModel!.completed > 0 ? '+8%' : '0%',
                                isCompact: true,
                              ),
                            ),
                          ],
                        );
                      }
                    },
                  ),

                  SizedBox(height: 16),

                  // Summary Section - Compact version
                  // Container(
                  //   width: double.infinity,
                  //   padding: EdgeInsets.all(16),
                  //   decoration: BoxDecoration(
                  //     color: Colors.white,
                  //     borderRadius: BorderRadius.circular(8),
                  //     boxShadow: [
                  //       BoxShadow(
                  //         color: Colors.black12,
                  //         blurRadius: 4,
                  //         offset: Offset(0, 1),
                  //       ),
                  //     ],
                  //   ),
                  //   child: Column(
                  //     crossAxisAlignment: CrossAxisAlignment.start,
                  //     children: [
                  //       Text(
                  //         '${"summary".tr()}',
                  //         style: TextStyle(
                  //           fontSize: 16,
                  //           fontWeight: FontWeight.bold,
                  //           color: MyColors.appThemeDark1,
                  //         ),
                  //       ),
                  //       SizedBox(height: 8),
                  //       Row(
                  //         mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  //         children: [
                  //           Column(
                  //             crossAxisAlignment: CrossAxisAlignment.start,
                  //             children: [
                  //               Text(
                  //                 '${"account_type".tr()}',
                  //                 style: TextStyle(
                  //                   fontSize: 12,
                  //                   color: Colors.grey[600],
                  //                 ),
                  //               ),
                  //               Text(
                  //                 isPaid ? '${"premium".tr()}' : '${"free_trial".tr()}',
                  //                 style: TextStyle(
                  //                   fontSize: 14,
                  //                   fontWeight: FontWeight.w600,
                  //                   color: isPaid ? Color(0xFF1DBF73) : Color(0xFFE63946),
                  //                 ),
                  //               ),
                  //             ],
                  //           ),
                  //           Column(
                  //             crossAxisAlignment: CrossAxisAlignment.end,
                  //             children: [
                  //               Text(
                  //                 '${"days_remaining".tr()}',
                  //                 style: TextStyle(
                  //                   fontSize: 12,
                  //                   color: Colors.grey[600],
                  //                 ),
                  //               ),
                  //               Text(
                  //                 '$days ${"days".tr()}',
                  //                 style: TextStyle(
                  //                   fontSize: 14,
                  //                   fontWeight: FontWeight.w600,
                  //                   color: days > 7 ? Color(0xFF1DBF73) : Color(0xFFE63946),
                  //                 ),
                  //               ),
                  //             ],
                  //           ),
                  //         ],
                  //       ),
                  //     ],
                  //   ),
                  // ),

                  SizedBox(height: 16), // Add some bottom padding
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Updated InfoCard with isDesktop parameter
class InfoCard extends StatelessWidget {
  final String title;
  final int count;
  final String iconPath;
  final Color bgColor;
  final bool isDesktop;

  const InfoCard({
    required this.title,
    required this.count,
    required this.iconPath,
    required this.bgColor,
    required this.isDesktop,
    super.key
  });

  @override
  Widget build(BuildContext context) {
    if (isDesktop) {
      return _buildDesktopCard(context);
    }

    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(
        vertical: height * 0.035,
      ),
      margin: EdgeInsets.only(bottom: height * 0.02),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(width * 0.05),
      ),
      child: Column(
        children: [
          Image.asset(iconPath,
              width: width * 0.13, height: width * 0.13),
          SizedBox(height: height * 0.015),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: width * 0.08,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: width * 0.045,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopCard(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _getIconForPath(iconPath),
            size: 32,
            color: Colors.white,
          ),
          SizedBox(height: 12),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 32,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  IconData _getIconForPath(String path) {
    if (path.contains('car')) return Icons.directions_car;
    if (path.contains('check')) return Icons.check_circle;
    if (path.contains('calendar')) return Icons.calendar_today;
    if (path.contains('warning')) return Icons.warning;
    return Icons.info;
  }
}

// Updated StatusBadge with isDesktop parameter
class StatusBadge extends StatelessWidget {
  final String label;
  final String iconPath;
  final Color bgColor;
  final bool isDesktop;

  const StatusBadge({
    required this.label,
    required this.iconPath,
    required this.bgColor,
    required this.isDesktop,
    super.key
  });

  @override
  Widget build(BuildContext context) {
    if (isDesktop) {
      return _buildDesktopBadge(context);
    }

    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: EdgeInsets.symmetric(
        horizontal: width * 0.03,
        vertical: height * 0.009,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(width * 0.03),
      ),
      child: Row(
        children: [
          Image.asset(iconPath,
              width: width * 0.045, height: width * 0.045),
          SizedBox(width: width * 0.02),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: width * 0.038,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopBadge(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Icon(
            _getIconForPath(iconPath),
            size: 20,
            color: Colors.white,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconForPath(String path) {
    if (path.contains('check')) return Icons.check_circle;
    if (path.contains('calendar')) return Icons.calendar_today;
    if (path.contains('warning')) return Icons.warning;
    return Icons.info;
  }
}

// Updated DesktopStatusBadge with size parameter for compactness
class DesktopStatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bgColor;
  final double size;

  const DesktopStatusBadge({
    required this.label,
    required this.icon,
    required this.bgColor,
    this.size = 16,
    super.key
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 6),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: size),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: size,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Updated DesktopInfoCard with compact mode
class DesktopInfoCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color bgColor;
  final String trend;
  final bool isCompact;

  const DesktopInfoCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.bgColor,
    required this.trend,
    this.isCompact = false,
    super.key
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: isCompact ? EdgeInsets.all(16) : EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.all(isCompact ? 8 : 10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: Colors.white, size: isCompact ? 20 : 28),
              ),
              // Container(
              //   padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 10, vertical: isCompact ? 4 : 5),
              //   decoration: BoxDecoration(
              //     color: Colors.white.withOpacity(0.2),
              //     borderRadius: BorderRadius.circular(20),
              //   ),
              //   child: Row(
              //     children: [
              //       Icon(Icons.trending_up, color: Colors.white, size: isCompact ? 12 : 14),
              //       SizedBox(width: 4),
              //       Text(
              //         trend,
              //         style: TextStyle(
              //           color: Colors.white,
              //           fontWeight: FontWeight.w600,
              //           fontSize: isCompact ? 12 : 14,
              //         ),
              //       ),
              //     ],
              //   ),
              // ),
            ],
          ),
          SizedBox(height: isCompact ? 12 : 20),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: isCompact ? 28 : 36,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: isCompact ? 6 : 8),
          Text(
            title,
            style: TextStyle(
              fontSize: isCompact ? 14 : 18,
              color: Colors.white.withOpacity(0.95),
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: isCompact ? 8 : 12),
        ],
      ),
    );
  }

  double _calculateProgress(int count) {
    // You can customize this based on your data
    if (count == 0) return 0.1;
    return (count % 100) / 100.0;
  }
}