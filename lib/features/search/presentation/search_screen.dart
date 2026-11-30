import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/velvet_colors.dart';
import '../../../shared_widgets/glass_container.dart';
import '../domain/search_result.dart';
import 'search_notifier.dart';
import '../../../shared_widgets/professional_icon.dart';

/// Universal Intelligence Search — full-screen overlay.
///
/// Entry: push('/search') from the top-bar search icon.
/// Queries all 4 silos via FTS5 with 300ms debounce.
/// Results grouped by silo, tapping navigates to detail.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();

    // Autofocus after frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FadeTransition(
      opacity: _fadeAnim,
      child: Scaffold(
        backgroundColor: VelvetColors.background(context),
        body: SafeArea(
          child: Column(
            children: [
              // ── Search bar ────────────────────────────────────────────────
              _SearchBar(
                controller: _controller,
                focusNode: _focusNode,
                onChanged: (q) =>
                    ref.read(searchProvider.notifier).onQueryChanged(q),
                onClear: () {
                  _controller.clear();
                  ref.read(searchProvider.notifier).clear();
                },
                onBack: () => context.pop(),
              ),

              // ── Results / states ──────────────────────────────────────────
              Expanded(
                child: _buildBody(context, state, isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, SearchState state, bool isDark) {
    if (state.isLoading) {
      return const _SkeletonList();
    }

    if (state.error != null) {
      return _CenteredMessage(
        icon: Icons.error_outline_rounded,
        iconColor: VelvetColors.coralPeach,
        text: state.error!,
      );
    }

    if (state.query.isEmpty) {
      return _SearchHint();
    }

    if (state.query.length < 2) {
      return const _CenteredMessage(
        icon: Icons.search_rounded,
        iconColor: Color(0xFF64748B),
        text: 'Type at least 2 characters…',
      );
    }

    if (state.isEmpty) {
      return _CenteredMessage(
        icon: Icons.manage_search_rounded,
        iconColor: VelvetColors.periwinkle,
        text: 'No results for "${state.query}"',
      );
    }

    // Grouped results
    final grouped = state.grouped;
    final order = [
      SearchSilo.idea,
      SearchSilo.project,
      SearchSilo.researchPaper,
      SearchSilo.jobApplication,
    ];

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 32),
      itemCount: order
          .where((s) => grouped.containsKey(s))
          .fold<int>(0, (count, s) => count + 1 + (grouped[s]?.length ?? 0)),
      itemBuilder: (context, index) {
        // Flatten grouped sections into a single list with headers
        final items = <_ListItem>[];
        for (final silo in order) {
          final siloResults = grouped[silo];
          if (siloResults == null || siloResults.isEmpty) continue;
          items.add(_ListItem.header(silo, siloResults.length));
          for (final r in siloResults) {
            items.add(_ListItem.result(r));
          }
        }
        if (index >= items.length) return const SizedBox.shrink();
        final item = items[index];
        if (item.isHeader) {
          return _SiloHeader(silo: item.silo!, count: item.count!);
        }
        return _ResultCard(
          result: item.result!,
          query: state.query,
          onTap: () {
            HapticFeedback.selectionClick();
            context.push(item.result!.detailPath);
          },
        );
      },
    );
  }
}

// ── List item union type ───────────────────────────────────────────────────────

class _ListItem {
  final bool isHeader;
  final SearchSilo? silo;
  final int? count;
  final SearchResult? result;

  const _ListItem.header(this.silo, this.count)
      : isHeader = true,
        result = null;

  const _ListItem.result(this.result)
      : isHeader = false,
        silo = null,
        count = null;
}

// ── Search bar ─────────────────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onBack;

  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: GlassContainer(
        borderRadius: 18,
        blurSigma: 10,
        showBorder: false,
        showSpecularHighlight: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              color: VelvetColors.textSecondary(context),
              tooltip: 'Back',
              onPressed: onBack,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: VelvetColors.textPrimary(context),
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'Search ideas, projects, research, jobs…',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 15,
                    color: isDark
                        ? const Color(0xFF64748B)
                        : const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  isDense: true,
                ),
                textInputAction: TextInputAction.search,
                keyboardType: TextInputType.text,
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: controller.text.isNotEmpty
                  ? IconButton(
                      key: const ValueKey('clear'),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: VelvetColors.textSecondary(context),
                      tooltip: 'Clear',
                      onPressed: onClear,
                    )
                  : const Icon(
                      key: ValueKey('search'),
                      Icons.search_rounded,
                      size: 20,
                      color: Color(0xFF6366F1),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Silo header ────────────────────────────────────────────────────────────────

class _SiloHeader extends StatelessWidget {
  final SearchSilo silo;
  final int count;

  const _SiloHeader({required this.silo, required this.count});

  static const _siloColor = {
    SearchSilo.idea: Color(0xFFF59E0B),
    SearchSilo.project: Color(0xFF10B981),
    SearchSilo.researchPaper: Color(0xFF6366F1),
    SearchSilo.jobApplication: Color(0xFF06B6D4),
  };

  @override
  Widget build(BuildContext context) {
    final color = _siloColor[silo] ?? VelvetColors.periwinkle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProfessionalIcon(silo.emoji, size: 13),
                const SizedBox(width: 6),
                Text(
                  silo.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: color,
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
}

// ── Result card ────────────────────────────────────────────────────────────────

class _ResultCard extends StatelessWidget {
  final SearchResult result;
  final String query;
  final VoidCallback onTap;

  const _ResultCard({
    required this.result,
    required this.query,
    required this.onTap,
  });

  static const _siloColor = {
    SearchSilo.idea: Color(0xFFF59E0B),
    SearchSilo.project: Color(0xFF10B981),
    SearchSilo.researchPaper: Color(0xFF6366F1),
    SearchSilo.jobApplication: Color(0xFF06B6D4),
  };

  @override
  Widget build(BuildContext context) {
    final color = _siloColor[result.silo] ?? VelvetColors.periwinkle;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark
                  ? VelvetColors.darkCard
                  : VelvetColors.lightCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: color.withValues(alpha: 0.18),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title with query terms highlighted
                _HighlightedText(
                  text: result.title,
                  query: query,
                  baseStyle: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: VelvetColors.textPrimary(context),
                  ),
                  highlightColor: color,
                ),
                if (result.snippet.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  // Snippet — parse *term* markers from FTS5
                  _SnippetText(
                    raw: result.snippet,
                    baseStyle: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: VelvetColors.textSecondary(context),
                      height: 1.4,
                    ),
                    highlightColor: color,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Snippet renderer ───────────────────────────────────────────────────────────

/// Parses FTS5 snippet output with `*term*` bold markers into a [RichText].
class _SnippetText extends StatelessWidget {
  final String raw;
  final TextStyle baseStyle;
  final Color highlightColor;

  const _SnippetText({
    required this.raw,
    required this.baseStyle,
    required this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        children: _parseSnippet(raw, baseStyle, highlightColor),
      ),
    );
  }

  List<InlineSpan> _parseSnippet(
      String raw, TextStyle base, Color highlight) {
    final spans = <InlineSpan>[];
    final parts = raw.split('*');
    for (int i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (part.isEmpty) continue;
      final isBold = i % 2 == 1; // odd segments are between stars
      spans.add(TextSpan(
        text: part,
        style: isBold
            ? base.copyWith(
                fontWeight: FontWeight.w700,
                color: highlight,
                backgroundColor:
                    highlight.withValues(alpha: 0.12),
              )
            : base,
      ));
    }
    return spans;
  }
}

// ── Query-term highlighter (for title) ────────────────────────────────────────

class _HighlightedText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle baseStyle;
  final Color highlightColor;

  const _HighlightedText({
    required this.text,
    required this.query,
    required this.baseStyle,
    required this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    final lower = text.toLowerCase();
    final q = query.toLowerCase().trim();
    if (q.isEmpty || !lower.contains(q)) {
      return Text(text, style: baseStyle, maxLines: 2, overflow: TextOverflow.ellipsis);
    }

    final spans = <TextSpan>[];
    int start = 0;
    int idx = lower.indexOf(q);
    while (idx != -1) {
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx), style: baseStyle));
      }
      spans.add(TextSpan(
        text: text.substring(idx, idx + q.length),
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w800,
          color: highlightColor,
        ),
      ));
      start = idx + q.length;
      idx = lower.indexOf(q, start);
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: baseStyle));
    }

    return RichText(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(children: spans),
    );
  }
}

// ── Supporting widgets ─────────────────────────────────────────────────────────

class _SearchHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ProfessionalIcon('FIND', size: 52),
            const SizedBox(height: 16),
            Text(
              'Universal Intelligence Search',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: VelvetColors.textPrimary(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Search across all your ideas, projects,\nresearch papers and job applications.',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: VelvetColors.textSecondary(context),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _HintChip(emoji: 'IDEA', label: 'Idea Vault', color: Color(0xFFF59E0B)),
                _HintChip(emoji: 'DIR', label: 'Projects', color: Color(0xFF10B981)),
                _HintChip(emoji: 'DOC', label: 'Research', color: Color(0xFF6366F1)),
                _HintChip(emoji: 'JOB', label: 'Jobs', color: Color(0xFF06B6D4)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HintChip extends StatelessWidget {
  final String emoji;
  final String label;
  final Color color;

  const _HintChip({required this.emoji, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.30), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfessionalIcon(emoji, size: 12),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;

  const _CenteredMessage({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: iconColor),
            const SizedBox(height: 12),
            Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 14.5,
                color: VelvetColors.textSecondary(context),
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: 6,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: isDark ? VelvetColors.darkCard : VelvetColors.lightCard,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
