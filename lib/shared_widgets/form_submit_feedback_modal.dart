import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/velvet_colors.dart';
import '../core/haptics/haptic_service.dart';
import '../core/feedback/feedback_service.dart';
import '../core/profile/user_profile_provider.dart';
import 'glass_snackbar.dart';

class FormSubmitFeedbackModal extends ConsumerStatefulWidget {
  final FeedbackCategory initialCategory;
  final String? prefilledMessage;

  const FormSubmitFeedbackModal({
    super.key,
    this.initialCategory = FeedbackCategory.bugReport,
    this.prefilledMessage,
  });

  static Future<void> show(
    BuildContext context, {
    FeedbackCategory category = FeedbackCategory.bugReport,
    String? prefilledMessage,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FormSubmitFeedbackModal(
        initialCategory: category,
        prefilledMessage: prefilledMessage,
      ),
    );
  }

  @override
  ConsumerState<FormSubmitFeedbackModal> createState() => _FormSubmitFeedbackModalState();
}

class _FormSubmitFeedbackModalState extends ConsumerState<FormSubmitFeedbackModal> {
  late FeedbackCategory _selectedCategory;
  final TextEditingController _messageCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  bool _isSubmitting = false;
  int _remainingQuota = 2;
  bool _isLoadingQuota = true;

  final List<String> _quickChips = const [
    'Screen Overflow / Cutoff Text',
    'Feature Idea: Export to Obsidian',
    'Sync / Backup Question',
    'Love the dark mode & privacy!',
    'Keyboard overlap on bottom sheet',
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    if (widget.prefilledMessage != null) {
      _messageCtrl.text = widget.prefilledMessage!;
    }
    _initUserDataAndQuota();
  }

  Future<void> _initUserDataAndQuota() async {
    final feedbackService = ref.read(feedbackServiceProvider);
    final quota = await feedbackService.getRemainingSubmissionsToday();
    final autoEmail = await feedbackService.getAutoFilledUserEmail();

    if (mounted) {
      setState(() {
        _remainingQuota = quota;
        _isLoadingQuota = false;
        if (autoEmail != null && autoEmail.isNotEmpty && _emailCtrl.text.isEmpty) {
          _emailCtrl.text = autoEmail;
        }
      });
    }
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _onQuickChipTapped(String chipText) {
    HapticFeedback.selectionClick();
    final current = _messageCtrl.text.trim();
    if (current.isEmpty) {
      _messageCtrl.text = chipText;
    } else if (!current.contains(chipText)) {
      if ((current.length + chipText.length + 2) <= kMaxFeedbackMessageChars) {
        _messageCtrl.text = '$current. $chipText';
      }
    }
    setState(() {});
  }

  Future<void> _submit() async {
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) {
      GlassSnackBar.show(context, 'Please enter a message before sending.');
      return;
    }

    if (_remainingQuota <= 0) {
      GlassSnackBar.show(context, 'Daily device quota reached (2/2 sent today). Please try again tomorrow!');
      return;
    }

    setState(() => _isSubmitting = true);
    final mediaQuery = MediaQuery.of(context);
    final screenRes = '${mediaQuery.size.width.toInt()}x${mediaQuery.size.height.toInt()} @ ${mediaQuery.devicePixelRatio}x';
    final userProfile = ref.read(userProfileProvider);
    final feedbackService = ref.read(feedbackServiceProvider);

    setState(() => _isSubmitting = true);
    await ref.read(hapticServiceProvider).lightTap();
    if (!mounted) return;

    final result = await feedbackService.submitFeedback(
      category: _selectedCategory,
      rawMessage: text,
      contactEmail: _emailCtrl.text.trim(),
      userName: userProfile.displayName,
      screenResolution: screenRes,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      Navigator.pop(context);
      GlassSnackBar.show(
        context,
        'Feedback Sent Successfully! Check Gmail inbox (or Spam/Promotions) at pariyojanaofficial2026@gmail.com',
        icon: Icons.mark_email_read_rounded,
      );
    } else {
      GlassSnackBar.show(context, ' ${result.message}');
      setState(() {
        _remainingQuota = result.remainingToday;
      });
    }
  }

