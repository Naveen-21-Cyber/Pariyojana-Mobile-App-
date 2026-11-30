import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemeAccent {
  velvetCocoa,
  sunsetOrange,
  pureWhite,
  warmLatte,
  cyberObsidian,
  vedicGold,
  emeraldMint,
}

// ── Persistent Theme Mode ─────────────────────────────────────────────────────

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _key = 'pariyojana_theme_mode';
  final FlutterSecureStorage _storage;

  ThemeModeNotifier(this._storage) : super(ThemeMode.dark) {
    load();
  }

  static ThemeMode _parseMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefVal = prefs.getString(_key);
      if (prefVal != null && prefVal.isNotEmpty) {
        state = _parseMode(prefVal);
        return;
      }
      final secureVal = await _storage.read(key: _key);
      if (secureVal != null && secureVal.isNotEmpty) {
        state = _parseMode(secureVal);
        await prefs.setString(_key, secureVal);
        return;
      }
      state = ThemeMode.dark;
    } catch (_) {
      state = ThemeMode.dark;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    String val = 'system';
    if (mode == ThemeMode.dark) {
      val = 'dark';
    } else if (mode == ThemeMode.light) {
      val = 'light';
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, val);
      await _storage.write(key: _key, value: val);
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode mode) => setThemeMode(mode);
}

final appThemeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier(const FlutterSecureStorage());
});

// ── Persistent Theme Accent ───────────────────────────────────────────────────

class ThemeAccentNotifier extends StateNotifier<ThemeAccent> {
  static const _key = 'pariyojana_theme_accent';
  final FlutterSecureStorage _storage;

  ThemeAccentNotifier(this._storage) : super(ThemeAccent.sunsetOrange) {
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefSaved = prefs.getString(_key);
      if (prefSaved != null) {
        state = ThemeAccent.values.firstWhere(
          (a) => a.name == prefSaved,
          orElse: () => ThemeAccent.sunsetOrange,
        );
        return;
      }
      final saved = await _storage.read(key: _key);
      if (saved != null) {
        state = ThemeAccent.values.firstWhere(
          (a) => a.name == saved,
          orElse: () => ThemeAccent.sunsetOrange,
        );
        await prefs.setString(_key, saved);
      }
    } catch (_) {}
  }

  Future<void> setAccent(ThemeAccent accent) async {
    state = accent;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, accent.name);
      await _storage.write(key: _key, value: accent.name);
    } catch (_) {}
  }
}

final themeAccentProvider = StateNotifierProvider<ThemeAccentNotifier, ThemeAccent>((ref) {
  return ThemeAccentNotifier(const FlutterSecureStorage());
});

class VelvetColors {
  VelvetColors._();

  // ─── Light mode base palette ──────────────────────────────────────────────
  static const Color cream = Color(0xFFF8FAFC);        // modern crisp studio off-white
  static const Color coralPeach = Color(0xFFFF4500);   // vivid deep coral accent
  static const Color periwinkle = Color(0xFF5C6FFF);   // electric blue-violet

  /// Deep slate obsidian — only used on LIGHT backgrounds (clean white surfaces).
  /// In dark mode, always use [darkText] or a context-aware helper.
  static const Color cocoa = Color(0xFF0F172A);

  static const Color clayTan = Color(0xFF8C7560);      // warm border — sharper
  static const Color mint = Color(0xFF00C896);          // bright action green

  // ─── Light mode elevated surfaces ──────────────────────────────────────────────────
  /// Crisp modern linen scaffold — clean, elegant studio aesthetic.
  static const Color lightBg = Color(0xFFF6F7FA);
  /// Clean sheet / dialog light surface.
  static const Color lightSurface = Color(0xFFFFFFFF);
  /// Pure white cards — maximum lift above lightBg.
  static const Color lightCard = Color(0xFFFFFFFF);
  /// Subtle elevated cool-slate tint for secondary light panels.
  static const Color lightCardRich = Color(0xFFEEF2F6);
  /// Secondary text on light backgrounds (WCAG AA compliant).
  static const Color lightTextSecondary = Color(0xFF475569);
  /// Muted / caption text on light backgrounds.
  static const Color lightTextMuted = Color(0xFF64748B);

