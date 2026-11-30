import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../../shared_widgets/clay_card.dart';

class PdfHighlighterSheet extends StatefulWidget {
  final String paperTitle;
  final String? abstractText;

  const PdfHighlighterSheet({
    super.key,
    required this.paperTitle,
    this.abstractText,
  });

  static Future<void> show(BuildContext context, String title, [String? abstractText]) async {
    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PdfHighlighterSheet(paperTitle: title, abstractText: abstractText),
    );
  }

  @override
  State<PdfHighlighterSheet> createState() => _PdfHighlighterSheetState();
}

class _PdfHighlighterSheetState extends State<PdfHighlighterSheet> {
  final List<String> _highlights = [];
  final TextEditingController _quoteController = TextEditingController();
  List<String> _suggestedExcerpts = [];

  @override
  void initState() {
    super.initState();
    _buildSuggestedExcerpts();
  }

  void _buildSuggestedExcerpts() {
    final text = widget.abstractText;
    if (text != null && text.isNotEmpty) {
      final sentences = text
          .split(RegExp(r'\. |\n+'))
          .map((s) => s.trim())
          .where((s) => s.length > 25 && s.length < 250)
          .take(8)
          .toList();
      _suggestedExcerpts = sentences;
    }
  }

  @override
  void dispose() {
    _quoteController.dispose();
    super.dispose();
  }

  void _addHighlight(String text) {
    if (text.trim().isNotEmpty) {
      HapticFeedback.lightImpact();
      setState(() {
        _highlights.add(text.trim());
      });
      _quoteController.clear();
      GlassSnackBar.show(context, 'Quote highlight added!');
    }
  }

  void _exportHighlightsToClipboard() {
    if (_highlights.isEmpty) return;
    HapticFeedback.mediumImpact();
    final buffer = StringBuffer();
    buffer.writeln('# Research Highlights: ${widget.paperTitle}\n');
    for (int i = 0; i < _highlights.length; i++) {
      buffer.writeln('> ${i + 1}. "${_highlights[i]}"\n');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    GlassSnackBar.show(context, 'Markdown highlights copied to clipboard!');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF000000) : const Color(0xFFFAF8F5),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.35 : 0.2),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          // iOS Drag Handle
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Container(
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black26,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.edit_note_rounded, color: VelvetColors.coralPeach, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.paperTitle,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(context),
                          letterSpacing: -0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Highlight quotes, excerpts & key citations',
                        style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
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
          ),
          const Divider(height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Quick Suggested Excerpts From Document
                  if (_suggestedExcerpts.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, size: 14, color: VelvetColors.coralPeach),
                        const SizedBox(width: 6),
                        Text(
                          'TAP TO ADD EXCERPT FROM DOCUMENT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: VelvetColors.textSecondary(context),
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _suggestedExcerpts.map((excerpt) {
                          final isAlreadyAdded = _highlights.contains(excerpt);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: InkWell(
                              onTap: isAlreadyAdded ? null : () => _addHighlight(excerpt),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 240),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isAlreadyAdded
                                      ? Colors.grey.withValues(alpha: 0.15)
                                      : VelvetColors.cardSurface(context),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isAlreadyAdded
                                        ? Colors.transparent
                                        : VelvetColors.periwinkle.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  isAlreadyAdded ?' $excerpt' : '+ "$excerpt"',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isAlreadyAdded
                                        ? VelvetColors.textSecondary(context)
                                        : VelvetColors.textPrimary(context),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Custom Quote Input
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quoteController,
                          style: TextStyle(fontSize: 12.5, color: VelvetColors.textPrimary(context)),
                          decoration: InputDecoration(
                            hintText: 'Enter or paste highlighted quote...',
                            hintStyle: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context)),
                            filled: true,
                            fillColor: VelvetColors.cardSurface(context),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: VelvetColors.border(context)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VelvetColors.coralPeach,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          elevation: 0,
                        ),
                        onPressed: () => _addHighlight(_quoteController.text),
                        child: const Icon(Icons.add_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  const Text(
                    'HIGHLIGHTED ANNOTATIONS & QUOTES',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.periwinkle,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 10),

                  _highlights.isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: VelvetColors.cardSurface(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: VelvetColors.border(context)),
                          ),
                          child: Center(
                            child: Text(
                              'No quotes highlighted yet.\nType a quote or tap an excerpt above to annotate.',
                              style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : Column(
                          children: _highlights.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final highlight = entry.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: ClayCard(
                                color: VelvetColors.cardSurface(context),
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: VelvetColors.coralPeach,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '"$highlight"',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontStyle: FontStyle.italic,
                                          color: VelvetColors.textPrimary(context),
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                      onPressed: () {
                                        HapticFeedback.lightImpact();
                                        setState(() {
                                          _highlights.removeAt(idx);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ],
              ),
            ),
          ),

          // Bottom Bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VelvetColors.cardSurface(context),
              border: Border(top: BorderSide(color: VelvetColors.border(context))),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.content_copy_rounded, size: 18),
                label: const Text(
                  'Export Markdown Highlights to Clipboard',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: _exportHighlightsToClipboard,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
