import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../components/custom_app_header.dart';

class TermsAndConditionsScreen extends StatelessWidget {

  // Get terms data based on current locale
  List<Map<String, dynamic>> getTermsData(BuildContext context) {
    final locale = context.locale.languageCode;
    
    if (locale == 'ms') {
      return [
        {
          "heading": "Penggunaan Perkhidmatan",
          "points": [
            "Platform ini menyediakan akses kepada ejen yang melanggan ke pangkalan data yang menunjukkan sama ada kenderaan perlu membuat bayaran kepada bank atau institusi kewangan.",
            "Perkhidmatan ini bertujuan untuk maklumat sahaja bagi membantu ejen membuat keputusan yang lebih tepat.",
            "Ejen tidak boleh menggunakan data untuk aktiviti menyalahi undang-undang, gangguan, atau penjualan semula tanpa kebenaran."
          ]
        },
        {
          "heading": "Tanggungjawab Akaun",
          "points": [
            "Ejen mesti mendaftar dengan butiran peribadi dan perniagaan yang tepat.",
            "Setiap akaun tidak boleh dipindah milik dan hanya boleh digunakan oleh ejen berdaftar.",
            "Ejen bertanggungjawab menjaga kerahsiaan maklumat log masuk serta semua aktiviti di bawah akaun mereka."
          ]
        },
        {
          "heading": "Terma Pembayaran",
          "points": [
            "Akses kepada pangkalan data status kenderaan hanya diberikan selepas pembayaran yuran langganan berjaya.",
            "Yuran langganan tidak akan dikembalikan selepas akses diberikan, tanpa mengira sama ada data kenderaan ditemui atau tidak.",
            "Setiap langganan sah sehingga hari ke-4 setiap bulan pada 11:59 malam. Ejen mesti memperbaharui langganan sebelum atau pada tarikh tamat untuk mengekalkan akses tanpa gangguan.",
            "Platform berhak menyemak harga atau memperkenalkan pakej baharu dengan notis terlebih dahulu."
          ]
        },
        {
          "heading": "Had Liabiliti",
          "points": [
            "Platform tidak menjamin kelengkapan atau ketepatan data kenderaan pada setiap masa.",
            "Perkhidmatan disediakan atas dasar \"seadanya\" tanpa sebarang jaminan, sama ada nyata atau tersirat.",
            "Platform tidak bertanggungjawab terhadap sebarang kerugian langsung, tidak langsung, atau akibat daripada penggunaan atau ketidakupayaan menggunakan perkhidmatan."
          ]
        },
        {
          "heading": "Penamatan",
          "points": [
            "Ejen boleh menamatkan langganan pada bila-bila masa; namun tiada bayaran balik akan diberikan bagi tempoh yang tidak digunakan.",
            "Platform berhak menggantung atau menamatkan akaun yang melanggar terma ini atau terlibat dalam aktiviti penipuan.",
            "Selepas penamatan, akses ke pangkalan data akan ditarik balik serta-merta."
          ]
        },
        {
          "heading": "Perubahan Terma",
          "points": [
            "Terma & Syarat ini boleh dikemas kini dari semasa ke semasa bagi mencerminkan perubahan perkhidmatan, keperluan undang-undang, atau polisi operasi.",
            "Penggunaan berterusan selepas perubahan bermakna penerimaan terhadap terma yang disemak.",
            "Ejen digalakkan menyemak Terma & Syarat secara berkala."
          ]
        }
      ];
    } else {
      // English (default)
      return [
        {
          "heading": "Use of Service",
          "points": [
            "This platform provides subscribed agents access to a database indicating whether a vehicle is due for payment to a bank or financial institution.",
            "The service is intended solely for informational purposes to assist agents in making informed decisions.",
            "Agents must not use the data for unlawful activities, harassment, or unauthorized resale."
          ]
        },
        {
          "heading": "Account Responsibilities",
          "points": [
            "Agents must register with accurate personal and business details.",
            "Each account is non-transferable and must be used solely by the registered agent.",
            "Agents are responsible for maintaining the confidentiality of their login credentials and for all activities under their account."
          ]
        },
        {
          "heading": "Payment Terms",
          "points": [
            "Access to the vehicle status database is granted only upon successful payment of the subscription fee.",
            "Subscription fees are non-refundable once access is granted, regardless of whether the vehicle data is found or not.",
            "Each subscription is valid until the 4th of every month at 11:59 PM. Agents must renew their subscription before or on the expiry date to maintain uninterrupted access.",
            "The platform reserves the right to revise pricing or introduce new tiers with prior notice."
          ]
        },
        {
          "heading": "Limitation of Liability",
          "points": [
            "The platform does not guarantee the completeness or accuracy of vehicle data at all times.",
            "The service is provided \"as is\" without warranties of any kind, express or implied.",
            "The platform shall not be liable for any direct, indirect, or consequential losses arising from the use or inability to use the service."
          ]
        },
        {
          "heading": "Termination",
          "points": [
            "Agents may terminate their subscription at any time; however, no refunds will be issued for unused periods.",
            "The platform reserves the right to suspend or terminate accounts found in violation of these terms or engaged in fraudulent activity.",
            "Upon termination, access to the database will be revoked immediately."
          ]
        },
        {
          "heading": "Changes to Terms",
          "points": [
            "These Terms & Conditions may be updated periodically to reflect changes in service, legal requirements, or operational policies.",
            "Continued use of the service after changes implies acceptance of the revised terms.",
            "Agents are encouraged to review the Terms & Conditions regularly."
          ]
        }
      ];
    }
  }

