import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:velvet/core/security/secure_storage_service.dart';
import 'package:velvet/core/security/auth_service.dart';

class UserProfile {
  final String fullName;
  final String title;
  final String portfolioUrl;
  final String githubUrl;
  final String avatarUrl;
  final int bannerIndex;
  final int paletteIndex;
  final String tag1;
  final String tag2;
  final String twitterUrl;
  final String linkedinUrl;
  final String discordUrl;

  const UserProfile({
    required this.fullName,
    required this.title,
    required this.portfolioUrl,
    required this.githubUrl,
    this.avatarUrl = '',
    this.bannerIndex = 0,
    this.paletteIndex = 0,
    this.tag1 = 'Writer',
    this.tag2 = 'Golden User',
    this.twitterUrl = '',
    this.linkedinUrl = '',
    this.discordUrl = '',
  });

  /// Friendly display name — falls back to 'User' if not configured yet.
  String get displayName => fullName.trim().isEmpty ? 'User' : fullName.trim();

  /// True when the user has filled in at least their name.
  bool get isConfigured => fullName.trim().isNotEmpty;

  /// GitHub username parsed from the URL (e.g. 'alice' from 'https://github.com/alice').
  String get githubUsername {
    final uri = Uri.tryParse(githubUrl.trim());
    if (uri == null) return '';
    final segments = uri.pathSegments;
    return segments.isNotEmpty ? segments.first : '';
  }

  UserProfile copyWith({
    String? fullName,
    String? title,
    String? portfolioUrl,
    String? githubUrl,
    String? avatarUrl,
    int? bannerIndex,
    int? paletteIndex,
    String? tag1,
    String? tag2,
    String? twitterUrl,
    String? linkedinUrl,
    String? discordUrl,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      title: title ?? this.title,
      portfolioUrl: portfolioUrl ?? this.portfolioUrl,
      githubUrl: githubUrl ?? this.githubUrl,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bannerIndex: bannerIndex ?? this.bannerIndex,
      paletteIndex: paletteIndex ?? this.paletteIndex,
      tag1: tag1 ?? this.tag1,
      tag2: tag2 ?? this.tag2,
      twitterUrl: twitterUrl ?? this.twitterUrl,
      linkedinUrl: linkedinUrl ?? this.linkedinUrl,
      discordUrl: discordUrl ?? this.discordUrl,
    );
  }
}

class GooglePhotoSyncResult {
  final bool success;
  final String? photoUrl;
  final String? email;
  final String? displayName;
  final String? errorMessage;

  const GooglePhotoSyncResult({
    required this.success,
    this.photoUrl,
    this.email,
    this.displayName,
    this.errorMessage,
  });
}

class UserProfileNotifier extends StateNotifier<UserProfile> {
  final SecureStorageService _secureStorage;

  UserProfileNotifier(this._secureStorage)
      : super(const UserProfile(
          fullName: '',
          title: '',
          portfolioUrl: '',
          githubUrl: '',
          avatarUrl: '',
        ));

