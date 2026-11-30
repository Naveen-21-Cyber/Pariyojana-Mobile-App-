import 'package:flutter/material.dart';
import '../../core/theme/velvet_colors.dart';

class ShortcutsCheatSheetModal extends StatelessWidget {
  const ShortcutsCheatSheetModal({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const ShortcutsCheatSheetModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: VelvetColors.coralPeach.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            spreadRadius: 4,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: VelvetColors.border(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: VelvetColors.mint.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: VelvetColors.mint,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Gestures & Shortcuts',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: VelvetColors.textPrimary(context),
                                  ),
                                ),
                                Text(
                                  'Power user controls & hardware shortcuts',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: VelvetColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                _buildShortcutTile(
                  context,
                  icon: Icons.touch_app_rounded,
                  color: VelvetColors.coralPeach,
                  title: 'Android Quick Settings (QS) Tile',
                  subtitle:
                      'Pull down your Android notification shade, tap Edit, and add "Quick Capture". Instantly record thoughts directly from your lockscreen without unlocking your phone.',
                  badge: 'OS Level',
                ),

                _buildShortcutTile(
                  context,
                  icon: Icons.widgets_rounded,
                  color: VelvetColors.periwinkle,
                  title: 'Home Screen 4-in-1 Widget Strip',
                  subtitle:
                      'Long-press your home screen, select Widgets → Pariyojana. Pin the instant 4-cell quick capture strip for 1-tap entry into Ideas, Projects, Papers, or Jobs.',
                  badge: 'Widget',
                ),

                _buildShortcutTile(
                  context,
                  icon: Icons.security_rounded,
                  color: const Color(0xFFEF4444),
                  title: 'Emergency Panic Shake Lock',
                  subtitle:
                      'In high-risk environments, enable Panic Mode in Settings. Shake the device to immediately purge decrypted session keys and lock the application behind hardware biometrics.',
                  badge: 'Security',
                ),

                _buildShortcutTile(
                  context,
                  icon: Icons.fingerprint_rounded,
                  color: const Color(0xFF8B5CF6),
                  title: 'Sovereign Biometric Vault',
                  subtitle:
                      'Tap the lock icon in any header to access hardware-isolated storage. Files in Sovereign Vault are excluded from regular lists and encrypted with AES-256 GCM.',
                  badge: 'Zero-Knowledge',
                ),

                _buildShortcutTile(
                  context,
                  icon: Icons.view_in_ar_rounded,
                  color: VelvetColors.mint,
                  title: 'Interactive 3D Tilt Cards',
                  subtitle:
                      'Drag or tilt across cards in any workspace to trigger gyro-style 3D perspective elevation and inspect nested architecture details.',
                  badge: 'UI Polish',
                ),

                _buildShortcutTile(
                  context,
                  icon: Icons.keyboard_hide_rounded,
                  color: Colors.amber,
                  title: 'Natural Drag-to-Dismiss Keyboard',
                  subtitle:
                      'Scroll down in any search bar or detail list to automatically dismiss the virtual keyboard without having to tap Back.',
                  badge: 'Ergonomics',
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShortcutTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String badge,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VelvetColors.border(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: VelvetColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
