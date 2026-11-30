import 'package:flutter/material.dart';

/// Maps legacy emoji-replacement tokens (e.g. 'AI', 'SEC', 'FAST') to
/// crisp Material vector [IconData] so no raw ASCII placeholder text is rendered.
IconData iconForToken(String token) {
  switch (token.trim().toUpperCase()) {
    case 'IDEA':
      return Icons.lightbulb_outline_rounded;
    case 'FAST':
      return Icons.bolt_rounded;
    case 'GO':
      return Icons.rocket_launch_rounded;
    case 'LOCK':
      return Icons.lock_outline_rounded;
    case 'SEC':
      return Icons.shield_outlined;
    case 'AI':
      return Icons.smart_toy_outlined;
    case 'APP':
      return Icons.smartphone_rounded;
    case 'WEB':
      return Icons.language_rounded;
    case 'EDU':
      return Icons.school_outlined;
    case 'JOB':
      return Icons.work_outline_rounded;
    case 'LAB':
      return Icons.science_outlined;
    case 'MED':
      return Icons.local_hospital_outlined;
    case 'FIN':
      return Icons.payments_outlined;
    case 'PLAY':
      return Icons.sports_esports_outlined;
    case '1D':
      return Icons.eco_outlined;
    case '3D':
    case 'DIYA':
      return Icons.local_fire_department_rounded;
    case '14D':
      return Icons.diamond_outlined;
    case '21D':
      return Icons.emoji_events_outlined;
    case '30D':
      return Icons.workspace_premium_outlined;
    case 'GOAL':
      return Icons.track_changes_rounded;
    case 'DATA':
      return Icons.bar_chart_rounded;
    case 'MIND':
      return Icons.psychology_outlined;
    case 'DOC':
      return Icons.description_outlined;
    case 'DIR':
      return Icons.folder_outlined;
    case 'DEV':
      return Icons.code_rounded;
    case 'UI':
      return Icons.palette_outlined;
    case 'PRO':
      return Icons.auto_awesome_rounded;
    case 'ML':
      return Icons.hub_outlined;
    case 'CAT':
      return Icons.pets_rounded;
    case 'FOX':
      return Icons.explore_rounded;
    case 'NINJA':
      return Icons.security_rounded;
    case 'BOT':
      return Icons.precision_manufacturing_outlined;
    case '777':
      return Icons.casino_outlined;
    case 'STAR':
      return Icons.star_outline_rounded;
    case 'WIN':
      return Icons.celebration_outlined;
    case 'PIN':
      return Icons.push_pin_outlined;
    case 'TAG':
      return Icons.label_outline_rounded;
    case 'FIND':
      return Icons.search_rounded;
    case 'CHAT':
      return Icons.chat_bubble_outline_rounded;
    case 'MIC':
      return Icons.mic_none_rounded;
    case 'CAM':
      return Icons.photo_camera_outlined;
    case 'SYS':
      return Icons.settings_outlined;
    case 'DOCS':
      return Icons.menu_book_outlined;
    case 'LINK':
      return Icons.link_rounded;
    case 'UP':
      return Icons.trending_up_rounded;
    case 'TEAM':
      return Icons.groups_outlined;
    case 'GIFT':
      return Icons.card_giftcard_rounded;
    case 'LIVE':
      return Icons.sensors_rounded;
    case 'GLOBE':
      return Icons.public_rounded;
    case 'LITE':
      return Icons.speed_rounded;
    case 'SYNC':
      return Icons.sync_rounded;
    case 'BETA':
      return Icons.biotech_outlined;
    case 'DARK':
      return Icons.dark_mode_outlined;
    case 'OPEN':
      return Icons.lock_open_rounded;
    case 'PKG':
      return Icons.inventory_2_outlined;
    case 'SWIPE':
      return Icons.swipe_left_rounded;
    default:
      return Icons.auto_awesome_rounded;
  }
}

class ProfessionalIcon extends StatelessWidget {
  const ProfessionalIcon(
    this.token, {
    super.key,
    this.size = 18,
    this.color,
  });

  final String token;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      iconForToken(token),
      size: size,
      color: color ?? Theme.of(context).iconTheme.color,
    );
  }
}