  /// Load profile from encrypted storage on startup.
  Future<void> loadFromStorage() async {
    final data = await _secureStorage.getUserProfile();
    var fullName = data['fullName'] ?? '';
    final title = data['title'] ?? '';
    final portfolioUrl = data['portfolioUrl'] ?? '';
    final githubUrl = data['githubUrl'] ?? '';
    var avatarUrl = data['avatarUrl'] ?? '';

    // Auto-fallback 1: Username from local registerProfile / PIN setup
    if (fullName.isEmpty) {
      final username = await _secureStorage.getUsername();
      if (username != null && username.trim().isNotEmpty) {
        fullName = username.trim();
      }
    }

    // Auto-fallback 2: Email prefix from Google Sign-In
    if (fullName.isEmpty) {
      final googleEmail = await _secureStorage.getGoogleUserEmailPersisted();
      if (googleEmail != null && googleEmail.trim().isNotEmpty) {
        final emailPrefix = googleEmail.trim().split('@').first;
        fullName = emailPrefix.replaceAll(RegExp(r'[._]'), ' ').trim();
      }
    }

    if (avatarUrl.isEmpty) {
      final savedAvatar = await _secureStorage.getAvatarUrl();
      if (savedAvatar != null && savedAvatar.isNotEmpty) {
        avatarUrl = savedAvatar;
      } else {
        // Try silent sign-in asynchronously — update state once resolved
        // so avatar appears on FIRST launch without needing a restart.
        unawaited(_tryFetchGoogleAvatar(fullName));
      }
    }

    var resolvedTitle = title;
    if (resolvedTitle.isEmpty) {
      resolvedTitle = 'Tech Innovator & Project Builder';
    }

    final bannerIndex = int.tryParse(data['bannerIndex'] ?? '0') ?? 0;
    final paletteIndex = int.tryParse(data['paletteIndex'] ?? '0') ?? 0;
    final tag1 = (data['tag1'] != null && data['tag1']!.isNotEmpty) ? data['tag1']! : 'Writer';
    final tag2 = (data['tag2'] != null && data['tag2']!.isNotEmpty) ? data['tag2']! : 'Golden User';
    final twitterUrl = data['twitterUrl'] ?? '';
    final linkedinUrl = data['linkedinUrl'] ?? '';
    final discordUrl = data['discordUrl'] ?? '';

    state = UserProfile(
      fullName: fullName,
      title: resolvedTitle,
      portfolioUrl: portfolioUrl,
      githubUrl: githubUrl,
      avatarUrl: avatarUrl,
      bannerIndex: bannerIndex,
      paletteIndex: paletteIndex,
      tag1: tag1,
      tag2: tag2,
      twitterUrl: twitterUrl,
      linkedinUrl: linkedinUrl,
      discordUrl: discordUrl,
    );
  }

  /// Persist updated profile to encrypted storage.
  Future<void> updateProfile({
    String? fullName,
    String? title,
    String? portfolioUrl,
    String? githubUrl,
    String? avatarUrl,
    int? bannerIndex,
    int? paletteIndex,
    String? tag1,
    String? tag2,
    String? twitterUrl,
    String? linkedinUrl,
    String? discordUrl,
  }) async {
    state = state.copyWith(
      fullName: fullName,
      title: title,
      portfolioUrl: portfolioUrl,
      githubUrl: githubUrl,
      avatarUrl: avatarUrl,
      bannerIndex: bannerIndex,
      paletteIndex: paletteIndex,
      tag1: tag1,
      tag2: tag2,
      twitterUrl: twitterUrl,
      linkedinUrl: linkedinUrl,
      discordUrl: discordUrl,
    );
    await _secureStorage.saveUserProfile(
      fullName: state.fullName,
      title: state.title,
      portfolioUrl: state.portfolioUrl,
      githubUrl: state.githubUrl,
      avatarUrl: state.avatarUrl,
      bannerIndex: state.bannerIndex,
      paletteIndex: state.paletteIndex,
      tag1: state.tag1,
      tag2: state.tag2,
      twitterUrl: state.twitterUrl,
      linkedinUrl: state.linkedinUrl,
      discordUrl: state.discordUrl,
    );
    if (fullName != null && fullName.isNotEmpty) {
      await _secureStorage.saveUsername(fullName);
    }
  }

