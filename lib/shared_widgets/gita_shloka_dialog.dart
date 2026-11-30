import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/haptics/haptic_service.dart';

import 'package:shared_preferences/shared_preferences.dart';
import '../core/providers/feature_toggles_provider.dart';
import 'professional_icon.dart';

class GitaShlokaNotifier extends StateNotifier<bool> {
  final SharedPreferences? _prefs;

  GitaShlokaNotifier(this._prefs)
      : super(_prefs?.getBool('gita_shloka_startup_enabled') ?? false);

  Future<void> toggle(bool enabled) async {
    state = enabled;
    await _prefs?.setBool('gita_shloka_startup_enabled', enabled);
  }
}

final gitaShlokaEnabledProvider =
    StateNotifierProvider<GitaShlokaNotifier, bool>((ref) {
  try {
    final prefs = ref.watch(sharedPreferencesProvider);
    return GitaShlokaNotifier(prefs);
  } catch (_) {
    return GitaShlokaNotifier(null);
  }
});

/// Curated authentic Bhagavad Gita shlokas shown on startup (shuffled each session).
const _kGitaShlokas = [
  GitaShloka(
    chapter: 'Subhashita • Kannada',
    sanskrit: 'ಪ್ರಯತ್ನಂ ಸರ್ವ ಸಿದ್ಧಿ ಸಾಧನಂ',
    english: '"Effort is the ultimate key to achieve all success in life."',
  ),
  GitaShloka(
    chapter: 'Subhashita • Sanskrit',
    sanskrit: 'शीघ्रतायां सत्यां केचित् दह्यन्ते, परन्तु समयेन सह अपरे श्रेष्ठाः भवन्ति।',
    english: '"When there is rush, some things burn; but with patience and time, excellence emerges."',
  ),
  GitaShloka(
    chapter: 'BG 4.7–4.8',
    sanskrit:
        'यदा यदा हि धर्मस्य ग्लानिर्भवति भारत।\nअभ्युत्थानमधर्मस्य तदात्मानं सृजाम्यहम्॥\n\nपरित्राणाय साधूनां विनाशाय च दुष्कृताम्।\nधर्मसंस्थापनार्थाय सम्भवामि युगे युगे॥',
    english:
        '"Whenever there is a decline in righteousness and an increase in unrighteousness, O Arjuna, at that time I manifest myself. For the protection of the good, for the destruction of the wicked, and for the establishment of righteousness, I appear in every age."',
  ),
  GitaShloka(
    chapter: 'BG 2.47',
    sanskrit:
        'कर्मण्येवाधिकारस्ते मा फलेषु कदाचन।\nमा कर्मफलहेतुर्भूर्मा ते सङ्गोऽस्त्वकर्मणि॥',
    english:
        '"You have a right to perform your prescribed duties, but you are not entitled to the results of your actions. Never consider yourself the cause of the results of your activities, and never be attached to not doing your duty."',
  ),
  GitaShloka(
    chapter: 'BG 2.20',
    sanskrit:
        'न जायते म्रियते वा कदाचि-\nन्नायं भूत्वा भविता वा न भूयः।\nअजो नित्यः शाश्वतोऽयं पुराणो\nन हन्यते हन्यमाने शरीरे॥',
    english:
        '"The soul is never born nor dies at any time. It has not come into being, does not come into being, and will not come into being. It is unborn, eternal, ever-existing, and primeval. It is not slain when the body is slain."',
  ),
  GitaShloka(
    chapter: 'BG 2.14',
    sanskrit:
        'मात्रास्पर्शास्तु कौन्तेय शीतोष्णसुखदुःखदाः।\nआगमापायिनोऽनित्यास्तांस्तितिक्षस्व भारत॥',
    english:
        '"O son of Kuntī, the nonpermanent appearance of happiness and distress, and their disappearance in due course, are like the appearance and disappearance of winter and summer seasons. They arise from sense perception, O scion of Bharata, and one must learn to tolerate them without being disturbed."',
  ),
  GitaShloka(
    chapter: 'BG 6.5',
    sanskrit:
        'उद्धरेदात्मनात्मानं नात्मानमवसादयेत्।\nआत्मैव ह्यात्मनो बन्धुरात्मैव रिपुरात्मनः॥',
    english:
        '"Let a man lift himself by his own Self alone, and let him not lower himself; for this self alone is the friend of oneself, and this self alone is the enemy of oneself."',
  ),
  GitaShloka(
    chapter: 'BG 9.22',
    sanskrit:
        'अनन्याश्चिन्तयन्तो मां ये जनाः पर्युपासते।\nतेषां नित्याभियुक्तानां योगक्षेमं वहाम्यहम्॥',
    english:
        '"But those who always worship Me with exclusive devotion, meditating on My transcendental form — to them, I carry what they lack, and I preserve what they have."',
  ),
  GitaShloka(
    chapter: 'BG 18.66',
    sanskrit:
        'सर्वधर्मान्परित्यज्य मामेकं शरणं व्रज।\nअहं त्वां सर्वपापेभ्यो मोक्षयिष्यामि मा शुचः॥',
    english:
        '"Abandon all varieties of dharma and simply surrender unto Me. I shall liberate you from all sinful reactions; do not fear."',
  ),
  GitaShloka(
    chapter: 'BG 4.38',
    sanskrit:
        'न हि ज्ञानेन सदृशं पवित्रमिह विद्यते।\nतत्स्वयं योगसंसिद्धः कालेनात्मनि विन्दति॥',
    english:
        '"In this world, there is nothing so sublime and pure as transcendental knowledge. Such knowledge is the mature fruit of all mysticism. And one who has become accomplished in the practice of devotional service enjoys this knowledge within himself in due course of time."',
  ),
  GitaShloka(
    chapter: 'BG 2.50',
    sanskrit:
        'बुद्धियुक्तो जहातीह उभे सुकृतदुष्कृते।\nतस्माद्योगाय युज्यस्व योगः कर्मसु कौशलम्॥',
    english:
        '"A person engaged in devotional service rids himself of both good and bad actions even in this life. Therefore, strive for Yoga, which is the art of all work."',
  ),
  GitaShloka(
    chapter: 'BG 2.70',
    sanskrit:
        'आपूर्यमाणमचलप्रतिष्ठं\nसमुद्रमापः प्रविशन्ति यद्वत्।\nतद्वत्कामा यं प्रविशन्ति सर्वे\nस शान्तिमाप्नोति न कामकामी॥',
    english:
        '"A person who is not disturbed by the incessant flow of desires — that enter like rivers into the ocean, which is ever being filled but always remains still — can alone achieve peace, and not the person who strives to satisfy such desires."',
  ),
  GitaShloka(
    chapter: 'BG 3.21',
    sanskrit:
        'यद्यदाचरति श्रेष्ठस्तत्तदेवेतरो जनः।\nस यत्प्रमाणं कुरुते लोकस्तदनुवर्तते॥',
    english:
        '"Whatever action a great man performs, common men follow. Whatever standards he sets by exemplary acts, all the world pursues."',
  ),
  GitaShloka(
    chapter: 'BG 4.24',
    sanskrit:
        'ब्रह्मार्पणं ब्रह्म हविर्ब्रह्माग्नौ ब्रह्मणा हुतम्।\nब्रह्मैव तेन गन्तव्यं ब्रह्मकर्मसमाधिना॥',
    english:
        '"A person who is fully absorbed in God consciousness is sure to attain the ultimate spiritual goal because of his complete contribution to spiritual activities."',
  ),
  GitaShloka(
    chapter: 'BG 5.18',
    sanskrit:
        'विद्याविनयसम्पन्ने ब्राह्मणे गवि हस्तिनि।\nशुनि चैव श्वपाके च पण्डिताः समदर्शिनः॥',
    english:
        '"The humble sages, by virtue of true knowledge, see with equal vision a learned and gentle brāhmaṇa, a cow, an elephant, a dog and a dog-eater."',
  ),
  GitaShloka(
    chapter: 'BG 6.6',
    sanskrit:
        'बन्धुरात्मात्मनस्तस्य येनात्मैवात्मना जितः।\nअनात्मनस्तु शत्रुत्वे वर्तेतात्मैव शत्रुवत्॥',
    english:
        '"For him who has conquered the mind, the mind is the best of friends; but for one who has failed to do so, his mind will remain the greatest enemy."',
  ),
  GitaShloka(
    chapter: 'BG 10.8',
    sanskrit:
        'अहं सर्वस्य प्रभवो मत्तः सर्वं प्रवर्तते।\nइति मत्वा भजन्ते मां बुधा भावसमन्विताः॥',
    english:
        '"I am the source of all spiritual and material worlds. Everything emanates from Me. The wise who perfectly know this engage in My devotional service and worship Me with all their hearts."',
  ),
  GitaShloka(
    chapter: 'BG 11.33',
    sanskrit:
        'तस्मात्त्वमुत्तिष्ठ यशो लभस्व\nजित्वा शत्रून्भुङ्क्ष्व राज्यं समृद्धम्।\nमयैवैते निहताः पूर्वमेव\nनिमित्तमात्रं भव सव्यसाचिन्॥',
    english:
        '"Therefore get up! Prepare to fight and win glory. Conquer your enemies and enjoy a flourishing kingdom. They are already slain by My dispensation, and you, O Savyasācin, can be but an instrument in the fight."',
  ),
  GitaShloka(
    chapter: 'BG 12.15',
    sanskrit:
        'यस्मान्नोद्विजते लोको लोकान्नोद्विजते च यः।\nहर्षामर्षभयोद्वेगैर्मुक्तो यः स च मे प्रियः॥',
    english:
        '"He by whom no one is put into difficulty and who is not disturbed by anyone, who is liberated from happiness, distress, fear and anxiety, is very dear to Me."',
  ),
  GitaShloka(
    chapter: 'BG 16.1–3',
    sanskrit:
        'अभयं सत्त्वसंशुद्धिर्ज्ञानयोगव्यवस्थितिः।\nदानं दमश्च यज्ञश्च स्वाध्यायस्तप आर्जवम्॥',
    english:
        '"Fearlessness, purification of one’s existence, cultivation of spiritual knowledge, charity, self-control, performance of sacrifice, study of the Vedas, austerity, and simplicity — these are the divine qualities of a purified soul."',
  ),
  GitaShloka(
    chapter: 'BG 18.61',
    sanskrit:
        'ईश्वरः सर्वभूतानां हृद्देशेऽर्जुन तिष्ठति।\nभ्रामयन्सर्वभूतानि यन्त्रारूढानि मायया॥',
    english:
        '"The Supreme Lord resides in the hearts of all living beings, O Arjuna, directing their wanderings as if seated on a machine made of material energy."',
  ),
  GitaShloka(
    chapter: 'BG 18.78',
    sanskrit:
        'यत्र योगेश्वरः कृष्णो यत्र पार्थो धनुर्धरः।\nतत्र श्रीर्विजयो भूतिर्ध्रुवा नीतिर्मतिर्मम॥',
    english:
        '"Wherever there is Krishna, the Lord of all yoga, and wherever there is Arjuna, the supreme archer, there will also certainly be opulence, victory, extraordinary power, and morality. That is my firm conviction."',
  ),
];

