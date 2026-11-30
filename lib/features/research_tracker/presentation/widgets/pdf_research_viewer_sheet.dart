import 'dart:async';
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:printing/printing.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../../core/security/security_sanitizer.dart';
import 'pdf_highlighter_sheet.dart';
import 'pdf_research_summarizer.dart';
import '../../../../shared_widgets/app_lottie.dart';

class PdfResearchViewerSheet extends ConsumerStatefulWidget {
  final String? initialTitle;
  final String? initialContent;
  final String? initialFilePath;

  const PdfResearchViewerSheet({
    super.key,
    this.initialTitle,
    this.initialContent,
    this.initialFilePath,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialTitle,
    String? initialContent,
    String? initialFilePath,
  }) async {
    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => PdfResearchViewerSheet(
        initialTitle: initialTitle,
        initialContent: initialContent,
        initialFilePath: initialFilePath,
      ),
    );
  }

  @override
  ConsumerState<PdfResearchViewerSheet> createState() => _PdfResearchViewerSheetState();
}

class _PdfResearchViewerSheetState extends ConsumerState<PdfResearchViewerSheet> {
  String? _documentTitle;
  String? _extractedContent;
  String? _filePath;
  Uint8List? _pdfBytes;
  int _fileSizeBytes = 0;
  bool _isLoading = false;
  bool _isExtracting = false;
  double _loadingProgress = 0.0; // 0.0–1.0 for large file progress display
  int _viewMode = 0; // 0 = Visual PDF Canvas, 1 = Clean Extracted Text
  double _fontSize = 13.5;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _textScrollController = ScrollController();
  final TransformationController _transformationController = TransformationController();
  double _currentScale = 1.0;