  bool get isWindowsDesktop {
    if (kIsWeb) return false;
    return Platform.isWindows;
  }

  @override
  Widget build(BuildContext context) {
    return isWindowsDesktop
        ? _buildDesktopUI(context)
        : _buildMobileUI(context);
  }

  // =====================================================
  // ULTRA PROFESSIONAL DESKTOP UI
  // =====================================================

  Widget _buildDesktopUI(BuildContext context) {
    // Get terms data from translations
    final List<Map<String, dynamic>> termsData = getTermsData(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FF),
      body: Column(
        children: [

          // ===== PROFESSIONAL HEADER =====
          Container(
            height: 65,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [

                // BACK BUTTON
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                  tooltip: "Back",
                  onPressed: () {
                    Navigator.pop(context);
                  },
                ),

                const SizedBox(width: 6),

                // LOGO
                Image.asset(
                  "assets/icon/app_icon.png",
                  height: 28,
                ),

                const SizedBox(width: 10),

                // APP NAME
                const Text(
                  "RepoMaster",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF6C63FF),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Row(
              children: [

                // ===== LEFT SIDEBAR (ENTERPRISE STYLE) =====
                Container(
                  width: 260,
                  color: Colors.white,
                  padding: const EdgeInsets.all(20),
                  child: ListView.builder(
                    itemCount: termsData.length,
                    itemBuilder: (_, index) {
                      final item = termsData[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          "${index + 1}. ${item['heading']}",
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ===== MAIN CONTENT =====
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            Text(
                              "terms_mainfinalfinal".tr(),
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 30),

                            ...List.generate(
                              termsData.length,
                              (index) => _buildProfessionalCard(
                                index,
                                termsData[index],
                              ),
                            ),

                            const SizedBox(height: 50),

                            // Center(
                            //   child: Text(
                            //     "Version 1.0 • ${DateTime.now().year}",
                            //     style: TextStyle(color: Colors.grey.shade600),
                            //   ),
                            // ),
                          ],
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
    );
  }

  // =====================================================
  // PROFESSIONAL CARD
  // =====================================================

  Widget _buildProfessionalCard(int index, Map<String, dynamic> item) {

    final List<String> points = List<String>.from(item['points'] as List);

    return Container(
      margin: const EdgeInsets.only(bottom: 40),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: const Border(
          left: BorderSide(
            color: Color(0xFF6C63FF),
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Text(
            "${index + 1}. ${item['heading']}",
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          Column(
            children: points
                .map((p) => _buildBullet(p))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("• ",
              style: TextStyle(
                fontSize: 18,
                color: Color(0xFF6C63FF),
              )),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 16,
                height: 1.6,
                color: Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // MOBILE VERSION (CLEAN)
  // =====================================================

  Widget _buildMobileUI(BuildContext context) {

    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    
    // Get terms data from translations
    final List<Map<String, dynamic>> termsData = getTermsData(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FF),
      body: Column(
        children: [

          CustomAppHeader(
            title: "terms_mainfinalfinal".tr(),
            onBack: () => Navigator.pop(context),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: width * 0.06,
                vertical: height * 0.02,
              ),
              child: Column(
                children: List.generate(
                  termsData.length,
                  (index) => _buildProfessionalCard(
                    index,
                    termsData[index],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}