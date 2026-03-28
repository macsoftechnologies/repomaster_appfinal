// import 'dart:convert';
// import '../../utils/secure_storage.dart';
// import 'package:flutter/material.dart';
// import 'package:repo_master/utils/my_colors.dart';

// import '../../data/prefernces.dart';
// import '../../helpers/device_utils.dart';
// import '../../services/end_points.dart';
// import '../../services/repository.dart';
// import '../../utils/config.dart';
// import '../../utils/util_class.dart';

// class LoginScreen extends StatefulWidget {
//   const LoginScreen({super.key});

//   @override
//   State<LoginScreen> createState() => _LoginScreenState();
// }

// // class _LoginScreenState extends State<LoginScreen> {
// //   final TextEditingController emailController = TextEditingController();
// //   final TextEditingController passwordController = TextEditingController();
// //   bool _showContinueButton = false;
// //   bool _forceLogin = false;



// //   bool _isLoggingIn = false;


// //   String? emailError;
// //   String? passwordError;

// //   bool obscurePass = true;

// //   @override
// //   void initState() {
// //     super.initState();

// //   }


// class _LoginScreenState extends State<LoginScreen> {
//   final TextEditingController emailController = TextEditingController();
//   final TextEditingController passwordController = TextEditingController();

//   bool _isLoggingIn = false;
//   bool _forceLogin = false;
//   bool obscurePass = true;

//   String? emailError;
//   String? passwordError;

//   @override
//   void initState() {
//     super.initState();
//     _loadSavedCredentials(); 
//   }

//   Future<void> _loadSavedCredentials() async {
//     final savedEmail = await SecureStorage.getEmail();
//     final savedPassword = await SecureStorage.getPassword();

//     if (savedEmail != null && savedPassword != null) {
//       emailController.text = savedEmail;
//       passwordController.text = savedPassword;
//     }
//   }


//   // Email / Mobile Validation
//   bool isValidEmail(String input) {
//     final emailReg = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$');
//     final mobileReg = RegExp(r'^[0-9]{10}$');
//     return emailReg.hasMatch(input);
//   }

//   // Password Validation
//   bool isValidPassword(String input) {
//     return input.length >= 6;
//   }

//   void validateEmail(String value) {
//     if (value.isEmpty) {
//       emailError = "Please enter email";
//     } else if (!isValidEmail(value)) {
//       emailError = "Enter valid email";
//     } else {
//       emailError = null;
//     }
//     setState(() {});
//   }

//   void validatePassword(String value) {
//     if (value.isEmpty) {
//       passwordError = "Please enter password";
//     } else if (!isValidPassword(value)) {
//       passwordError = "Password must be at least 6 characters";
//     } else {
//       passwordError = null;
//     }
//     setState(() {});
//   }
//   void _showAlreadyLoggedInDialog(String message) {
//     showDialog(
//       context: context,
//       barrierDismissible: false,
//       builder: (context) {
//         return AlertDialog(
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(14),
//           ),
//           title: const Text(
//             "Session Active",
//             style: TextStyle(fontWeight: FontWeight.bold),
//           ),
//           content: Text(message),
//           actions: [
//             TextButton(
//               onPressed: () {
//                 Navigator.pop(context); // ❌ Cancel
//               },
//               child: const Text(
//                 "Cancel",
//                 style: TextStyle(color: Colors.black54),
//               ),
//             ),
//             ElevatedButton(
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: MyColors.appThemeDark,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//               ),
//               onPressed: () {
//                 Navigator.pop(context); // close dialog
//                 setState(() {
//                   _forceLogin = true;
//                 });
//                 callLoginAPI(); // 🔁 force login
//               },
//               child: const Text("Continue",style: TextStyle(color: Colors.white),),
//             ),
//           ],
//         );
//       },
//     );
//   }



//   Future<void> callLoginAPI() async {
//     print("886callLoginAPI");
//     if (_isLoggingIn) return; // 🔒 block double tap

//     final password = passwordController.text.trim();
//     final email = emailController.text.trim();

//     setState(() {
//       _isLoggingIn = true;
//     });

