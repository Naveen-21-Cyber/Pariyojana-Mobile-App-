import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';
import '../../../../core/database/database.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../../core/security/forensic_security_guard.dart';
import '../../../../core/security/auth_service.dart';
import '../presentation/sovereign_vault_providers.dart';

// ── Vault Theme Tokens ─────────────────────────────────────────────────────────

const _kCrimson = Color(0xFFDC2626);
const _kCrimsonDark = Color(0xFF991B1B);
const _kCrimsonGlow = Color(0x33DC2626);
const _kGold = Color(0xFFD97706);

class SovereignVaultScreen extends ConsumerStatefulWidget {
  const SovereignVaultScreen({super.key});

  @override
  ConsumerState<SovereignVaultScreen> createState() => _SovereignVaultScreenState();
}

class _SovereignVaultScreenState extends ConsumerState<SovereignVaultScreen>
    with TickerProviderStateMixin {
  final LocalAuthentication _auth = LocalAuthentication();

  bool _isAuthenticated = false;
  bool _isAuthenticating = false;
  String? _authError;

  late final AnimationController _doorController;
  late final Animation<double> _doorAngle;
  late final AnimationController _pulseController;
  late final Animation<double> _pulse;
  late final AnimationController _contentFadeController;
  late final Animation<double> _contentFade;

  @override
  void initState() {
    super.initState();
    ForensicSecurityGuard.addLockListener(_onSecurityLock);

    _doorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _doorAngle = Tween<double>(begin: 0, end: -math.pi / 2).animate(
      CurvedAnimation(parent: _doorController, curve: Curves.easeInOutCubic),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _contentFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _contentFade = CurvedAnimation(
      parent: _contentFadeController,
      curve: Curves.easeIn,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  void _onSecurityLock() {
    if (mounted) {
      setState(() {
        _isAuthenticated = false;
        _authError = 'Security integrity breach detected. Vault locked.';
      });
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    ForensicSecurityGuard.removeLockListener(_onSecurityLock);
    _doorController.dispose();
    _pulseController.dispose();
    _contentFadeController.dispose();
    super.dispose();
  }

  // ── Auth ───────────────────────────────────────────────────────────────────

  Future<void> _authenticate() async {
    setState(() {
      _isAuthenticating = true;
      _authError = null;
    });

    if (!ForensicSecurityGuard.isSecureSessionActive) {
      setState(() {
        _isAuthenticating = false;
        _authError = 'Security integrity breach detected. Sovereign Vault locked.';
      });
      return;
    }

    final authStatus = ref.read(authServiceProvider);
    if (authStatus != AuthStatus.unlocked) {
      setState(() {
        _isAuthenticating = false;
        _authError = 'App vault must be unlocked before accessing Sovereign Vault.';
      });
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    try {
      final canBio = await _auth.canCheckBiometrics;
      final canAuth = canBio || await _auth.isDeviceSupported();

      if (!canAuth) {
        setState(() {
          _isAuthenticating = false;
          _authError = 'Biometrics not configured on this device.';
        });
        return;
      }

      final didAuth = await _auth.authenticate(
        localizedReason: 'Unlock your Sovereign Vault',
        options: const AuthenticationOptions(
          // biometricOnly: false — allow device PIN/pattern as fallback so
          // users without enrolled fingerprint can still access their vault.
          // This is consistent with AuthService.authenticateBiometrics() behavior.
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (didAuth) {
        unawaited(HapticFeedback.heavyImpact());
        await _doorController.forward();
        setState(() {
          _isAuthenticated = true;
          _isAuthenticating = false;
        });
        unawaited(_contentFadeController.forward());
      } else {
        setState(() => _isAuthenticating = false);
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() {
        _isAuthenticating = false;
        _authError = e.toString();
      });
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0A0A0F) : VelvetColors.background(context);

    return Scaffold(
      backgroundColor: bgColor,
      body: _isAuthenticated ? _buildVaultContent(isDark) : _buildGateView(isDark),
    );
  }

  // ── Gate view ──────────────────────────────────────────────────────────────

  Widget _buildGateView(bool isDark) {
    return Stack(
      children: [
        // Background grid
        CustomPaint(
          painter: _GridPainter(isDark: isDark),
          size: Size.infinite,
        ),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Vault door
              AnimatedBuilder(
                animation: _doorController,
                builder: (context, child) {
                  return Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(_doorAngle.value),
                    child: child,
                  );
                },
                child: _VaultDoor(pulseAnimation: _pulse, isDark: isDark),
              ),
              const SizedBox(height: 48),
              if (_isAuthenticating) ...[
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: _kCrimson,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Verifying Biometrics…',
                  style: GoogleFonts.inter(
                    color: VelvetColors.textSecondary(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ] else if (_authError != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    _authError!,
                    style: GoogleFonts.inter(
                      color: _kCrimson,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 20),
                _buildRetryButton(),
              ] else ...[
                Text(
                  'Tap to unlock vault with fingerprint',
                  style: GoogleFonts.inter(
                    color: VelvetColors.textSecondary(context),
                    fontSize: 13,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 20),
                _buildRetryButton(),
              ],
            ],
          ),
        ),
        // Back button
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: IconButton(
              icon: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context)),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRetryButton() {
    return TextButton.icon(
      onPressed: _authenticate,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        backgroundColor: _kCrimson.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: const Icon(Icons.fingerprint, color: _kCrimson, size: 22),
      label: Text(
        'Authenticate',
        style: GoogleFonts.inter(color: _kCrimson, fontWeight: FontWeight.bold, fontSize: 14),
      ),
    );
  }

  // ── Vault content ──────────────────────────────────────────────────────────

  Widget _buildVaultContent(bool isDark) {
    final ideasAsync = ref.watch(sovereignIdeasProvider);

    return FadeTransition(
      opacity: _contentFade,
      child: CustomScrollView(
        slivers: [
          _buildSliverAppBar(isDark),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            sliver: ideasAsync.when(
              data: (ideas) => ideas.isEmpty
                  ? SliverFillRemaining(child: _EmptyState(isDark: isDark))
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => _IdeaCard(
                          idea: ideas[i],
                          isDark: isDark,
                          onDemote: () => _demote(ideas[i]),
                          onDelete: () => _delete(ideas[i]),
                        ),
                        childCount: ideas.length,
                      ),
                    ),
              loading: () => const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: _kCrimson),
                ),
              ),
              error: (e, _) => const SliverFillRemaining(
                child: Center(
                  child: Text(
                    'Error loading vault items',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(bool isDark) {
    final appBarBg = isDark ? const Color(0xFF0A0A0F) : VelvetColors.background(context);

    return SliverAppBar(
      backgroundColor: appBarBg,
      expandedHeight: 110,
      pinned: true,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: VelvetColors.iconColor(context), size: 20),
        onPressed: () => Navigator.of(context).pop(),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.add_circle_rounded, color: _kCrimson, size: 28),
          tooltip: 'Add secure note',
          onPressed: _showAddDialog,
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 56, bottom: 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: _kGold.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_rounded, color: _kGold, size: 16),
            ),
            const SizedBox(width: 8),
            Text(
              'Secure Vault',
              style: GoogleFonts.ubuntu(
                color: VelvetColors.textPrimary(context),
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [_kCrimsonDark, Color(0xFF0A0A0F)]
                  : [VelvetColors.cardSurface(context), VelvetColors.background(context)],
            ),
          ),
        ),
      ),
    );
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _demote(Idea idea) async {
    await ref.read(demoteFromSovereignProvider)(idea.id);
    if (mounted) {
      GlassSnackBar.show(context, 'Moved to Ideas Vault');
    }
  }

  Future<void> _delete(Idea idea) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1A0E12) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Delete permanently?',
            style: GoogleFonts.ubuntu(
              color: VelvetColors.textPrimary(ctx),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'This note will be permanently erased from the Secure Vault. This action cannot be undone.',
            style: GoogleFonts.inter(
              color: VelvetColors.textSecondary(ctx),
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: GoogleFonts.inter(color: VelvetColors.textSecondary(ctx), fontWeight: FontWeight.w600)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _kCrimson,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Delete', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(deleteSovereignIdeaProvider)(idea.id);
      if (mounted) {
        GlassSnackBar.show(context, 'Note permanently erased');
      }
    }
  }

  Future<void> _showAddDialog() async {
    final controller = TextEditingController();
    String category = 'Ideas';

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF181014) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.lock_rounded, color: _kCrimson, size: 22),
              const SizedBox(width: 8),
              Text(
                'Add to Secure Vault',
                style: GoogleFonts.ubuntu(
                  color: VelvetColors.textPrimary(ctx),
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  maxLines: 4,
                  style: GoogleFonts.inter(
                    color: VelvetColors.textPrimary(ctx),
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Enter confidential idea, project notes, or research…',
                    hintStyle: GoogleFonts.inter(
                      color: VelvetColors.textSecondary(ctx).withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3F4F6),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: isDark ? _kCrimsonDark.withValues(alpha: 0.4) : const Color(0xFFE5E7EB)),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: _kCrimson, width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Category',
                  style: GoogleFonts.ubuntu(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: VelvetColors.textSecondary(ctx),
                  ),
                ),
                const SizedBox(height: 6),
                StatefulBuilder(
                  builder: (ctx2, setInner) => DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: isDark ? const Color(0xFF1E1418) : Colors.white,
                    style: GoogleFonts.inter(
                      color: VelvetColors.textPrimary(ctx),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: VelvetColors.iconColor(ctx)),
                    items: const [
                      DropdownMenuItem(value: 'Ideas', child: Text('Ideas')),
                      DropdownMenuItem(value: 'Projects', child: Text('Projects')),
                      DropdownMenuItem(value: 'Research', child: Text('Research')),
                      DropdownMenuItem(value: 'Notes', child: Text('Notes')),
                    ],
                    onChanged: (v) => setInner(() => category = v ?? 'Ideas'),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3F4F6),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: isDark ? _kCrimsonDark.withValues(alpha: 0.4) : const Color(0xFFE5E7EB)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: const BorderSide(color: _kCrimson, width: 1.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: VelvetColors.textSecondary(ctx), fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kCrimson,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.lock_outline_rounded, size: 16),
              label: Text('Save & Lock', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
              onPressed: () async {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  await ref.read(addSovereignIdeaProvider)(text, category);
                  unawaited(HapticFeedback.mediumImpact());
                  if (mounted) {
                    GlassSnackBar.show(context, 'Secured in Vault!');
                  }
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
          ],
        );
      },
    );

    controller.dispose();
  }
}

// ── Vault door widget ──────────────────────────────────────────────────────────

class _VaultDoor extends StatelessWidget {
  const _VaultDoor({required this.pulseAnimation, required this.isDark});

  final Animation<double> pulseAnimation;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final doorBgColors = isDark
        ? const [Color(0xFF2D1010), Color(0xFF0D0D0D)]
        : const [Color(0xFFFFFFFF), Color(0xFFEDE8E3)];
    final shadowColor = isDark ? _kCrimsonGlow : Colors.black.withValues(alpha: 0.12);

    return AnimatedBuilder(
      animation: pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: pulseAnimation.value,
          child: child,
        );
      },
      child: Container(
        width: 200,
        height: 240,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: RadialGradient(
            colors: doorBgColors,
            center: Alignment.center,
            radius: 0.85,
          ),
          border: Border.all(color: _kCrimsonDark, width: 3),
          boxShadow: [
            BoxShadow(color: shadowColor, blurRadius: 30, spreadRadius: 4),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Concentric rings (vault aesthetic)
            _Ring(size: 180, color: _kCrimsonDark.withValues(alpha: isDark ? 0.3 : 0.15)),
            _Ring(size: 140, color: _kCrimsonDark.withValues(alpha: isDark ? 0.4 : 0.22)),
            _Ring(size: 100, color: _kCrimsonDark.withValues(alpha: isDark ? 0.5 : 0.3)),
            // Centre lock
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kCrimsonDark,
                border: Border.all(color: _kGold, width: 2),
                boxShadow: const [BoxShadow(color: _kCrimsonGlow, blurRadius: 12)],
              ),
              child: const Icon(Icons.lock_outline, color: _kGold, size: 28),
            ),
            // Handle
            Positioned(
              right: 14,
              child: Container(
                width: 12,
                height: 40,
                decoration: BoxDecoration(
                  color: _kGold,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            // Bolt indicators
            ...List.generate(4, (i) {
              const r = 82.0;
              final angle = i * math.pi / 2 + math.pi / 4;
              return Positioned(
                left: 100 + r * math.cos(angle) - 5,
                top: 120 + r * math.sin(angle) - 5,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: _kGold,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.5),
      ),
    );
  }
}

// ── Idea card ──────────────────────────────────────────────────────────────────

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({
    required this.idea,
    required this.isDark,
    required this.onDemote,
    required this.onDelete,
  });

  final Idea idea;
  final bool isDark;
  final VoidCallback onDemote;
  final VoidCallback onDelete;

  // Map old jargon to clean labels
  String _normalizeCategory(String cat) {
    switch (cat.toLowerCase()) {
      case 'sovereign':
        return'Ideas';
      case 'strategy':
        return'Projects';
      case 'confidential':
        return'Research';
      case 'vision':
        return'Notes';
      case 'ideas':
        return'Ideas';
      case 'projects':
        return'Projects';
      case 'research':
        return'Research';
      case 'notes':
        return'Notes';
      default:
        return' ';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF170D10) : Colors.white;
    final borderColor = isDark ? _kCrimsonDark.withValues(alpha: 0.4) : const Color(0xFFE5E7EB);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        type: MaterialType.transparency,
        child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _kCrimson.withValues(alpha: 0.15),
            border: Border.all(color: _kCrimson.withValues(alpha: 0.3)),
          ),
          child: const Icon(Icons.lock_rounded, color: _kCrimson, size: 18),
        ),
        title: Text(
          idea.content,
          style: GoogleFonts.inter(
            color: VelvetColors.textPrimary(context),
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.45,
          ),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _kCrimson.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _normalizeCategory(idea.category),
                  style: GoogleFonts.inter(
                    color: _kCrimson,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
        trailing: PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: VelvetColors.iconColor(context), size: 20),
          color: isDark ? const Color(0xFF1E1418) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          itemBuilder: (ctx) => [
            PopupMenuItem(
              value: 'demote',
              child: Row(
                children: [
                  Icon(Icons.lock_open_rounded, color: VelvetColors.textPrimary(ctx), size: 18),
                  const SizedBox(width: 10),
                  Text(
                    'Move to Ideas Vault',
                    style: GoogleFonts.inter(color: VelvetColors.textPrimary(ctx), fontSize: 13),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  const Icon(Icons.delete_outline_rounded, color: _kCrimson, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    'Delete permanently',
                    style: GoogleFonts.inter(color: _kCrimson, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
          onSelected: (v) {
            if (v == 'demote') onDemote();
            if (v == 'delete') onDelete();
          },
        ),
        ),
      ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kCrimson.withValues(alpha: 0.12),
              ),
              child: const Icon(Icons.lock_outline_rounded, color: _kCrimson, size: 56),
            ),
            const SizedBox(height: 20),
            Text(
              'Secure Vault is empty',
              style: GoogleFonts.ubuntu(
                color: VelvetColors.textPrimary(context),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap + to add your first confidential note or idea.\nOr tap the lock icon on any idea to move it here.',
              style: GoogleFonts.inter(
                color: VelvetColors.textSecondary(context),
                fontSize: 13,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Background grid painter ────────────────────────────────────────────────────

class _GridPainter extends CustomPainter {
  final bool isDark;

  _GridPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kCrimson.withValues(alpha: isDark ? 0.05 : 0.03)
      ..strokeWidth = 0.5;

    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