  /// 1-Tap Google Account Photo Sync with detailed reporting
  /// Prompts or uses existing Google Sign-In session, extracts the high-res photo URL,
  /// saves it to secure storage, and immediately updates the live profile state.
  Future<GooglePhotoSyncResult> syncGooglePhotoDetailed() async {
    try {
      final googleSignIn = GoogleSignIn(
        scopes: const [
          'email',
          'profile',
        ],
      );

      GoogleSignInAccount? account = googleSignIn.currentUser;
      account ??= await googleSignIn.signInSilently();
      account ??= await googleSignIn.signIn();

      if (account == null) {
        return const GooglePhotoSyncResult(
          success: false,
          errorMessage: 'Google Sign-In was cancelled or not completed.',
        );
      }

      final email = account.email;
      final name = account.displayName;
      String? photo = account.photoUrl;

      await _secureStorage.setGoogleSignedIn(true);
      await _secureStorage.setGoogleSimulated(false);
      await _secureStorage.setGoogleUserEmail(email);

      final updatedName = (state.fullName.isEmpty && name != null && name.isNotEmpty)
          ? name
          : state.fullName;

      if (photo != null && photo.isNotEmpty) {
        // Request higher resolution photo if available from Google
        if (photo.contains('=s96-c')) {
          photo = photo.replaceAll('=s96-c', '=s400-c');
        }
        await _secureStorage.saveAvatarUrl(photo);

        state = state.copyWith(
          avatarUrl: photo,
          fullName: updatedName.isNotEmpty ? updatedName : state.fullName,
        );

        await _secureStorage.saveUserProfile(
          fullName: state.fullName,
          title: state.title,
          portfolioUrl: state.portfolioUrl,
          githubUrl: state.githubUrl,
          avatarUrl: state.avatarUrl,
        );

        return GooglePhotoSyncResult(
          success: true,
          photoUrl: photo,
          email: email,
          displayName: name,
        );
      } else {
        // Connected to Google, but the account doesn't have an avatar photo set
        state = state.copyWith(
          fullName: updatedName.isNotEmpty ? updatedName : state.fullName,
        );
        await _secureStorage.saveUserProfile(
          fullName: state.fullName,
          title: state.title,
          portfolioUrl: state.portfolioUrl,
          githubUrl: state.githubUrl,
          avatarUrl: state.avatarUrl,
        );

        return GooglePhotoSyncResult(
          success: false,
          email: email,
          displayName: name,
          errorMessage: 'Connected to $email, but no profile photo is associated with this Google account.',
        );
      }
    } catch (e) {
      final errorStr = e.toString();
      String readable = 'Failed to sync Google photo: $errorStr';
      if (errorStr.contains('10') || errorStr.contains('DEVELOPER_ERROR')) {
        readable = 'Google Play Services (Code 10): App SHA-1 certificate must be registered in Firebase / Google Cloud Console.';
      } else if (errorStr.contains('network_error') || errorStr.contains('7:')) {
        readable = 'Network error while connecting to Google Services.';
      } else if (errorStr.contains('12500')) {
        readable = 'Google Sign-In failed (Code 12500): Check Google Play Services and OAuth Consent setup.';
      }
      return GooglePhotoSyncResult(
        success: false,
        errorMessage: readable,
      );
    }
  }

  /// Backward-compatible wrapper returning the photoUrl
  Future<String?> syncGooglePhoto() async {
    final result = await syncGooglePhotoDetailed();
    return result.photoUrl;
  }

  /// Async helper — runs Google silent sign-in in the background and patches
  /// state with the avatar URL once resolved.
  Future<void> _tryFetchGoogleAvatar(String currentFullName) async {
    try {
      final googleSignIn = GoogleSignIn(
        scopes: const [
          'email',
          'profile',
          'https://www.googleapis.com/auth/userinfo.profile',
        ],
      );
      var googleUser = googleSignIn.currentUser;
      googleUser ??= await googleSignIn.signInSilently();
      if (googleUser == null) return;

      String? newAvatar;
      if (googleUser.photoUrl != null && googleUser.photoUrl!.isNotEmpty) {
        newAvatar = googleUser.photoUrl;
        if (newAvatar!.contains('=s96-c')) {
          newAvatar = newAvatar.replaceAll('=s96-c', '=s400-c');
        }
        await _secureStorage.saveAvatarUrl(newAvatar);
      }

      final newName = (currentFullName.isEmpty &&
              googleUser.displayName != null &&
              googleUser.displayName!.isNotEmpty)
          ? googleUser.displayName!
          : null;

      if (newAvatar != null || newName != null) {
        state = state.copyWith(
          avatarUrl: newAvatar ?? state.avatarUrl,
          fullName: newName ?? state.fullName,
        );
      }
    } catch (_) {}
  }

  /// Clear profile from both state and encrypted storage.
  Future<void> clearProfile() async {
    state = const UserProfile(
      fullName: '',
      title: '',
      portfolioUrl: '',
      githubUrl: '',
      avatarUrl: '',
      bannerIndex: 0,
    );
    await _secureStorage.clearUserProfile();
  }
}

class AvatarPreset {
  final String id;
  final String label;
  final String emoji;
  const AvatarPreset({required this.id, required this.label, required this.emoji});
}

class BannerPreset {
  final String name;
  final List<dynamic> colorHexes;
  const BannerPreset({required this.name, required this.colorHexes});
}

