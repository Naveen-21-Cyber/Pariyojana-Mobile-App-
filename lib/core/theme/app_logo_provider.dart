import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLogoStyle {
  pariyojanaDefault, // 'P' — the original app icon (default)
  sketchPen,         // app_logo_1.jpg — 3D blue pen sketch
  redJournal,        // app_logo_2.jpg — 3D red Moleskine journal
  paperCurl,         // app_logo_3.jpg — Peel sheet duo red dots
  gingerCat,         // app_logo_4.jpg — 3D cute ginger cat
  notesPouch,        // app_logo_5.jpg — Notespitara orange pouch
  cosmicOrb,         // app_logo_6.png — Cute celestial blue orb
  twilightCat,       // app_logo_7.png — Artistic white cat with green eyes
  gtaVibe,           // app_logo_8.png — GTA6-style neon 'P'
  blinkyCompanion,   // app_logo_9.png — Blinky Companion
  sunsetOrange,
  softwareDev,
  cyberSecurity,
  devopsCicd,
  cloudInfra,
  crmRelationship,
  techSupport,
  aiMachineLearning,
  dataAnalytics,
  productScrum,
  velvetCocoa,
  cyberObsidian,
  vedicGold,
  pureWhite,
  disguiseNotes,
  disguiseCalculator,
}

const MethodChannel _iconChannel = MethodChannel('com.navii.velvet/icon');

final appLogoProvider = StateNotifierProvider<AppLogoNotifier, AppLogoStyle>((ref) {
  final notifier = AppLogoNotifier();
  notifier.loadFromStorage();
  return notifier;
});

class AppLogoNotifier extends StateNotifier<AppLogoStyle> {
  // Default is the Pariyojana 'P' logo
  AppLogoNotifier() : super(AppLogoStyle.pariyojanaDefault);

  Future<void> loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString('pariyojana_app_logo_style_v1');
      if (savedName != null && savedName.isNotEmpty) {
        final savedStyle = AppLogoStyle.values.firstWhere(
          (e) => e.name == savedName,
          orElse: () => AppLogoStyle.pariyojanaDefault,
        );
        state = savedStyle;
      }
    } catch (_) {}
  }

  Future<void> setStyle(AppLogoStyle style) async {
    state = style;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pariyojana_app_logo_style_v1', style.name);
    } catch (_) {}
    try {
      final iconKey = style.name;
      await _iconChannel.invokeMethod('changeIcon', {'iconName': iconKey});
    } catch (_) {}
  }
}

class AppLogoHelper {
  static String? getAssetPath(AppLogoStyle style) {
    switch (style) {
      case AppLogoStyle.sketchPen:
        return 'assets/branding/app_logo_1.jpg';
      case AppLogoStyle.redJournal:
        return 'assets/branding/app_logo_2.jpg';
      case AppLogoStyle.paperCurl:
        return 'assets/branding/app_logo_3.jpg';
      case AppLogoStyle.gingerCat:
        return 'assets/branding/app_logo_4.jpg';
      case AppLogoStyle.notesPouch:
        return 'assets/branding/app_logo_5.jpg';
      case AppLogoStyle.cosmicOrb:
        return 'assets/branding/app_logo_6.png';
      case AppLogoStyle.twilightCat:
        return 'assets/branding/app_logo_7.png';
      case AppLogoStyle.gtaVibe:
        return 'assets/branding/app_logo_8.png';
      case AppLogoStyle.blinkyCompanion:
        return 'assets/branding/app_logo_9.png';
      case AppLogoStyle.pariyojanaDefault:
        return 'assets/branding/app_icon.png';
      default:
        return null;
    }
  }

