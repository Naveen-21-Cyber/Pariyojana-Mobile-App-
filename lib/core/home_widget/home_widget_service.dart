import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:logger/logger.dart';
import '../database/database.dart';

/// Signals that a widget Quick Capture event was requested by the user.
/// NavigationShell and Router listen to this to instantly open the Quick Thought Capture Sheet.
final pendingQuickCaptureProvider = StateProvider<bool>((ref) => false);

/// Service that pushes live stats to Android home screen widgets.
/// Call [updateWidget] or [syncWithDatabase] whenever data changes.
///
/// Data flow:
///   Flutter → HomeWidget.saveWidgetData → SharedPreferences →
///   PariyojanaWidget.kt / PariyojanaWidgetStrip.kt reads on next update cycle.
class HomeWidgetService {
  static final _log = Logger();
  static const _appGroupId = 'com.navii.pariyojana';
  static StreamSubscription<Uri?>? _widgetClickSub;

  static Future<void> init() async {
    try {
      await HomeWidget.setAppGroupId(_appGroupId);
    } catch (e) {
      _log.w('[HomeWidgetService] init failed: $e');
    }
  }

  /// Listen for widget taps from Android Home Screen (both cold launch and warm broadcast).
  static void listenForWidgetClicks(WidgetRef ref) {
    try {
      HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
        if (uri != null && uri.toString().contains('quickcapture')) {
          _log.i('[HomeWidgetService] cold-start launched from widget: $uri');
          ref.read(pendingQuickCaptureProvider.notifier).state = true;
        }
      }).catchError((e) {
        _log.w('[HomeWidgetService] initiallyLaunchedFromHomeWidget error: $e');
      });

      _widgetClickSub?.cancel();
      _widgetClickSub = HomeWidget.widgetClicked.listen((uri) {
        if (uri != null && uri.toString().contains('quickcapture')) {
          _log.i('[HomeWidgetService] widgetClicked event received: $uri');
          ref.read(pendingQuickCaptureProvider.notifier).state = true;
        }
      }, onError: (e) {
        _log.w('[HomeWidgetService] widgetClicked stream error: $e');
      });
    } catch (e) {
      _log.w('[HomeWidgetService] listenForWidgetClicks failed: $e');
    }
  }

  /// Push current counts to all registered home screen widgets.
  /// [ideaCount]    — total ideas in vault
  /// [projectCount] — active (non-completed) projects
  /// [paperCount]   — total research papers
  /// [jobCount]     — total job applications
  static Future<void> updateWidget({
    required int ideaCount,
    required int projectCount,
    int paperCount = 0,
    int jobCount = 0,
  }) async {
    try {
      // Write all stat keys (primary + alias variants for backward compat)
      await Future.wait([
        HomeWidget.saveWidgetData<int>('pariyojana_idea_count',    ideaCount),
        HomeWidget.saveWidgetData<int>('pariyojana_ideas_count',   ideaCount),
        HomeWidget.saveWidgetData<String>('pariyojana_idea_count_str', ideaCount.toString()),
        HomeWidget.saveWidgetData<int>('pariyojana_project_count',    projectCount),
        HomeWidget.saveWidgetData<int>('pariyojana_projects_count',   projectCount),
        HomeWidget.saveWidgetData<String>('pariyojana_project_count_str', projectCount.toString()),
        HomeWidget.saveWidgetData<int>('pariyojana_paper_count',    paperCount),
        HomeWidget.saveWidgetData<int>('pariyojana_papers_count',   paperCount),
        HomeWidget.saveWidgetData<int>('pariyojana_job_count',      jobCount),
        HomeWidget.saveWidgetData<int>('pariyojana_jobs_count',     jobCount),
      ]);

      // Trigger broadcast to both widget providers
      await Future.wait([
        HomeWidget.updateWidget(
          name: 'PariyojanaWidget',
          androidName: 'PariyojanaWidget',
          qualifiedAndroidName: 'com.navii.pariyojana.PariyojanaWidget',
        ),
        HomeWidget.updateWidget(
          name: 'PariyojanaWidgetStrip',
          androidName: 'PariyojanaWidgetStrip',
          qualifiedAndroidName: 'com.navii.pariyojana.PariyojanaWidgetStrip',
        ),
      ]);
    } catch (e) {
      _log.w('[HomeWidgetService] Widget update failed: $e');
    }
  }

  /// Automatically sync all widgets with live database counts.
  static Future<void> syncWithDatabase(VelvetDatabase db) async {
    try {
      // Exclude sovereign ideas from public home screen widget counts to prevent side-channel leakage
      final ideas    = await (db.select(db.ideas)..where((t) => t.isSovereign.equals(false))).get();
      final projects = await db.select(db.projects).get();
      final papers   = await db.select(db.researchPapers).get();
      final jobs     = await db.select(db.jobApplications).get();

      final activeProjects = projects
          .where((p) =>
              p.status.toLowerCase() != 'done' &&
              !p.status.toLowerCase().contains('deployed'))
          .length;

      await updateWidget(
        ideaCount:    ideas.length,
        projectCount: activeProjects,
        paperCount:   papers.length,
        jobCount:     jobs.length,
      );
    } catch (e) {
      _log.w('[HomeWidgetService] syncWithDatabase failed: $e');
    }
  }
}