class GitaShloka {
  final String chapter;
  final String sanskrit;
  final String english;
  const GitaShloka({
    required this.chapter,
    required this.sanskrit,
    required this.english,
  });
}

class GitaStartupDialog extends ConsumerStatefulWidget {
  const GitaStartupDialog({super.key, required this.shloka});

  final GitaShloka shloka;

  /// Pick a random shloka and show it, if the feature is enabled.
  static Future<void> showIfNeeded(BuildContext context, WidgetRef ref) async {
    final enabled = ref.read(gitaShlokaEnabledProvider);
    if (!enabled) return;

    final shloka = _kGitaShlokas[math.Random.secure().nextInt(_kGitaShlokas.length)];

    await showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (context) => GitaStartupDialog(shloka: shloka),
    );
  }

  /// Show a random shloka manually on-demand.
  static Future<void> showManual(BuildContext context) async {
    final shloka = _kGitaShlokas[math.Random.secure().nextInt(_kGitaShlokas.length)];
    await showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      builder: (context) => GitaStartupDialog(shloka: shloka),
    );
  }

  @override
  ConsumerState<GitaStartupDialog> createState() => _GitaStartupDialogState();
}

class _GitaStartupDialogState extends ConsumerState<GitaStartupDialog>
    with SingleTickerProviderStateMixin {
  late GitaShloka _currentShloka;
  late final AnimationController _orbitCtrl;

  @override
  void initState() {
    super.initState();
    _currentShloka = widget.shloka;
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = ref.watch(gitaShlokaEnabledProvider);
    final haptic = ref.read(hapticServiceProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          // Iridescent pastel radial & linear gradient matching Sholkas.jpg
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF141923),
                    Color(0xFF1A1F2C),
                    Color(0xFF121620),
                  ]
                : const [
                    Color(0xFFF4F7FC),
                    Color(0xFFFFF7ED),
                    Color(0xFFFAF5FF),
                  ],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.18),
              blurRadius: 36,
              spreadRadius: 2,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top close button & Sacred Om Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const ProfessionalIcon('•', size: 12),
                          const SizedBox(width: 5),
                          Text(
                            'DAILY DIVINE WISDOM',
                            style: GoogleFonts.ubuntu(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFFD97706),
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        haptic.lightTap();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // ── Celestial Orbital Star & 3D Icons Scene (Per Sholkas.jpg) ──
                SizedBox(
                  height: 140,
                  width: double.infinity,
                  child: AnimatedBuilder(
                    animation: _orbitCtrl,
                    builder: (context, child) {
                      final val = _orbitCtrl.value;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Concentric orbit circles
                          Container(
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                                width: 1.2,
                              ),
                            ),
                          ),
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFEC4899).withValues(alpha: 0.20),
                                width: 1.0,
                              ),
                            ),
                          ),

                          // Center Glowing Radiant 4-Pointed Celestial Star 
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFFFFBEB),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                                  blurRadius: 20,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                '•',
                                style: TextStyle(
                                  fontSize: 34,
                                  color: Color(0xFFF59E0B),
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),

                          // Orbiting Icon 1: Calendar 21
                          _buildOrbitIcon(
                            angle: (val * 2 * math.pi),
                            radius: 65,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Text(
                                '21',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                            ),
                          ),

                          // Orbiting Icon 2: Location Pin
                          _buildOrbitIcon(
                            angle: (val * 2 * math.pi) + (math.pi / 2),
                            radius: 65,
                            child: const ProfessionalIcon('PIN', size: 14),
                          ),

                          // Orbiting Icon 3: Sacred Conch / Shell
                          _buildOrbitIcon(
                            angle: (val * 2 * math.pi) + math.pi,
                            radius: 65,
                            child: const ProfessionalIcon('•', size: 14),
                          ),

                          // Orbiting Icon 4: Cosmic Globe
                          _buildOrbitIcon(
                            angle: (val * 2 * math.pi) + (3 * math.pi / 2),
                            radius: 65,
                            child: const ProfessionalIcon('WEB', size: 14),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Headline with dual-tone gradient styling
                Text(
                  'Daily Divine Wisdom',
                  style: GoogleFonts.ubuntu(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
                    letterSpacing: -0.4,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 2),

                Text(
                  _currentShloka.chapter,
                  style: GoogleFonts.ubuntu(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFD97706),
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 14),

                // ── Sanskrit / Kannada Shloka Card ──
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    _currentShloka.sanskrit,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF2C1E1E),
                      height: 1.55,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: 10),

                // ── English Contemplation Card ──
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A).withValues(alpha: 0.8)
                        : const Color(0xFFF59E0B).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_stories_rounded,
                            size: 14,
                            color: Color(0xFFD97706),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Contemplation',
                            style: GoogleFonts.ubuntu(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _currentShloka.english,
                        style: GoogleFonts.ubuntu(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontStyle: FontStyle.italic,
                          color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF475569),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Toggle: Show on startup
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wb_sunny_rounded, size: 16, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Show Shloka on App Startup',
                          style: GoogleFonts.ubuntu(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF334155),
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: isEnabled,
                        activeTrackColor: const Color(0xFFF59E0B),
                        onChanged: (val) {
                          ref.read(gitaShlokaEnabledProvider.notifier).toggle(val);
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ── Bottom Button: Continue ──
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      await haptic.lightTap();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFF111827),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    child: Text(
                      'Continue',
                      style: GoogleFonts.ubuntu(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrbitIcon({
    required double angle,
    required double radius,
    required Widget child,
  }) {
    final x = radius * math.cos(angle);
    final y = radius * math.sin(angle);

    return Transform.translate(
      offset: Offset(x, y),
      child: child,
    );
  }
}