const List<AvatarPreset> kAvatarPresets = [
  AvatarPreset(id: 'dev', label: 'Full-Stack Dev', emoji: 'DEV'),
  AvatarPreset(id: 'ai_hacker', label: 'AI Hacker', emoji: 'AI'),
  AvatarPreset(id: 'cyber_ninja', label: 'Cyber Defender', emoji: 'NINJA'),
  AvatarPreset(id: 'architect', label: 'System Architect', emoji: 'FAST'),
  AvatarPreset(id: 'polyglot', label: 'Polyglot Coder', emoji: 'GO'),
  AvatarPreset(id: 'scholar', label: 'Deep Scholar', emoji: 'MIND'),
  AvatarPreset(id: 'artisan', label: 'UI/UX Artisan', emoji: 'UI'),
  AvatarPreset(id: 'mobile', label: 'Mobile Crafter', emoji: 'APP'),
  AvatarPreset(id: 'data_wizard', label: 'Data Wizard', emoji: 'DATA'),
  AvatarPreset(id: 'cloud', label: 'Cloud Architect', emoji: 'WEB'),
  AvatarPreset(id: 'robotics', label: 'Robotics Eng', emoji: 'BOT'),
  AvatarPreset(id: 'lead', label: 'Tech Lead', emoji: 'GOAL'),
  AvatarPreset(id: 'quantum', label: 'Quantum Dev', emoji: 'ML'),
  AvatarPreset(id: 'neko', label: 'Cyber Neko', emoji: 'CAT'),
  AvatarPreset(id: 'fox', label: 'Code Fox', emoji: 'FOX'),
  AvatarPreset(id: 'pioneer', label: 'Pioneer', emoji: 'PRO'),
];

const List<String> kBioPresets = [
  'Full-Stack Developer',
  'AI & ML Researcher',
  'Cybersecurity Analyst',
  'Product & Systems Architect',
  'Mobile Software Engineer',
  'Open Source Innovator',
  'Competitive Programmer',
  'Cloud & DevOps Engineer',
];

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
  final secureStorage = ref.read(secureStorageProvider);
  final notifier = UserProfileNotifier(secureStorage);
  notifier.loadFromStorage();
  return notifier;
});

const List<List<Color>> kProfilePaletteGradients = [
  [Color(0xFFA8C4D0), Color(0xFFF6AA84), Color(0xFFD4B3C5)], // 0: Atmospheric Aurora (Classic Velvet)
  [Color(0xFF00F2FE), Color(0xFF4FACFE), Color(0xFF8B5CF6)], // 1: Cyber Blue (Electric Cyan -> Blue -> Neon Violet)
  [Color(0xFF00C6FF), Color(0xFF0072FF), Color(0xFF38BDF8)], // 2: Ocean Blue (Deep Azure -> Sky Blue)
  [Color(0xFFFF6B6B), Color(0xFFFF8E53), Color(0xFFFE8C00)], // 3: Sunset Peach (Warm Coral & Sunset)
  [Color(0xFFFF0844), Color(0xFFFF4E50), Color(0xFFF9D423)], // 4: Solar Flare (Vivid Crimson -> Gold)
  [Color(0xFF6366F1), Color(0xFF4F46E5), Color(0xFF818CF8)], // 5: Cosmic Indigo (Deep Electric Indigo)
  [Color(0xFF00F260), Color(0xFF0575E6), Color(0xFF10B981)], // 6: Quantum Emerald (Neon Mint & Emerald)
  [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)], // 7: Cyber Velvet (Magenta -> Sunset Gold)
  [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF38BDF8)], // 8: Obsidian Cyan (Stealth Carbon & Electric Cyan)
  [Color(0xFF4A00E0), Color(0xFF8E2DE2), Color(0xFFD946EF)], // 9: Midnight Nebula (Deep Purple -> Ultraviolet)
  [Color(0xFFFF8008), Color(0xFFFFC837), Color(0xFFF59E0B)], // 10: Electric Amber (Radiant Gold & Amber)
  [Color(0xFFFF007F), Color(0xFF7928CA), Color(0xFF00DFD8)], // 11: Tokyo Neon (Hot Pink -> Violet -> Cyber Cyan)
  [Color(0xFF334155), Color(0xFF64748B), Color(0xFF94A3B8)], // 12: Titanium Quartz (Sleek Slate Monochrome)
];

const List<String> kProfilePaletteNames = [
  'Atmospheric Aurora',
  'Cyber Blue',
  'Ocean Blue',
  'Sunset Peach',
  'Solar Flare',
  'Cosmic Indigo',
  'Quantum Emerald',
  'Cyber Velvet',
  'Obsidian Cyan',
  'Midnight Nebula',
  'Electric Amber',
  'Tokyo Neon',
  'Titanium Quartz',
];