  /// 75 MB hard cap — beyond this Android OOMs trying to render all pages
  static const int _maxPdfSizeBytes = 75 * 1024 * 1024;
  /// Show a caution warning above 15 MB
  static const int _largePdfWarnBytes = 15 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_onTransformationChanged);
    _documentTitle = widget.initialTitle ?? 'Academic Research PDF';
    _extractedContent = widget.initialContent;
    _filePath = widget.initialFilePath;

    if (_filePath != null) {
      _loadPdfFromPath(_filePath!);
    } else if (widget.initialContent != null && widget.initialContent!.isNotEmpty) {
      _generatePdfFromText(widget.initialTitle ?? 'Academic Paper', widget.initialContent!);
    }
  }

  void _onTransformationChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.04) {
      if (mounted) setState(() => _currentScale = scale);
    }
  }

  void _zoomIn() {
    final newScale = math.min(_currentScale + 0.35, 4.5);
    _setZoom(newScale);
  }

  void _zoomOut() {
    final newScale = math.max(_currentScale - 0.35, 0.75);
    _setZoom(newScale);
  }

  void _resetZoom() {
    _setZoom(1.0);
  }

  void _setZoom(double targetScale) {
    if (mounted) {
      setState(() => _currentScale = targetScale);
      _transformationController.value = Matrix4.diagonal3Values(targetScale, targetScale, 1.0);
    }
  }

  void _handleDoubleTap(TapDownDetails details) {
    if (_currentScale > 1.2) {
      _resetZoom();
    } else {
      final position = details.localPosition;
      const targetScale = 2.2;
      final x = -position.dx * (targetScale - 1);
      final y = -position.dy * (targetScale - 1);
      _transformationController.value = Matrix4.diagonal3Values(targetScale, targetScale, 1.0)
        ..setTranslationRaw(x, y, 0.0);
      if (mounted) setState(() => _currentScale = targetScale);
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    _searchController.dispose();
    _textScrollController.dispose();
    _pdfBytes = null; // Free native buffer immediately for GC
    super.dispose();
  }

  Future<void> _loadPdfFromPath(String path) async {
    try {
      setState(() {
        _isLoading = true;
        _loadingProgress = 0.0;
      });

      Uint8List bytes;
      if (path.startsWith('http://') || path.startsWith('https://')) {
        setState(() => _loadingProgress = 0.3);
        // Automatically upgrade cleartext HTTP to HTTPS to avoid unencrypted data transport
        final secureUrl = path.startsWith('http://')
            ? path.replaceFirst('http://', 'https://')
            : path;
        final uri = Uri.parse(secureUrl);
        if (!uri.hasScheme || uri.scheme.toLowerCase() != 'https' || (uri.host.isEmpty)) {
          throw const FormatException('Insecure or invalid remote PDF URL');
        }
        final res = await http.get(uri).timeout(const Duration(seconds: 15));
        if (res.statusCode == 200 && res.bodyBytes.length > 200) {
          bytes = res.bodyBytes;
        } else {
          // Fallback if not a direct PDF binary
          await _generatePdfFromText(
            _documentTitle ?? 'Research Paper',
            'Paper Reference: $secureUrl\n\n${_extractedContent ?? "Abstract and research metadata synced from your local library."}',
          );
          if (mounted) setState(() => _isLoading = false);
          return;
        }
      } else {
        final sanitizedPath = SecuritySanitizer.sanitizeFilePath(path);
        final file = File(sanitizedPath);
        if (!await file.exists()) {
          if (_extractedContent != null && _extractedContent!.isNotEmpty) {
            await _generatePdfFromText(_documentTitle ?? 'Academic Paper', _extractedContent!);
          }
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        final fileSize = await file.length();
        if (fileSize > _maxPdfSizeBytes) {
          if (mounted) {
            setState(() => _isLoading = false);
            GlassSnackBar.show(
              context,
              'PDF too large (${(fileSize / (1024 * 1024)).toStringAsFixed(0)} MB). Maximum supported: 75 MB.',
            );
          }
          return;
        }

        if (fileSize > _largePdfWarnBytes && mounted) {
          GlassSnackBar.show(
            context,
            'Large PDF (${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB) — loading may take a moment…',
          );
        }

        setState(() => _loadingProgress = 0.2);
        try {
          bytes = await file.readAsBytes();
        } catch (e) {
          if (mounted) {
            setState(() => _isLoading = false);
            GlassSnackBar.show(context, 'Failed to read PDF: out of memory or file error.');
          }
          return;
        }
      }

      if (!mounted) return;
      setState(() {
        _pdfBytes = bytes;
        _fileSizeBytes = bytes.length;
        _isLoading = false;
        _loadingProgress = 0.5;
      });

      // Run text extraction asynchronously in background isolate with timeout protection
      _startTextExtraction(bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        GlassSnackBar.show(context, 'Error loading PDF: ${e.toString().split(':').first}');
      }
    }
  }

  Future<void> _generatePdfFromText(String title, String content) async {
    try {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                title,
                style: const pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Paragraph(
              text: content,
              style: const pw.TextStyle(fontSize: 11, lineSpacing: 3),
            ),
          ],
        ),
      );
      final bytes = await doc.save();
      setState(() {
        _pdfBytes = bytes;
        _fileSizeBytes = bytes.length;
      });
    } catch (_) {}
  }

  Future<void> _pickAndOpenPdf() async {
    try {
      setState(() => _isLoading = true);
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.files.isEmpty) {
        setState(() => _isLoading = false);
        return;
      }

      final file = result.files.first;
      final fileName = SecuritySanitizer.sanitizeFileName(file.name, fallback: 'Research_Paper.pdf');
      final size = file.size;
      final path = file.path != null ? SecuritySanitizer.sanitizeFilePath(file.path!) : null;

      // Hard cap before any bytes are read
      if (size > _maxPdfSizeBytes) {
        setState(() => _isLoading = false);
        if (mounted) {
          GlassSnackBar.show(
            context,
            'PDF too large (${(size / (1024 * 1024)).toStringAsFixed(0)} MB). Maximum: 75 MB.',
          );
        }
        return;
      }

      if (size > _largePdfWarnBytes && mounted) {
        GlassSnackBar.show(
          context,
          'Large PDF (${(size / (1024 * 1024)).toStringAsFixed(1)} MB) — rendering may take a moment…',
        );
      }

      Uint8List? bytes = file.bytes;
      if (bytes == null && path != null) {
        try {
          final sanitized = SecuritySanitizer.sanitizeFilePath(path);
          bytes = await File(sanitized).readAsBytes();
        } catch (_) {}
      }

      if (bytes == null || bytes.isEmpty) {
        setState(() => _isLoading = false);
        if (mounted) {
          GlassSnackBar.show(context, 'Could not read file bytes.');
        }
        return;
      }

      // Run heavy text extraction in background isolate — keeps UI smooth
      if (!mounted) return;
      setState(() {
        _documentTitle = fileName;
        _pdfBytes = bytes;
        _extractedContent = null;
        _filePath = path;
        _fileSizeBytes = size;
        _isLoading = false;
        _viewMode = 0; // Default to visual canvas
      });

      _startTextExtraction(bytes);
      if (mounted) {
        GlassSnackBar.show(context, 'Opened"$fileName"');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        GlassSnackBar.show(context, 'Error opening PDF: ${e.toString().split(':').first}');
      }
    }
  }


  /// Real PDF text extraction (PDFium text layer) — runs off the UI thread.
  void _startTextExtraction(Uint8List bytes) {
    if (mounted) setState(() => _isExtracting = true);
    unawaited(
      _extractPdfText(bytes)
          .timeout(const Duration(seconds: 90), onTimeout: () => '')
          .then((text) {
        if (!mounted) return;
        setState(() {
          _isExtracting = false;
          if (text.trim().isNotEmpty) _extractedContent = text;
        });
      }).catchError((_) {
        if (mounted) setState(() => _isExtracting = false);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryColor = VelvetColors.periwinkle;
    const accentColor = VelvetColors.coralPeach;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF000000) : const Color(0xFFFAF8F5),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: primaryColor.withValues(alpha: isDark ? 0.35 : 0.2),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          // iOS-style Drag Indicator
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

          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.picture_as_pdf_rounded, color: VelvetColors.periwinkle, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _documentTitle ?? 'PDF Opener & Reader',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(context),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _fileSizeBytes > 0
                            ? '${(_fileSizeBytes / 1024).toStringAsFixed(1)} KB • In-App Document Canvas'
                            : 'Academic Paper & Technical Spec Viewer',
                        style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded, size: 20, color: VelvetColors.mint),
                  tooltip: 'Open in System PDF Viewer ↗',
                  onPressed: () async {
                    if (_pdfBytes != null) {
                      await Printing.sharePdf(
                        bytes: _pdfBytes!,
                        filename: '${(_documentTitle ?? "Research_Paper").replaceAll(" ", "_")}.pdf',
                      );
                    } else {
                      GlassSnackBar.show(context, 'No PDF currently loaded to export.');
                    }
                  },
                ),
                InkWell(
                  onTap: _pickAndOpenPdf,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: VelvetColors.periwinkle.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.45)),
                    ),
                    child: Text(
                      'Open New Doc',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Cupertino Segmented View Mode Picker
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: VelvetColors.surface(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VelvetColors.border(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _viewMode = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: _viewMode == 0
                              ? VelvetColors.cardSurface(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: _viewMode == 0
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.auto_stories_rounded,
                              size: 14,
                              color: _viewMode == 0 ? primaryColor : VelvetColors.textSecondary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Visual PDF Canvas',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: _viewMode == 0 ? FontWeight.bold : FontWeight.w500,
                                color: _viewMode == 0 ? primaryColor : VelvetColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _viewMode = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: _viewMode == 1
                              ? VelvetColors.cardSurface(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: _viewMode == 1
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.text_snippet_rounded,
                              size: 14,
                              color: _viewMode == 1 ? accentColor : VelvetColors.textSecondary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Extracted Text',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: _viewMode == 1 ? FontWeight.bold : FontWeight.w500,
                                color: _viewMode == 1 ? accentColor : VelvetColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          // Main View Content
          Expanded(
            child: _isLoading
                 ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppLottie.loading(size: 150),
                        const SizedBox(height: 16),
                        // Show determinate progress bar for large files
                        if (_loadingProgress > 0.0 && _loadingProgress < 1.0) ...
                          [
                            SizedBox(
                              width: 200,
                              child: LinearProgressIndicator(
                                value: _loadingProgress,
                                backgroundColor: Colors.white12,
                                color: VelvetColors.periwinkle,
                                borderRadius: BorderRadius.circular(4),
                                minHeight: 4,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        const Text('Opening PDF & building visual canvas...'),
                      ],
                    ),
                  )
                : _pdfBytes == null
                    ? _buildEmptyState(context)
                    : _viewMode == 0
                        ? _buildVisualPdfView(context)
                        : _buildExtractedTextView(context),
          ),

          // Bottom Action Bar: 1-Tap Interoperability
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: VelvetColors.cardSurface(context),
              border: Border(top: BorderSide(color: VelvetColors.border(context))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Annotate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: () {
                      Navigator.pop(context);
                      PdfHighlighterSheet.show(
                        context,
                        _documentTitle ?? 'Research Document',
                        _extractedContent,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.auto_stories_rounded, size: 16),
                    label: const Text('Summarize AI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: () {
                      Navigator.pop(context);
                      PdfResearchSummarizerSheet.show(
                        context,
                        _documentTitle ?? 'Research Document',
                        _extractedContent,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  tooltip: 'Copy Text',
                  onPressed: () {
                    if (_extractedContent != null && _extractedContent!.isNotEmpty) {
                      Clipboard.setData(ClipboardData(text: _extractedContent!));
                      GlassSnackBar.show(context, 'Paper text copied to clipboard!');
                    } else {
                      GlassSnackBar.show(context, 'No text extracted to copy.');
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: VelvetColors.periwinkle.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.file_open_rounded, size: 48, color: VelvetColors.periwinkle),
            ),
            const SizedBox(height: 16),
            Text(
              'No PDF Loaded',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: VelvetColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Select any research paper, preprint, or PDF from storage to view visual pages, highlight quotes, and run Mitnick AI extraction.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context), height: 1.4),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: VelvetColors.periwinkle,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: const Text('Pick PDF from Storage', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: _pickAndOpenPdf,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: VelvetColors.coralPeach,
                side: const BorderSide(color: VelvetColors.coralPeach, width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Load Demo Paper: Attention Is All You Need', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
              onPressed: () {
                _generatePdfFromText(
                  'Attention Is All You Need',
                  'Ashish Vaswani, Noam Shazeer, Niki Parmar, Jakob Uszkoreit, Llion Jones, Aidan N. Gomez, Łukasz Kaiser, Illia Polosukhin (2017)\n\nAbstract:\nThe dominant sequence transduction models are based on complex recurrent or convolutional neural networks that include an encoder and a decoder. The best performing models also connect the encoder and decoder through an attention mechanism. We propose a new simple network architecture, the Transformer, based solely on attention mechanisms, dispensing with recurrence and convolutions entirely.\n\nExperiments on two machine translation tasks show these models to be superior in quality while being more parallelizable and requiring significantly less time to train. Our model achieves 28.4 BLEU on the WMT 2014 English-to-German translation task, improving over the existing best results, including ensembles, by over 2 BLEU.\n\nKey Innovations:\n1. Multi-Head Self-Attention layers computing contextual token representations in O(1) sequential steps.\n2. Scaled Dot-Product Attention ensuring numerical stability under high dimensionality.\n3. Sinusoidal Positional Encodings providing deterministic sequence order awareness.\n\nConclusion:\nThe Transformer represents the foundational architecture for modern generative AI and large language models.',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoomControlsRibbon(BuildContext context, String dpiModeLabel) {
    final zoomPercent = (_currentScale * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: VelvetColors.surface(context),
      child: Row(
        children: [
          // Zoom out
          IconButton(
            icon: const Icon(Icons.zoom_out_rounded, size: 20),
            tooltip: 'Zoom Out',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: _zoomOut,
          ),
          const SizedBox(width: 4),
          // Clickable zoom level pill
          InkWell(
            onTap: _resetZoom,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.3)),
              ),
              child: Text(
                '$zoomPercent%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: VelvetColors.periwinkle,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Zoom in
          IconButton(
            icon: const Icon(Icons.zoom_in_rounded, size: 20),
            tooltip: 'Zoom In',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: _zoomIn,
          ),
          // Reset / Fit
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: Size.zero,
            ),
            icon: const Icon(Icons.fit_screen_rounded, size: 14),
            label: const Text('Fit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            onPressed: _resetZoom,
          ),
          const Spacer(),
          // Adaptive DPI Mode badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: VelvetColors.mint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.memory_rounded, size: 12, color: VelvetColors.mint),
                const SizedBox(width: 4),
                Text(
                  dpiModeLabel,
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: VelvetColors.mint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisualPdfView(BuildContext context) {
    if (_pdfBytes == null) return const SizedBox.shrink();

    final screenWidth = MediaQuery.of(context).size.width;
    final double adaptiveDpi;
    final String dpiModeLabel;
    if (_fileSizeBytes > 25 * 1024 * 1024) {
      adaptiveDpi = 92.0; // High-graphic 25MB+ file: save 60% memory to prevent OOM
      dpiModeLabel = 'Eco RAM (92 DPI)';
    } else if (_fileSizeBytes > 10 * 1024 * 1024) {
      adaptiveDpi = 110.0; // Medium-large 10MB+ file: balanced memory
      dpiModeLabel = 'Balanced (110 DPI)';
    } else {
      adaptiveDpi = 135.0; // Standard file: sharpest text
      dpiModeLabel = 'HD (135 DPI)';
    }

    return Column(
      children: [
        _buildZoomControlsRibbon(context, dpiModeLabel),
        Expanded(
          child: GestureDetector(
            onDoubleTapDown: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.75,
              maxScale: 4.5,
              boundaryMargin: const EdgeInsets.symmetric(horizontal: 40, vertical: 80),
              panEnabled: true,
              scaleEnabled: true,
              child: PdfPreview(
                build: (format) async => _pdfBytes!,
                allowPrinting: false,
                allowSharing: false,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
                useActions: false,
                dpi: adaptiveDpi,
                maxPageWidth: screenWidth * 0.95,
                previewPageMargin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                pdfFileName: _documentTitle ?? 'Research_Paper.pdf',
                loadingWidget: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppLottie.loading(size: 150),
                      const SizedBox(height: 12),
                      Text(
                        'Rendering document pages...',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

    Widget _buildHighlightedText(String fullText, String query, BuildContext context) {
    if (query.isEmpty) {
      return SelectableText(
        fullText,
        style: TextStyle(
          fontSize: _fontSize,
          height: 1.55,
          color: VelvetColors.textPrimary(context),
          fontFamily: GoogleFonts.ubuntu().fontFamily,
        ),
      );
    }

    final lowerFull = fullText.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    int start = 0;

    while (true) {
      final index = lowerFull.indexOf(lowerQuery, start);
      if (index == -1) {
        if (start < fullText.length) {
          spans.add(TextSpan(text: fullText.substring(start)));
        }
        break;
      }

      if (index > start) {
        spans.add(TextSpan(text: fullText.substring(start, index)));
      }

      spans.add(TextSpan(
        text: fullText.substring(index, index + query.length),
        style: const TextStyle(
          backgroundColor: Color(0xFFFBBF24),
          color: Color(0xFF1E1B4B),
          fontWeight: FontWeight.bold,
        ),
      ));

      start = index + query.length;
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          fontSize: _fontSize,
          height: 1.55,
          color: VelvetColors.textPrimary(context),
          fontFamily: GoogleFonts.ubuntu().fontFamily,
        ),
        children: spans,
      ),
    );
  }

  Widget _buildExtractedTextView(BuildContext context) {
    if (_isExtracting && (_extractedContent == null || _extractedContent!.isEmpty)) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLottie.loading(size: 150),
            const SizedBox(height: 8),
            Text(
              'Extracting text from document…',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
            ),
          ],
        ),
      );
    }
    final text = _extractedContent ?? '';
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

    return Column(
      children: [
        // Controls Ribbon
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: VelvetColors.surface(context),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: VelvetColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(fontSize: 12, color: VelvetColors.textPrimary(context)),
                    decoration: InputDecoration(
                      hintText: 'Search inside paper...',
                      hintStyle: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context)),
                      prefixIcon: const Icon(Icons.search_rounded, size: 16),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 14),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                icon: const Icon(Icons.text_decrease_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  if (_fontSize > 11) setState(() => _fontSize -= 1.5);
                },
              ),
              IconButton(
                icon: const Icon(Icons.text_increase_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  if (_fontSize < 24) setState(() => _fontSize += 1.5);
                },
              ),
            ],
          ),
        ),

        // Text Scroll View with Draggable Scrollbar & Search Highlight
        Expanded(
          child: Scrollbar(
            controller: _textScrollController,
            thumbVisibility: true,
            interactive: true,
            thickness: 6,
            radius: const Radius.circular(8),
            child: SingleChildScrollView(
              controller: _textScrollController,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: VelvetColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: VelvetColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.analytics_rounded, size: 14, color: VelvetColors.coralPeach),
                        const SizedBox(width: 6),
                        Text(
                          '$words words extracted • Stream Decoded',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: VelvetColors.textSecondary(context)),
                        ),
                        if (_searchQuery.isNotEmpty) ...[
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBBF24).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFBBF24)),
                            ),
                            child: Text(
                              '${RegExp(RegExp.escape(_searchQuery), caseSensitive: false).allMatches(text).length} matches',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFF59E0B)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (words < 40) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VelvetColors.coralPeach.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 16, color: VelvetColors.coralPeach),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Diagram-heavy or scanned PDF detected. Switch to "Visual PDF" tab above to pinch-to-zoom high-res charts and formulas.',
                              style: TextStyle(fontSize: 11, color: VelvetColors.textPrimary(context), height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buildHighlightedText(text, _searchQuery, context),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Primary extractor: PDFium text layer (handles embedded fonts / CMaps).
Future<String> _extractTextWithPdfium(Uint8List bytes) async {
  pdfrx.PdfDocument? doc;
  try {
    await pdfrx.pdfrxFlutterInitialize();
    doc = await pdfrx.PdfDocument.openData(bytes);
    final buf = StringBuffer();
    final pageCount = math.min(doc.pages.length, 400);
    for (var i = 0; i < pageCount; i++) {
      final pageText = await doc.pages[i].loadText();
      final s = pageText?.fullText.trim() ?? '';
      if (s.isEmpty) continue;
      if (buf.isNotEmpty) buf.write('\n\n');
      buf.write('— Page ${i + 1} —\n');
      buf.write(s);
      if (buf.length > 3000000) break; // keep memory bounded
    }
    return buf.toString();
  } catch (_) {
    return '';
  } finally {
    await doc?.dispose();
  }
}

Future<String> _extractPdfText(Uint8List bytes) async {
  final primary = await _extractTextWithPdfium(bytes);
  if (primary.trim().length > 20) return primary;
  return compute(_extractCleanTextFromPdfIsolate, bytes);
}

/// High-speed, isolate-safe PDF text extractor supporting both Tj and TJ arrays,
/// hex character decoding, and stream decompression with zero UI stalls.
String _extractCleanTextFromPdfIsolate(Uint8List bytes) {
  try {
    final textPieces = <String>[];
    final streamHeader = [115, 116, 114, 101, 97, 109]; // 'stream'
    final endStreamHeader = [101, 110, 100, 115, 116, 114, 101, 97, 109]; // 'endstream'

    int startIdx = 0;
    const maxStreamBytes = 512 * 1024;
    int streamsScanned = 0;

    bool isPrintableCleanText(String s) {
      if (s.trim().isEmpty) return false;
      int printableCount = 0;
      for (int i = 0; i < s.length; i++) {
        final code = s.codeUnitAt(i);
        if ((code >= 32 && code <= 126) || code == 10 || code == 13 || code == 9 || (code >= 160 && code <= 383)) {
          printableCount++;
        }
      }
      return (printableCount / s.length) >= 0.88;
    }

    String decodeHexPdfString(String hex) {
      final cleanHex = hex.replaceAll(RegExp(r'\s+'), '');
      if (cleanHex.length % 2 != 0) return '';
      final out = StringBuffer();
      bool isUtf16 = false;
      if (cleanHex.length >= 4) {
        if (cleanHex.startsWith('feff') || cleanHex.startsWith('FEFF')) {
          isUtf16 = true;
        } else if (cleanHex.length >= 8 && cleanHex[0] == '0' && cleanHex[1] == '0') {
          isUtf16 = true;
        }
      }
      if (isUtf16) {
        for (int i = 0; i + 3 < cleanHex.length; i += 4) {
          final code = int.tryParse(cleanHex.substring(i, i + 4), radix: 16);
          if (code != null && code >= 32 && code < 65534) {
            out.writeCharCode(code);
          }
        }
      } else {
        for (int i = 0; i + 1 < cleanHex.length; i += 2) {
          final code = int.tryParse(cleanHex.substring(i, i + 2), radix: 16);
          if (code != null && code >= 32 && code <= 126) {
            out.writeCharCode(code);
          }
        }
      }
      return out.toString();
    }

    while (startIdx < bytes.length && streamsScanned < 150) {
      streamsScanned++;
      int sPos = -1;
      final limit = math.min(startIdx + 200000, bytes.length - streamHeader.length);
      for (int i = startIdx; i <= limit; i++) {
        if (bytes[i] == 115 &&
            bytes[i + 1] == 116 &&
            bytes[i + 2] == 114 &&
            bytes[i + 3] == 101 &&
            bytes[i + 4] == 97 &&
            bytes[i + 5] == 109) {
          sPos = i;
          break;
        }
      }
      if (sPos == -1) break;

      int ePos = -1;
      final endLimit = math.min(sPos + maxStreamBytes, bytes.length - endStreamHeader.length);
      for (int i = sPos + streamHeader.length; i <= endLimit; i++) {
        if (bytes[i] == 101 &&
            bytes[i + 1] == 110 &&
            bytes[i + 2] == 100 &&
            bytes[i + 3] == 115 &&
            bytes[i + 4] == 116 &&
            bytes[i + 5] == 114 &&
            bytes[i + 6] == 101 &&
            bytes[i + 7] == 97 &&
            bytes[i + 8] == 109) {
          ePos = i;
          break;
        }
      }
      if (ePos == -1) {
        startIdx = sPos + streamHeader.length + 20;
        continue;
      }

      int streamDataStart = sPos + streamHeader.length;
      while (streamDataStart < ePos &&
          (bytes[streamDataStart] == 10 || bytes[streamDataStart] == 13)) {
        streamDataStart++;
      }
      int streamDataEnd = ePos;
      while (streamDataEnd > streamDataStart &&
          (bytes[streamDataEnd - 1] == 10 || bytes[streamDataEnd - 1] == 13)) {
        streamDataEnd--;
      }

      final streamLength = streamDataEnd - streamDataStart;
      if (streamLength > 10 && streamLength < maxStreamBytes) {
        final streamBytes = bytes.sublist(streamDataStart, streamDataEnd);
        List<int>? decompressed;
        try {
          decompressed = zlib.decode(streamBytes);
        } catch (_) {
          try {
            decompressed = zlib.decoder.convert(streamBytes);
          } catch (_) {
            try {
              decompressed = gzip.decode(streamBytes);
            } catch (_) {
              decompressed = null;
            }
          }
        }

        // Only parse if decompressed or if uncompressed plain ASCII stream
        final String rawText;
        if (decompressed != null) {
          rawText = latin1.decode(decompressed);
        } else {
          final isAscii = streamBytes.take(64).every((b) => (b >= 9 && b <= 126));
          if (isAscii) {
            rawText = latin1.decode(streamBytes);
          } else {
            // Binary data (images, fonts, encrypted) — skip to prevent gibberish
            startIdx = ePos + endStreamHeader.length;
            continue;
          }
        }

        final buf = StringBuffer();

        // 1. Scan for TJ array chunks: [(first) 10 (second)] TJ
        final tjArrayRx = RegExp(r'\[(.*?)\]\s*TJ', dotAll: true);
        for (final m in tjArrayRx.allMatches(rawText)) {
          final inner = m.group(1) ?? '';
          final subStrRx = RegExp(r'\(((?:\\\(|\\\)|[^\)])*)\)|<([0-9a-fA-F]+)>');
          for (final sub in subStrRx.allMatches(inner)) {
            final literal = sub.group(1);
            final hex = sub.group(2);
            if (literal != null && literal.isNotEmpty) {
              final cleaned = literal
                  .replaceAll(r'\(', '(')
                  .replaceAll(r'\)', ')')
                  .replaceAll(r'\\', r'\');
              if (isPrintableCleanText(cleaned)) {
                buf.write(cleaned);
              }
            } else if (hex != null && hex.isNotEmpty) {
              final dec = decodeHexPdfString(hex);
              if (isPrintableCleanText(dec)) {
                buf.write(dec);
              }
            }
          }
          buf.write(' ');
        }

        // 2. Scan for individual Tj text commands: (text) Tj
        final singleTjRx = RegExp(r'\(((?:\\\(|\\\)|[^\)])*)\)\s*T[jJ]');
        for (final m in singleTjRx.allMatches(rawText)) {
          final raw = m.group(1);
          if (raw != null && raw.isNotEmpty) {
            final decoded = raw
                .replaceAll(r'\n', '\n')
                .replaceAll(r'\r', '\r')
                .replaceAll(r'\t', '\t')
                .replaceAll(r'\(', '(')
                .replaceAll(r'\)', ')')
                .replaceAll(r'\\', r'\');
            if (isPrintableCleanText(decoded)) {
              buf.write('$decoded ');
            }
          }
        }

        // 3. Scan for hex Tj commands: <hex> Tj
        final hexTjRx = RegExp(r'<([0-9a-fA-F]+)>\s*T[jJ]');
        for (final m in hexTjRx.allMatches(rawText)) {
          final hex = m.group(1);
          if (hex != null && hex.isNotEmpty) {
            final decoded = decodeHexPdfString(hex);
            if (decoded.isNotEmpty && isPrintableCleanText(decoded)) {
              buf.write('$decoded ');
            }
          }
        }

        final piece = buf.toString().replaceAll(RegExp(r'\s{2,}'), ' ').trim();
        if (piece.length > 5 && isPrintableCleanText(piece)) {
          textPieces.add(piece);
        }
      }

      startIdx = ePos + endStreamHeader.length;
    }

    if (textPieces.isNotEmpty) {
      final joined = textPieces.join('\n\n').trim();
      if (joined.length > 20) return joined;
    }

    // Safe fallback window without decoding huge buffers
    final fallbackBuf = StringBuffer();
    final fallbackLimit = math.min(bytes.length, 1024 * 1024);
    final safeBytes = bytes.sublist(0, fallbackLimit);
    final latinAll = latin1.decode(safeBytes);
    final fallbackRx = RegExp(r'BT[\s\S]*?ET');
    for (final block in fallbackRx.allMatches(latinAll)) {
      final matchText = block.group(0) ?? '';
      final strRx = RegExp(r'\(((?:\\\(|\\\)|[^\)])*)\)');
      for (final s in strRx.allMatches(matchText)) {
        final t = s.group(1);
        if (t != null && t.length > 2) {
          final cleaned = t.replaceAll(r'\(', '(').replaceAll(r'\)', ')');
          if (isPrintableCleanText(cleaned)) {
            fallbackBuf.write('$cleaned ');
          }
        }
      }
    }
    final fallbackResult = fallbackBuf.toString().trim();
    if (fallbackResult.length > 20 && isPrintableCleanText(fallbackResult)) {
      return fallbackResult;
    }
  } catch (_) {}
  return '';
}