  Future<void> _launchEmailClient() async {
    final text = _messageCtrl.text.trim();
    final subject = Uri.encodeComponent('[Pariyojana Feedback] ${_selectedCategory.label}');
    final body = Uri.encodeComponent(
      '${text.isEmpty ? "(Write your feedback here)" : text}\n\n---\nCategory: ${_selectedCategory.label}\nSent from Pariyojana Mobile App to pariyojanaofficial2026@gmail.com',
    );
    final uri = Uri.parse('mailto:$kOfficialFeedbackEmail?subject=$subject&body=$body');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (_) {
      if (mounted) {
        GlassSnackBar.show(context, 'Could not open email app. Target: $kOfficialFeedbackEmail');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final charCount = _messageCtrl.text.length;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: VelvetColors.coralPeach.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.2),
            blurRadius: 32,
            offset: const Offset(0, -6),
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
                // Drag handle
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

                // Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.mark_email_unread_rounded,
                              color: VelvetColors.coralPeach,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Send Feedback & Report Bug',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: VelvetColors.textPrimary(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Direct to pariyojanaofficial2026@gmail.com',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: VelvetColors.textSecondary(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                const SizedBox(height: 14),

                // Rate limit quota indicator
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _remainingQuota > 0
                        ? VelvetColors.mint.withValues(alpha: 0.12)
                        : Colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _remainingQuota > 0
                          ? VelvetColors.mint.withValues(alpha: 0.4)
                          : Colors.red.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _remainingQuota > 0 ? Icons.speed_rounded : Icons.block_rounded,
                        size: 16,
                        color: _remainingQuota > 0 ? VelvetColors.mint : Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isLoadingQuota
                              ? 'Checking device quota...'
                              : (_remainingQuota > 0
                                  ? 'Device Quota: $_remainingQuota of $kMaxDeviceSubmissionsPer24h submissions remaining today'
                                  : 'Device Limit Reached: 2 of 2 used today. Available again tomorrow.'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _remainingQuota > 0
                                ? VelvetColors.mint
                                : (isDark ? Colors.redAccent : Colors.red.shade800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Category Selector
                Text(
                  'Select Category',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: VelvetColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: FeedbackCategory.values.map((cat) {
                    final isSelected = _selectedCategory == cat;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategory = cat);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? VelvetColors.coralPeach
                              : VelvetColors.cardSurface(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? VelvetColors.coralPeach
                                : VelvetColors.border(context),
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          cat.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? Colors.white : VelvetColors.textPrimary(context),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Quick Chips
                Text(
                  'Quick-fill topic (1-tap):',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: VelvetColors.textSecondary(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: _quickChips.map((chip) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          backgroundColor: VelvetColors.cardSurface(context),
                          side: BorderSide(color: VelvetColors.border(context)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          label: Text(
                            chip,
                            style: TextStyle(fontSize: 11, color: VelvetColors.textPrimary(context)),
                          ),
                          onPressed: () => _onQuickChipTapped(chip),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),

                // Message Text Field
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Your Message',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      '$charCount / $kMaxFeedbackMessageChars',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: charCount >= kMaxFeedbackMessageChars
                            ? Colors.red
                            : VelvetColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: VelvetColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: charCount >= kMaxFeedbackMessageChars
                          ? Colors.red.withValues(alpha: 0.6)
                          : VelvetColors.border(context),
                    ),
                  ),
                  child: TextField(
                    controller: _messageCtrl,
                    maxLines: 4,
                    maxLength: kMaxFeedbackMessageChars,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize: 13,
                      color: VelvetColors.textPrimary(context),
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Describe the bug, layout overflow, or feature idea in detail...',
                      hintStyle: TextStyle(
                        fontSize: 12.5,
                        color: VelvetColors.textSecondary(context).withValues(alpha: 0.7),
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Optional Contact Email
                Text(
                  'Your Email (auto-filled if signed in with Google)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: VelvetColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: VelvetColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(fontSize: 12.5, color: VelvetColors.textPrimary(context)),
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.alternate_email_rounded, size: 16, color: VelvetColors.iconColor(context)),
                      hintText: 'user@gmail.com (optional)',
                      hintStyle: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Privacy disclaimer & zero-knowledge guarantee
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: VelvetColors.surface(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.security_rounded, size: 16, color: VelvetColors.mint),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Zero-Knowledge Safe: Database keys, passwords, and private notes are never sent.',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: VelvetColors.textSecondary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Submit Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _remainingQuota > 0
                        ? VelvetColors.coralPeach
                        : Colors.grey.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  onPressed: (_isSubmitting || _remainingQuota <= 0) ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.send_rounded, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              _remainingQuota > 0 ? 'Send via In-App Form' : 'Daily Limit Reached (2/2)',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 10),

                // Direct email client fallback (100% guarantee)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: VelvetColors.coralPeach,
                    side: BorderSide(
                      color: VelvetColors.coralPeach.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.outgoing_mail, size: 16),
                  label: const Text(
                    'Direct Send via Gmail / Email App',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  onPressed: _launchEmailClient,
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