  // ─── Rich accent shades for UI highlights ────────────────────────────────
  /// Electric neon violet — use for glow rings, active states in dark mode
  static const Color neonViolet = Color(0xFFBB00FF);
  /// Vivid electric cyan — good for data viz, progress rings, dark mode badges
  static const Color electricCyan = Color(0xFF00E5FF);
  /// Amber gold — premium metric values, rewards, star ratings
  static const Color vedicGold = Color(0xFFFFB300);
  /// Sunset gradient start — rich warm orange for hero backgrounds
  static const Color sunsetStart = Color(0xFFFF6D00);
  /// Sunset gradient end — deep magenta for premium gradients
  static const Color sunsetEnd = Color(0xFFE040FB);

  // ─── True Pure-Black OLED Dark-Mode Surfaces ──────────────────────────────
  /// True 100% pure pitch black OLED canvas (#000000)
  static const Color darkBg = Color(0xFF000000);
  /// Pure pitch-black OLED surface for sheets and dialog modals (#000000)
  static const Color darkSurface = Color(0xFF000000);
  /// Pure pitch-black OLED card surface (#000000, separated by 1px border)
  static const Color darkCard = Color(0xFF000000);
  /// Near-black obsidian card tint — for featured hero cards on black
  static const Color darkCardRich = Color(0xFF08090C);

  // ─── Dark mode text — HIGH CONTRAST (critical for AMOLED) ─────────────────
  /// Primary text on dark: crisp near-white slate
  static const Color darkText = Color(0xFFF8FAFC);
  /// Secondary text on dark: softer slate — still WCAG AA compliant (4.5:1)
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  /// Muted text on dark — captions, timestamps (min 3:1 contrast)
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // ─── Semantic glassmorphism tokens ───────────────────────────────────────
  static const Color glassBorder = Color(0x1AFFFFFF);   // white-tint border
  static const Color glassFill = Color(0x0DFFFFFF);     // near-invisible glass fill

  // ─── Context-aware helpers ────────────────────────────────────────────────

  /// Primary background — pure black on dark, crisp studio off-white on light.
  static Color background(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkBg : lightBg;
  }