//     final internet = await UtilClass.checkInternet();
//     final deviceId = await Preferences.getDeviceId();

//     if (!internet) {
//       setState(() {
//         _isLoggingIn = false;
//       });
//       UtilClass.showAlertDialog(
//         context: context,
//         message: Config.kNoInternet,
//       );
//       return;
//     }

//     print("LoginBody${email} ${password} ${deviceId}");
//     try {
//       final value = await Repository.postApiRawService(
//         EndPoints.loginApi,
//         {
//           "email": email,
//           "password": password,
//           "device_token": deviceId,
//           if (_forceLogin) "force_login": 1, // ✅ ADD THIS
//         },
//       );

//       print("lgRes $value");
//       // Handle different response formats
//       dynamic parsed;
//       if (value is String) {
//         parsed = json.decode(value);
//       } else {
//         parsed = value;
//       }

//       if (parsed["status"] == true) {
//         await SecureStorage.saveCredentials(email, password);

//         final fullDataJson = jsonEncode(parsed["data"]);
//         await Preferences.setUserDetails(fullDataJson);

//         ScaffoldMessenger.of(context).showSnackBar(
//           const SnackBar(
//             content: Text("Login Successfully!"),
//             backgroundColor: Colors.green,
//             duration: Duration(seconds: 4),
//           ),
//         );

//         await Future.delayed(const Duration(seconds: 4));

//         if (!mounted) return;
//         Navigator.pushNamed(context, Config.homeRegRouteName);
//       } else {
//         if (parsed["code"] == "ALREADY_LOGGED_IN") {
//           _showAlreadyLoggedInDialog(parsed["message"]);
//         } else {
//           UtilClass.showAlertDialog(
//             context: context,
//             message: parsed["message"] ?? "Login failed",
//           );
//         }

//       }
//     } catch (e) {
//       UtilClass.showAlertDialog(
//         context: context,
//         message: e.toString(),
//       );
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isLoggingIn = false; // 🔓 unlock button
//         });
//       }
//     }
//   }




//   void handleLogin() {
//     validateEmail(emailController.text.trim());
//     validatePassword(passwordController.text.trim());

//     if (emailError == null && passwordError == null) {
//       if (!_isLoggingIn) {
//         callLoginAPI();
//       }
//     }else{
//       _isLoggingIn=false;
//     }
//   }


//   @override
//   Widget build(BuildContext context) {
//     final size = MediaQuery.of(context).size;
//     final h = size.height;
//     final w = size.width;

//     bool desktop = w >= 1024;

//     double cardWidth = desktop ? 420 : w * 0.9;
//     double titleSize = desktop ? 28 : 22;
//     double subTitleSize = desktop ? 14 : 13;
//     double buttonHeight = desktop ? 50 : h * 0.065;

