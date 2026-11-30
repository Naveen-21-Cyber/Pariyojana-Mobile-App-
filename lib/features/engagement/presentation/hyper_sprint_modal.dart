import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/velvet_colors.dart';

Future<void> showHyperSprint(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => const _HyperSprintSheet(),
  );
}

class _HyperSprintSheet extends StatefulWidget {
  const _HyperSprintSheet();

  @override
  State<_HyperSprintSheet> createState() => _HyperSprintSheetState();
}

class _HyperSprintSheetState extends State<_HyperSprintSheet> {
  static const int _totalSeconds = 5 * 60;
  int _remaining = _totalSeconds;
  bool _running = false;
  int _sprintsToday = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    final lastIso = prefs.getString('sprint_last_date');
    final today = DateTime.now();
    int count = prefs.getInt('sprint_count_today') ?? 0;
    if (lastIso != null) {
      final parsed = DateTime.tryParse(lastIso);
      if (parsed == null ||
          parsed.year != today.year ||
          parsed.month != today.month ||
          parsed.day != today.day) {
        count = 0;
      }
    }
    if (mounted) setState(() => _sprintsToday = count);
  }

  Future<void> _recordSprint() async {
    final prefs = await SharedPreferences.getInstance();
    final next = _sprintsToday + 1;
    await prefs.setInt('sprint_count_today', next);
    await prefs.setString('sprint_last_date', DateTime.now().toIso8601String());
    if (mounted) setState(() => _sprintsToday = next);
  }

  void _toggle() {
    HapticFeedback.lightImpact();
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remaining <= 1) {
        t.cancel();
        setState(() {
          _remaining = 0;
          _running = false;
        });
        HapticFeedback.heavyImpact();
        _recordSprint();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _remaining = _totalSeconds;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_remaining % 60).toString().padLeft(2, '0');
    final progress = 1.0 - (_remaining / _totalSeconds);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: VelvetColors.border(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: VelvetColors.border(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.timer_outlined,
                  color: Color(0xFF8B5CF6), size: 22),
              const SizedBox(width: 8),
              Text(
                '5-Minute Hyper-Sprint',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: VelvetColors.textPrimary(context),
                ),
              ),
              const Spacer(),
              Text(
                '$_sprintsToday / 3 today',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: VelvetColors.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w900,
              color: VelvetColors.textPrimary(context),
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: VelvetColors.border(context),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF8B5CF6)),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Reset'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
                onPressed: _toggle,
                icon: Icon(
                    _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 18),
                label: Text(_running ? 'Pause' : 'Start Sprint'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