  static IconData getLogoIcon(AppLogoStyle style) {
    switch (style) {
      case AppLogoStyle.pariyojanaDefault:
        return Icons.apps_rounded;
      case AppLogoStyle.sketchPen:
        return Icons.draw_rounded;
      case AppLogoStyle.redJournal:
        return Icons.menu_book_rounded;
      case AppLogoStyle.paperCurl:
        return Icons.auto_awesome_rounded;
      case AppLogoStyle.gingerCat:
        return Icons.pets_rounded;
      case AppLogoStyle.notesPouch:
        return Icons.folder_special_rounded;
      case AppLogoStyle.cosmicOrb:
        return Icons.blur_on_rounded;
      case AppLogoStyle.twilightCat:
        return Icons.pets_rounded;
      case AppLogoStyle.gtaVibe:
        return Icons.local_fire_department_rounded;
      case AppLogoStyle.blinkyCompanion:
        return Icons.auto_awesome_rounded;
      case AppLogoStyle.sunsetOrange:
        return Icons.local_fire_department_rounded;
      case AppLogoStyle.softwareDev:
        return Icons.code_rounded;
      case AppLogoStyle.cyberSecurity:
        return Icons.security_rounded;
      case AppLogoStyle.devopsCicd:
        return Icons.rocket_launch_rounded;
      case AppLogoStyle.cloudInfra:
        return Icons.cloud_done_rounded;
      case AppLogoStyle.crmRelationship:
        return Icons.handshake_rounded;
      case AppLogoStyle.techSupport:
        return Icons.support_agent_rounded;
      case AppLogoStyle.aiMachineLearning:
        return Icons.psychology_rounded;
      case AppLogoStyle.dataAnalytics:
        return Icons.analytics_rounded;
      case AppLogoStyle.productScrum:
        return Icons.assignment_rounded;
      case AppLogoStyle.velvetCocoa:
        return Icons.auto_awesome_mosaic_rounded;
      case AppLogoStyle.cyberObsidian:
        return Icons.bolt_rounded;
      case AppLogoStyle.vedicGold:
        return Icons.shield_rounded;
      case AppLogoStyle.pureWhite:
        return Icons.layers_rounded;
      case AppLogoStyle.disguiseNotes:
        return Icons.note_alt_rounded;
      case AppLogoStyle.disguiseCalculator:
        return Icons.calculate_rounded;
    }
  }

  static String getLogoName(AppLogoStyle style) {
    switch (style) {
      case AppLogoStyle.pariyojanaDefault:
        return'Sovereign P (Default)';
      case AppLogoStyle.sketchPen:
        return'Sketch & Ink';
      case AppLogoStyle.redJournal:
        return'Classic Journal';
      case AppLogoStyle.paperCurl:
        return'Peel & Spark';
      case AppLogoStyle.gingerCat:
        return'Playful Cat';
      case AppLogoStyle.notesPouch:
        return'Notes Pitara';
      case AppLogoStyle.cosmicOrb:
        return'Cosmic Orb';
      case AppLogoStyle.twilightCat:
        return'Twilight Cat';
      case AppLogoStyle.gtaVibe:
        return'GTA Vibe';
      case AppLogoStyle.blinkyCompanion:
        return'Blinky Companion';
      case AppLogoStyle.sunsetOrange:
        return'Sunset Orange';
      case AppLogoStyle.softwareDev:
        return'Software Dev';
      case AppLogoStyle.cyberSecurity:
        return'Cyber Security';
      case AppLogoStyle.devopsCicd:
        return'DevOps & CI/CD';
      case AppLogoStyle.cloudInfra:
        return'Cloud Infra';
      case AppLogoStyle.crmRelationship:
        return'Customer CRM';
      case AppLogoStyle.techSupport:
        return'Tech Support';
      case AppLogoStyle.aiMachineLearning:
        return'AI & ML Core';
      case AppLogoStyle.dataAnalytics:
        return'Data Analytics';
      case AppLogoStyle.productScrum:
        return'Product & Agile';
      case AppLogoStyle.velvetCocoa:
        return'Velvet Cocoa';
      case AppLogoStyle.cyberObsidian:
        return'Cyber Cyan';
      case AppLogoStyle.vedicGold:
        return'Vedic Gold';
      case AppLogoStyle.pureWhite:
        return'Pure White';
      case AppLogoStyle.disguiseNotes:
        return'Stealth Notes';
      case AppLogoStyle.disguiseCalculator:
        return'Stealth Calc';
    }
  }
}
