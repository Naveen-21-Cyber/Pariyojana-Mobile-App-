import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/velvet_colors.dart';

// --- iOS-Premium Shared Polish Widgets ---
// Used across all 5 tabs. Material 3 architecture, iOS premium aesthetic.

/// Glassmorphism Spotlight Search Bar — frosted glass, no chip badge,
/// animated coral focus ring. Matches Apple Spotlight / iOS 17 aesthetic.
class VSearchBar extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final List<String>? cyclingHints;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  const VSearchBar({
    super.key,
    required this.controller,
    this.hint = 'Search...',
    this.cyclingHints,
    this.onChanged,
    this.onClear,
  });

  @override
  State<VSearchBar> createState() => _VSearchBarState();
}

class _VSearchBarState extends State<VSearchBar>
    with SingleTickerProviderStateMixin {
  late final FocusNode _focus;
  late final AnimationController _animCtrl;
  late final Animation<double> _glowAnim;
  bool _hasText = false;
  bool _isFocused = false;
  int _hintIndex = 0;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _focus = FocusNode();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 230),
    );
    _glowAnim =
        CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic);
    _focus.addListener(() {
      final focused = _focus.hasFocus;
      if (focused != _isFocused) {
        setState(() => _isFocused = focused);
        if (focused) {
          _animCtrl.forward();
        } else {
          _animCtrl.reverse();
        }
      }
    });
    widget.controller.addListener(_onTextChanged);

    if (widget.cyclingHints != null && widget.cyclingHints!.length > 1) {
      _hintTimer = Timer.periodic(const Duration(milliseconds: 3200), (_) {
        if (mounted && !_isFocused && !_hasText) {
          setState(() {
            _hintIndex = (_hintIndex + 1) % widget.cyclingHints!.length;
          });
        }
      });
    }
  }

  void _onTextChanged() {
    final has = widget.controller.text.isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _focus.dispose();
    _animCtrl.dispose();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const accentColor = VelvetColors.coralPeach;

    final glassFill = isDark
        ? VelvetColors.darkBg.withValues(alpha: 0.88)
        : VelvetColors.lightSurface.withValues(alpha: 0.90);
    final defaultBorder = VelvetColors.border(context);

    return AnimatedBuilder(
      animation: _glowAnim,
      builder: (context, _) {
        final t = _glowAnim.value;
        final borderColor = Color.lerp(defaultBorder, accentColor, t)!;
        final borderWidth = 1.0 + (0.5 * t);

        return Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.40)
                    : VelvetColors.cocoa.withValues(alpha: 0.06),
                blurRadius: 12 + (4 * t),
                offset: const Offset(0, 3),
              ),
              if (t > 0.01)
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.18 * t),
                  blurRadius: 14 * t,
                  spreadRadius: 0,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                decoration: BoxDecoration(
                  color: glassFill,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: borderWidth),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 13),
                    // Search icon — animates to accent on focus
                    Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: Color.lerp(
                        VelvetColors.textSecondary(context),
                        accentColor,
                        t,
                      ),
                    ),
                    const SizedBox(width: 9),
                    // Text field
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        focusNode: _focus,
                        onChanged: widget.onChanged,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                          color: VelvetColors.textPrimary(context),
                        ),
                        decoration: InputDecoration(
                          hintText: (widget.cyclingHints != null && widget.cyclingHints!.isNotEmpty)
                              ? widget.cyclingHints![_hintIndex % widget.cyclingHints!.length]
                              : widget.hint,
                          hintStyle: TextStyle(
                            color: VelvetColors.textMuted(context)
                                .withValues(alpha: 0.85),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.2,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 14),
                        ),
                        textInputAction: TextInputAction.search,
                        keyboardAppearance: Theme.of(context).brightness,
                      ),
                    ),
                    // Clear button — flat pill, NO circle
                    if (_hasText)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.controller.clear();
                          widget.onChanged?.call('');
                          widget.onClear?.call();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: VelvetColors.chipBg(context),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: VelvetColors.textPrimary(context)
                                .withValues(alpha: 0.70),
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 10),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}


/// iOS-style uppercase section header.
class VSectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;
  final EdgeInsetsGeometry padding;

  const VSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
    this.padding = const EdgeInsets.fromLTRB(0, 20, 0, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: VelvetColors.textSecondary(context),
            ),
          ),
          if (trailing != null)
            GestureDetector(
              onTap: onTrailingTap,
              child: Text(
                trailing!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: VelvetColors.coralPeach,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Premium empty state.
class VEmptyState extends StatelessWidget {
  final IconData icon;
  final String headline;
  final String subtext;
  final String? ctaLabel;
  final VoidCallback? onCta;

  const VEmptyState({
    super.key,
    required this.icon,
    required this.headline,
    required this.subtext,
    this.ctaLabel,
    this.onCta,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: VelvetColors.surface(context),
                border: Border.all(
                  color: VelvetColors.border(context),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: 38,
                color: VelvetColors.textSecondary(context).withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              headline,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: VelvetColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtext,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: VelvetColors.textSecondary(context),
              ),
            ),
            if (ctaLabel != null) ...[
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onCta?.call();
                },
                child: Text(ctaLabel!, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact pill badge for showing counts/stats.
class VStatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const VStatPill({
    super.key,
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.35 : 0.25),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: color.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

/// iOS-style inset divider used between list items.
class VListDivider extends StatelessWidget {
  final double indent;

  const VListDivider({super.key, this.indent = 16});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 0.5,
      indent: indent,
      endIndent: 0,
      color: VelvetColors.border(context).withValues(alpha: 0.6),
    );
  }
}

/// Shimmer Loading Skeleton List — provides a silky-smooth iOS loading state
/// for feeds, trackers, and vaults instead of jarring spinners.
class VSkeletonList extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const VSkeletonList({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 88,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? const Color(0xFF0A0A0A)
        : const Color(0xFFE2E8F0).withValues(alpha: 0.7);
    final highlightColor = isDark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFFF8FAFC);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      period: const Duration(milliseconds: 1400),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, _) => Container(
          height: itemHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white10 : Colors.black12,
              width: 1,
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 160,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 100,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