  /// Surface (e.g. bottom sheet, dialog bg).
  static Color surface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkSurface : lightSurface;
  }

  /// Card surface — elevated pure white in light, pitch obsidian in dark.
  static Color cardSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;
  }

  /// Rich elevated card surface — adapts between light and pure-black OLED dark.
  static Color richCardSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkCardRich : lightCardRich;
  }

  /// High-contrast primary text — near-white in dark, deep slate in light.
  static Color textPrimary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkText : cocoa;
  }

  /// Secondary/subdued text.
  static Color textSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextSecondary
        : lightTextSecondary;
  }

  /// Muted / caption text.
  static Color textMuted(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextMuted
        : lightTextMuted;
  }

  /// Alias for [textPrimary] for backward compatibility.
  static Color cocoaText(BuildContext context) => textPrimary(context);

  /// Subtle divider/border.
  static Color border(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.12)  // white12
        : const Color(0xFFE2E8F0); // clean, modern subtle slate border
  }

  /// Stronger visible border — for card outlines and sections.
  static Color borderStrong(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.20)
        : const Color(0xFFCBD5E1); // clean medium outline
  }

  /// Input field fill.
  static Color inputFill(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;
  }

  /// Chip/tag background.
  static Color chipBg(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFF1F5F9);
  }

  /// Dropdown / popup menu fill.
  static Color dropdownFill(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkCard : cream;
  }

  /// Icon color.
  static Color iconColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFE6EDF3)
        : cocoa;
  }

  /// Glass container fill — adapts to dark/light.
  static Color glassFillAdaptive(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.05)
        : cocoa.withValues(alpha: 0.04);
  }

  /// Glass border — adapts to dark/light.
  static Color glassBorderAdaptive(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.12)
        : cocoa.withValues(alpha: 0.10);
  }

  /// Semantic banner/chip background tint — adapts opacity for OLED dark vs light.
  static Color bannerBg(BuildContext context, Color accent) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return accent.withValues(alpha: isDark ? 0.14 : 0.10);
  }

  /// Semantic banner/chip border — adapts opacity for OLED dark vs light.
  static Color bannerBorder(BuildContext context, Color accent) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return accent.withValues(alpha: isDark ? 0.35 : 0.28);
  }

  static double _contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final bright = l1 > l2 ? l1 : l2;
    final dark = l1 > l2 ? l2 : l1;
    return (bright + 0.05) / (dark + 0.05);
  }

  /// WCAG AA-readable foreground text for semantic banners/chips on [bannerBg].
  static Color bannerText(
    BuildContext context,
    Color accent, {
    Color? lightText,
    Color? darkText,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      if (darkText != null) return darkText;
      final bg = Color.alphaBlend(accent.withValues(alpha: 0.14), darkBg);
      if (_contrastRatio(accent, bg) >= 4.5) return accent;
      final hsl = HSLColor.fromColor(accent);
      if (hsl.saturation < 0.12) return VelvetColors.darkText;
      var lightness = hsl.lightness < 0.62 ? 0.62 : hsl.lightness;
      while (lightness < 0.92) {
        final candidate = hsl.withLightness(lightness).toColor();
        if (_contrastRatio(candidate, bg) >= 4.6) return candidate;
        lightness += 0.03;
      }
      return VelvetColors.darkText;
    } else {
      if (lightText != null) return lightText;
      final bg = Color.alphaBlend(accent.withValues(alpha: 0.10), lightSurface);
      if (_contrastRatio(accent, bg) >= 4.5) return accent;
      final hsl = HSLColor.fromColor(accent);
      if (hsl.saturation < 0.12 || accent.computeLuminance() > 0.85) {
        return cocoa;
      }
      var lightness = hsl.lightness > 0.36 ? 0.36 : hsl.lightness;
      while (lightness > 0.08) {
        final candidate = hsl.withLightness(lightness).toColor();
        if (_contrastRatio(candidate, bg) >= 4.6) return candidate;
        lightness -= 0.03;
      }
      return cocoa;
    }
  }

  // ─── Rich gradient presets ────────────────────────────────────────────────

  /// Signature Pariyojana sunset gradient (dark mode hero panels, FAB, etc.)
  static const LinearGradient sunsetGradient = LinearGradient(
    colors: [sunsetStart, Color(0xFFFF1F78), sunsetEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// True OLED pitch-black galaxy gradient — zero muddy navy tint
  static const LinearGradient galaxyGradient = LinearGradient(
    colors: [Color(0xFF000000), Color(0xFF000000)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Aqua-neon gradient — data viz, success states, progress indicators
  static const LinearGradient aquaGradient = LinearGradient(
    colors: [electricCyan, Color(0xFF00B4D8), Color(0xFF0077B6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Gold gradient — achievements, rewards, premium badge overlays
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFFE066), vedicGold, Color(0xFFFF8F00)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─── Theme Accent Palette ─────────────────────────────────────────────────
  static Color getAccentColor(ThemeAccent accent) {
    switch (accent) {
      case ThemeAccent.velvetCocoa:
        return coralPeach;
      case ThemeAccent.sunsetOrange:
        return const Color(0xFFFF6D00);
      case ThemeAccent.pureWhite:
        return const Color(0xFFF8FAFC);
      case ThemeAccent.warmLatte:
        return const Color(0xFFD7CCC8);
      case ThemeAccent.cyberObsidian:
        return electricCyan;
      case ThemeAccent.vedicGold:
        return vedicGold;
      case ThemeAccent.emeraldMint:
        return const Color(0xFF10B981);
    }
  }
}