//     return Scaffold(
//       body: Container(
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             colors: [
//               MyColors.appThemeDark,
//               MyColors.appThemeLight1,
//             ],
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//           ),
//         ),
//         child: Center(
//           child: SingleChildScrollView(
//             child: Container(
//               width: cardWidth,
//               padding: const EdgeInsets.symmetric(
//                 horizontal: 24,
//                 vertical: 32,
//               ),
//               decoration: BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.circular(26),
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.black.withOpacity(0.15),
//                     blurRadius: 20,
//                     offset: const Offset(0, 6),
//                   ),
//                 ],
//               ),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   Text(
//                     "REPO MASTER",
//                     style: TextStyle(
//                       fontSize: titleSize,
//                       fontWeight: FontWeight.bold,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   Text(
//                     "Sign in to start your session",
//                     style: TextStyle(
//                       fontSize: subTitleSize,
//                       color: Colors.grey.shade600,
//                     ),
//                   ),

//                   const SizedBox(height: 30),

//                   // Email
//                   _inputBox(
//                     controller: emailController,
//                     hint: "Enter Email",
//                     icon: Icons.email_outlined,
//                     onChanged: validateEmail,
//                     onSubmitted: () {
//                       if (!_isLoggingIn) {
//                         handleLogin();
//                       }
//                     },
//                   ),
//                   if (emailError != null) _errorText(emailError!),

//                   const SizedBox(height: 16),

//                   // Password
//                   _inputBox(
//                     controller: passwordController,
//                     hint: "Password",
//                     obscure: obscurePass,
//                     suffix: IconButton(
//                       icon: Icon(
//                         obscurePass
//                             ? Icons.visibility_off_outlined
//                             : Icons.visibility_outlined,
//                       ),
//                       onPressed: () {
//                         setState(() => obscurePass = !obscurePass);
//                       },
//                     ),
//                     onChanged: validatePassword,
//                     onSubmitted: () {
//                       if (!_isLoggingIn) {
//                         handleLogin();
//                       }
//                     },
//                   ),


//                   const SizedBox(height: 30),

//                   SizedBox(
//                     width: double.infinity,
//                     height: buttonHeight,
//                     child: DecoratedBox(
//                       decoration: const BoxDecoration(
//                         gradient: LinearGradient(
//                           colors: [
//                             MyColors.appThemeDark,
//                             MyColors.appThemeLight1,
//                           ],
//                         ),
//                         borderRadius: BorderRadius.all(Radius.circular(22)),
//                       ),
//                       child: ElevatedButton(
//                         onPressed: _isLoggingIn ? null : handleLogin,
//                         style: ElevatedButton.styleFrom(
//                           backgroundColor: Colors.transparent, // 👈 IMPORTANT
//                           shadowColor: Colors.transparent,     // 👈 IMPORTANT
//                           shape: RoundedRectangleBorder(
//                             borderRadius: BorderRadius.circular(22),
//                           ),
//                         ),
//                         child: _isLoggingIn
//                             ? const SizedBox(
//                           width: 22,
//                           height: 22,
//                           child: CircularProgressIndicator(
//                             strokeWidth: 2,
//                             color: Colors.white,
//                           ),
//                         )
//                             : const Text(
//                           "Sign In",
//                           style: TextStyle(
//                             fontSize: 16,
//                             fontWeight: FontWeight.bold,
//                             color: Colors.white,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ),

//                   const SizedBox(height: 16),


//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _inputBox({
//     required TextEditingController controller,
//     required String hint,
//     bool obscure = false,
//     Widget? suffix,
//     required Function(String) onChanged,
//     IconData? icon,
//     VoidCallback? onSubmitted, // Add this
//   }) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 16),
//       decoration: BoxDecoration(
//         color: Colors.grey.shade200,
//         borderRadius: BorderRadius.circular(14),
//       ),
//       child: TextField(
//         controller: controller,
//         obscureText: obscure,
//         onChanged: onChanged,
//         onSubmitted: onSubmitted != null ? (_) => onSubmitted() : null, // Add this
//         decoration: InputDecoration(
//           border: InputBorder.none,
//           hintText: hint,
//           suffixIcon: suffix ?? (icon != null ? Icon(icon) : null),
//         ),
//       ),
//     );
//   }

//   Widget _errorText(String msg) {
//     return Padding(
//       padding: const EdgeInsets.only(top: 6),
//       child: Align(
//         alignment: Alignment.centerLeft,
//         child: Text(
//           msg,
//           style: const TextStyle(color: Colors.red, fontSize: 12),
//         ),
//       ),
//     );
//   }


// }
import 'dart:convert';
import '../../utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:repo_master/utils/my_colors.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/prefernces.dart';
import '../../helpers/device_utils.dart';
import '../../services/end_points.dart';
import '../../services/repository.dart';
import '../../utils/config.dart';
import '../../utils/util_class.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../database/car_master_dao.dart';
import '../../services/car_api_service.dart';
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _isLoggingIn = false;
  bool _forceLogin = false;
  bool obscurePass = true;

  String? emailError;
  String? passwordError;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final savedEmail = await SecureStorage.getEmail();
    final savedPassword = await SecureStorage.getPassword();

    if (savedEmail != null && savedPassword != null) {
      emailController.text = savedEmail;
      passwordController.text = savedPassword;
    }
  }

  // Email / Mobile Validation
  bool isValidEmail(String input) {
    final emailReg = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$');
    return emailReg.hasMatch(input);
  }

  // Password Validation
  bool isValidPassword(String input) {
    return input.length >= 6;
  }

  void validateEmail(String value) {
    if (value.isEmpty) {
      emailError = "Please enter email";
    } else if (!isValidEmail(value)) {
      emailError = "Enter valid email";
    } else {
      emailError = null;
    }
    setState(() {});
  }

  void validatePassword(String value) {
    if (value.isEmpty) {
      passwordError = "Please enter password";
    } else if (!isValidPassword(value)) {
      passwordError = "Password must be at least 6 characters";
    } else {
      passwordError = null;
    }
    setState(() {});
  }

  void _showAlreadyLoggedInDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Text(
            "Session Active",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // ❌ Cancel
              },
              child: const Text(
                "Cancel",
                style: TextStyle(color: Colors.black54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: MyColors.appThemeDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                Navigator.pop(context); // close dialog
                setState(() {
                  _forceLogin = true;
                });
                callLoginAPI(); // 🔁 force login
              },
              child: const Text(
                "Continue",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  // ✅ NEW: Check and request location permission after login
  Future<void> _checkAndRequestLocation() async {
    // 1. Check if location service is enabled on device
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      // Location is OFF in device settings → force user to turn it on
      await _showLocationRequiredDialog(serviceDisabled: true);
      return; // don't navigate yet
    }

    // 2. Check permission status
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      await _showLocationRequiredDialog(serviceDisabled: false);
      return; // don't navigate yet
    }

    // ✅ Location is enabled and permission granted — proceed to home
    if (!mounted) return;

// ✅ Check if initial sync needed — start in background
final prefs = await SharedPreferences.getInstance();
final initialSyncComplete = prefs.getBool('initial_sync_complete') ?? false;
final isCarTableEmpty = await CarMasterDao.isTableEmpty();

if (isCarTableEmpty || !initialSyncComplete) {
    CarApiService.fetchAndInsertAllCarsPaginated().catchError((e) {
        print("❌ Sync failed: $e");
    });
}

Navigator.pushNamed(context, Config.homeRegRouteName);
  }

  // ✅ NEW: Blocking dialog that forces user to enable location
  Future<void> _showLocationRequiredDialog(
      {required bool serviceDisabled}) async {
    await showDialog(
      context: context,
      barrierDismissible: false, // user MUST act — cannot dismiss by tapping outside
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.location_off, color: Colors.red),
            SizedBox(width: 8),
            Text(
              "Location Required",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          serviceDisabled
              ? "Location services are turned OFF on your device.\n\nThis app requires location to function correctly.\n\nPlease enable location in your device Settings, then try again."
              : "Location permission was denied.\n\nThis app requires location access to function correctly.\n\nPlease grant location permission in Settings.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Cancel",
              style: TextStyle(color: Colors.black54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MyColors.appThemeDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(context);
              if (serviceDisabled) {
                // Opens device location settings
                await Geolocator.openLocationSettings();
              } else {
                // Opens app permission settings
                await Geolocator.openAppSettings();
              }
              // After returning from settings, re-check
              if (!mounted) return;
              await _checkAndRequestLocation();
            },
            child: const Text(
              "Open Settings",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> callLoginAPI() async {
    print("886callLoginAPI");
    if (_isLoggingIn) return; // 🔒 block double tap

    final password = passwordController.text.trim();
    final email = emailController.text.trim();

    setState(() {
      _isLoggingIn = true;
    });

    final internet = await UtilClass.checkInternet();
    final deviceId = await Preferences.getDeviceId();

    if (!internet) {
      setState(() {
        _isLoggingIn = false;
      });
      UtilClass.showAlertDialog(
        context: context,
        message: Config.kNoInternet,
      );
      return;
    }

    print("LoginBody${email} ${password} ${deviceId}");
    try {
      final value = await Repository.postApiRawService(
        EndPoints.loginApi,
        {
          "email": email,
          "password": password,
          "device_token": deviceId,
          if (_forceLogin) "force_login": 1, // ✅ ADD THIS
        },
      );

      print("lgRes $value");
      // Handle different response formats
      dynamic parsed;
      if (value is String) {
        parsed = json.decode(value);
      } else {
        parsed = value;
      }

      if (parsed["status"] == true) {
        await SecureStorage.saveCredentials(email, password);

        final fullDataJson = jsonEncode(parsed["data"]);
        await Preferences.setUserDetails(fullDataJson);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Login Successfully!"),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        await Future.delayed(const Duration(seconds: 2));

        if (!mounted) return;

        // ✅ Check location permission before navigating to home
        await _checkAndRequestLocation();

      } else {
        if (parsed["code"] == "ALREADY_LOGGED_IN") {
          _showAlreadyLoggedInDialog(parsed["message"]);
        } else {
          UtilClass.showAlertDialog(
            context: context,
            message: parsed["message"] ?? "Login failed",
          );
        }
      }
    } catch (e) {
      UtilClass.showAlertDialog(
        context: context,
        message: e.toString(),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingIn = false; // 🔓 unlock button
        });
      }
    }
  }

  void handleLogin() {
    validateEmail(emailController.text.trim());
    validatePassword(passwordController.text.trim());

    if (emailError == null && passwordError == null) {
      if (!_isLoggingIn) {
        callLoginAPI();
      }
    } else {
      _isLoggingIn = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final h = size.height;
    final w = size.width;

    bool desktop = w >= 1024;

    double cardWidth = desktop ? 420 : w * 0.9;
    double titleSize = desktop ? 28 : 22;
    double subTitleSize = desktop ? 14 : 13;
    double buttonHeight = desktop ? 50 : h * 0.065;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              MyColors.appThemeDark,
              MyColors.appThemeLight1,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              width: cardWidth,
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 32,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "REPO MASTER",
                    style: TextStyle(
                      fontSize: titleSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Sign in to start your session",
                    style: TextStyle(
                      fontSize: subTitleSize,
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Email
                  _inputBox(
                    controller: emailController,
                    hint: "Enter Email",
                    icon: Icons.email_outlined,
                    onChanged: validateEmail,
                    onSubmitted: () {
                      if (!_isLoggingIn) {
                        handleLogin();
                      }
                    },
                  ),
                  if (emailError != null) _errorText(emailError!),

                  const SizedBox(height: 16),

                  // Password
                  _inputBox(
                    controller: passwordController,
                    hint: "Password",
                    obscure: obscurePass,
                    suffix: IconButton(
                      icon: Icon(
                        obscurePass
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () {
                        setState(() => obscurePass = !obscurePass);
                      },
                    ),
                    onChanged: validatePassword,
                    onSubmitted: () {
                      if (!_isLoggingIn) {
                        handleLogin();
                      }
                    },
                  ),

                  const SizedBox(height: 30),

                  SizedBox(
                    width: double.infinity,
                    height: buttonHeight,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            MyColors.appThemeDark,
                            MyColors.appThemeLight1,
                          ],
                        ),
                        borderRadius: BorderRadius.all(Radius.circular(22)),
                      ),
                      child: ElevatedButton(
                        onPressed: _isLoggingIn ? null : handleLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent, // 👈 IMPORTANT
                          shadowColor: Colors.transparent,     // 👈 IMPORTANT
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        child: _isLoggingIn
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                "Sign In",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputBox({
    required TextEditingController controller,
    required String hint,
    bool obscure = false,
    Widget? suffix,
    required Function(String) onChanged,
    IconData? icon,
    VoidCallback? onSubmitted, // Add this
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        onChanged: onChanged,
        onSubmitted: onSubmitted != null ? (_) => onSubmitted() : null, // Add this
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,
          suffixIcon: suffix ?? (icon != null ? Icon(icon) : null),
        ),
      ),
    );
  }

  Widget _errorText(String msg) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          msg,
          style: const TextStyle(color: Colors.red, fontSize: 12),
        ),
      ),
    );
  }
}