import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drift/drift.dart' as drift;
import '../database/database.dart';
import '../haptics/haptic_service.dart';

const _kDemoWorkspaceActiveKey = 'pariyojana_demo_workspace_active';
const _kDemoProjectIdsKey = 'pariyojana_demo_project_ids';
const _kDemoPaperIdsKey = 'pariyojana_demo_paper_ids';
const _kDemoJobIdsKey = 'pariyojana_demo_job_ids';
const _kDemoIdeaIdsKey = 'pariyojana_demo_idea_ids';

final demoWorkspaceActiveProvider = StateProvider<bool>((ref) => false);

final demoWorkspaceServiceProvider = Provider<DemoWorkspaceService>((ref) {
  final db = ref.watch(requiredDatabaseProvider);
  final haptics = ref.watch(hapticServiceProvider);
  return DemoWorkspaceService(db, haptics, ref);
});

class DemoWorkspaceService {
  final VelvetDatabase _db;
  final HapticService _haptics;
  final Ref _ref;

  DemoWorkspaceService(this._db, this._haptics, this._ref);

  Future<bool> checkIsActive() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final active = prefs.getBool(_kDemoWorkspaceActiveKey) ?? false;
      _ref.read(demoWorkspaceActiveProvider.notifier).state = active;
      return active;
    } catch (_) {
      return false;
    }
  }

  /// Seeds realistic, high-fidelity sample data across Projects, Research, Jobs, and Ideas.
  Future<int> seedSampleWorkspace() async {
    final prefs = await SharedPreferences.getInstance();

    final projectIds = <int>[];
    final paperIds = <int>[];
    final jobIds = <int>[];
    final ideaIds = <int>[];

    // 1. Projects
    final proj1 = await _db.into(_db.projects).insert(
      ProjectsCompanion.insert(
        name: 'OmniVision Sentinel',
        status: 'IN_PROGRESS',
        priority: 'High',
        description: const drift.Value(
          'Autonomous zero-trust threat detector and ambient acoustic telemetry engine with real-time spectrogram classification.',
        ),
        techStack: const drift.Value('Flutter, Python FastAPI, OpenCV, SQLCipher, SQLite'),
        tags: const drift.Value('Security, AI, Computer Vision'),
        deadline: drift.Value(DateTime.now().add(const Duration(days: 28))),
        repoUrl: const drift.Value('https://github.com/pariyojana/omnivision-sentinel'),
        notes: const drift.Value(
          'Sprint 3: Spectrogram noise gate tuning and RASP JNI hook hardening complete. Next: battery benchmark.',
        ),
      ),
    );
    projectIds.add(proj1);

    final proj2 = await _db.into(_db.projects).insert(
      ProjectsCompanion.insert(
        name: 'Hyperledger Sovereign PQC',
        status: 'DONE',
        priority: 'Critical',
        description: const drift.Value(
          'Post-Quantum Lattice Cryptography hybrid key wrapping module supporting ML-KEM and Dilithium signatures.',
        ),
        techStack: const drift.Value('Rust, Dart FFI, Kyber-1024, Dilithium-5, Linux'),
        tags: const drift.Value('PQC, Cryptography, Core'),
        deadline: drift.Value(DateTime.now().subtract(const Duration(days: 7))),
        repoUrl: const drift.Value('https://github.com/pariyojana/pqc-lattice-engine'),
        notes: const drift.Value(
          'Verified zero-leakage memory wipe on process death. Benchmarked on Arm64 at 1.4ms key encapsulation.',
        ),
      ),
    );
    projectIds.add(proj2);

    // 2. Research Papers
    final paper1 = await _db.into(_db.researchPapers).insert(
      ResearchPapersCompanion.insert(
        title: 'Empirical Latency of Kyber-1024 Key Encapsulation in Mobile Android RASP',
        abstractId: const drift.Value('arXiv:2403.11204'),
        status: 'Published',
        coAuthors: const drift.Value('Dr. E. Vance, A. Turing, P. Zimmermann'),
        paperLink: const drift.Value('https://arxiv.org/abs/2403.11204'),
        citationCount: const drift.Value(42),
        targetVenue: const drift.Value('IEEE Security & Privacy'),
        keywords: const drift.Value('PQC, Kyber, RASP, Mobile Cryptography, Lattice'),
        projectId: drift.Value(proj2),
      ),
    );
    paperIds.add(paper1);

    final paper2 = await _db.into(_db.researchPapers).insert(
      ResearchPapersCompanion.insert(
        title: 'Optimizing Multi-Agent RAG Latency with Selective Attention Pruning',
        abstractId: const drift.Value('SSRN:4819203'),
        status: 'Under Review',
        coAuthors: const drift.Value('N. Cyber, K. Shannon'),
        paperLink: const drift.Value('https://ssrn.com/abstract=4819203'),
        citationCount: const drift.Value(19),
        targetVenue: const drift.Value('ACM SIGKDD'),
        keywords: const drift.Value('RAG, Multi-Agent, Attention, LLM, Inference Optimization'),
        projectId: drift.Value(proj1),
      ),
    );
    paperIds.add(paper2);

    // 3. Job Applications
    final job1 = await _db.into(_db.jobApplications).insert(
      JobApplicationsCompanion.insert(
        company: 'Google',
        role: 'Staff Mobile Architect',
        status: 'Interview',
        salaryTarget: const drift.Value('₹48,00,000 (48 LPA)'),
        outreachChannel: const drift.Value('Referral'),
        jdSnapshot: const drift.Value(
          'Design next-gen sovereign Android applications with extreme UI responsiveness, offline-first SQLCipher, and high-DPR render engines.',
        ),
        contactPerson: const drift.Value('Sarah Lin (Tech Lead, Android System UI)'),
        jobUrl: const drift.Value('https://careers.google.com/jobs/results'),
        projectId: drift.Value(proj1),
        followUpDate: drift.Value(DateTime.now().add(const Duration(days: 3))),
      ),
    );
    jobIds.add(job1);

    final job2 = await _db.into(_db.jobApplications).insert(
      JobApplicationsCompanion.insert(
        company: 'Stripe',
        role: 'Principal Systems & Cryptography Engineer',
        status: 'Offer',
        salaryTarget: const drift.Value('₹62,00,000 (62 LPA)'),
        outreachChannel: const drift.Value('LinkedIn DM'),
        jdSnapshot: const drift.Value(
          'Scale zero-knowledge tokenization systems and hardware enclave key wrapping for global cross-border payments infrastructure.',
        ),
        contactPerson: const drift.Value('Marcus Vance (VP Engineering)'),
        jobUrl: const drift.Value('https://stripe.com/jobs'),
        projectId: drift.Value(proj2),
      ),
    );
    jobIds.add(job2);

    // 4. Ideas
    final idea1 = await _db.into(_db.ideas).insert(
      IdeasCompanion.insert(
        content: 'Real-time acoustic side-channel attack detector for mobile keyboards using FFT bandpass filters.',
        category: 'Security',
      ),
    );
    ideaIds.add(idea1);

    final idea2 = await _db.into(_db.ideas).insert(
      IdeasCompanion.insert(
        content: 'Zero-knowledge proof biometric recovery shard using Shamir Secret Sharing across local Bluetooth peers.',
        category: 'Cryptography',
      ),
    );
    ideaIds.add(idea2);

    final idea3 = await _db.into(_db.ideas).insert(
      IdeasCompanion.insert(
        content: 'Distributed offline mesh sync for Pariyojana vaults using BLE and WiFi Direct without internet servers.',
        category: 'Architecture',
      ),
    );
    ideaIds.add(idea3);

    // Persist demo IDs
    await prefs.setString(_kDemoProjectIdsKey, jsonEncode(projectIds));
    await prefs.setString(_kDemoPaperIdsKey, jsonEncode(paperIds));
    await prefs.setString(_kDemoJobIdsKey, jsonEncode(jobIds));
    await prefs.setString(_kDemoIdeaIdsKey, jsonEncode(ideaIds));
    await prefs.setBool(_kDemoWorkspaceActiveKey, true);

    _ref.read(demoWorkspaceActiveProvider.notifier).state = true;
    await _haptics.successPattern();
    return projectIds.length + paperIds.length + jobIds.length + ideaIds.length;
  }

  /// Removes all seeded demo items from the database.
  Future<int> clearSampleWorkspace() async {
    final prefs = await SharedPreferences.getInstance();

    final projectIds = _getIntList(prefs.getString(_kDemoProjectIdsKey));
    final paperIds = _getIntList(prefs.getString(_kDemoPaperIdsKey));
    final jobIds = _getIntList(prefs.getString(_kDemoJobIdsKey));
    final ideaIds = _getIntList(prefs.getString(_kDemoIdeaIdsKey));
    final total = projectIds.length + paperIds.length + jobIds.length + ideaIds.length;

    if (projectIds.isNotEmpty) {
      await (_db.delete(_db.projects)..where((t) => t.id.isIn(projectIds))).go();
    }
    if (paperIds.isNotEmpty) {
      await (_db.delete(_db.researchPapers)..where((t) => t.id.isIn(paperIds))).go();
    }
    if (jobIds.isNotEmpty) {
      await (_db.delete(_db.jobApplications)..where((t) => t.id.isIn(jobIds))).go();
    }
    if (ideaIds.isNotEmpty) {
      await (_db.delete(_db.ideas)..where((t) => t.id.isIn(ideaIds))).go();
    }

    await prefs.remove(_kDemoProjectIdsKey);
    await prefs.remove(_kDemoPaperIdsKey);
    await prefs.remove(_kDemoJobIdsKey);
    await prefs.remove(_kDemoIdeaIdsKey);
    await prefs.setBool(_kDemoWorkspaceActiveKey, false);

    _ref.read(demoWorkspaceActiveProvider.notifier).state = false;
    await _haptics.mediumImpact();
    return total;
  }

  /// Keeps the demo data permanently by releasing the demo tracking flags.
  Future<void> keepSampleWorkspace() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kDemoProjectIdsKey);
    await prefs.remove(_kDemoPaperIdsKey);
    await prefs.remove(_kDemoJobIdsKey);
    await prefs.remove(_kDemoIdeaIdsKey);
    await prefs.setBool(_kDemoWorkspaceActiveKey, false);

    _ref.read(demoWorkspaceActiveProvider.notifier).state = false;
    await _haptics.successPattern();
  }

  List<int> _getIntList(String? jsonStr) {
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr) as List;
      return decoded.map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return [];
    }
  }
}
