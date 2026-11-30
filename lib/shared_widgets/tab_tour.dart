import 'feature_spotlight_overlay.dart';
import 'quick_thought_capture_sheet.dart';
import '../features/research_tracker/presentation/widgets/pdf_research_summarizer.dart';
import '../features/job_tracker/presentation/widgets/pdf_resume_matcher.dart';
import '../features/job_tracker/presentation/widgets/lpa_tax_calculator.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/velvet_colors.dart';
import '../core/haptics/haptic_service.dart';
import 'professional_icon.dart';

/// Tab-specific gamified onboarding tours.
/// Each tab gets its own 4-6 step tour, stored under a unique prefs key.
enum AppTab { vault, projects, research, jobs, settings }

class TabTour {
  static const _prefix = 'pariyojana_game_tab_spotlight_v10_';

  static String _key(AppTab tab) => '$_prefix${tab.name}';

  /// Reset tour flags so a newly created account gets all tab tours.
  static Future<void> resetAllTours() async {
    final prefs = await SharedPreferences.getInstance();
    for (final tab in AppTab.values) {
      await prefs.remove(_key(tab));
      await prefs.remove('pariyojana_tab_tour_v6_${tab.name}');
    }
  }

  static Future<void> showIfNeeded(
    AppTab tab,
    BuildContext context, {
    GlobalKey? anchorKey,
    void Function(BuildContext context)? onTry,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_key(tab)) == true) return;
    if (!context.mounted) return;

    final steps = _gameSpotlightStepsFor(tab, anchorKey: anchorKey, onTry: onTry);
    if (steps.isEmpty) return;

    await FeatureSpotlightOverlay.showDirect(
      context,
      steps: steps,
      onComplete: () async {
        final p = await SharedPreferences.getInstance();
        await p.setBool(_key(tab), true);
      },
    );
  }

  static Future<void> showManual(
    AppTab tab,
    BuildContext context, {
    GlobalKey? anchorKey,
    void Function(BuildContext context)? onTry,
  }) async {
    final steps = _gameSpotlightStepsFor(tab, anchorKey: anchorKey, onTry: onTry);
    if (steps.isEmpty) return;

    await FeatureSpotlightOverlay.showDirect(
      context,
      steps: steps,
    );
  }

  static List<SpotlightStep> _gameSpotlightStepsFor(
    AppTab tab, {
    GlobalKey? anchorKey,
    void Function(BuildContext context)? onTry,
  }) {
    switch (tab) {
      case AppTab.vault:
        return [
          SpotlightStep(
            id: 'vault_create',
            targetTabIndex: 0,
            anchorKey: anchorKey,
            emoji: 'IDEA',
            themeColor: const Color(0xFFFF6B6B),
            featureBadge: 'VAULT: CREATE IDEAS',
            title: 'How to Capture Ideas',
            subtitle: 'Type raw thoughts, record speech, or attach whiteboard photos',
            tryButtonLabel: 'Try Quick Capture',
            onTry: onTry ?? ((ctx) => QuickThoughtCaptureSheet.show(ctx)),
            nextButtonLabel: 'Next: Categorise & Schedule →',
            options: const [
              FeatureOptionItem(
                icon: 'FAST',
                label: 'Instant Thought Input',
                badge: 'CREATE',
                description: 'Tap + or drop any thought before it fades from your mind.',
              ),
              FeatureOptionItem(
                icon: 'MIC',
                label: 'Voice Note Dictation',
                badge: 'AUDIO',
                description: 'Speech-to-text recording with offline audio notes.',
              ),
              FeatureOptionItem(
                icon: 'CAM',
                label: 'Visual Attachments',
                badge: 'MEDIA',
                description: 'Attach camera scans, gallery sketches, or document images.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'vault_config',
            targetTabIndex: 0,
            anchorKey: anchorKey,
            emoji: 'SYS',
            themeColor: const Color(0xFFFF9F1C),
            featureBadge: 'VAULT: CONFIGURE',
            title: 'How to Categorise & Schedule',
            subtitle: 'Auto-triage classification and daily focus alarm reminders',
            tryButtonLabel: 'Try Quick Capture',
            onTry: onTry ?? ((ctx) => QuickThoughtCaptureSheet.show(ctx)),
            nextButtonLabel: 'Next: Manage & Secure →',
            options: const [
              FeatureOptionItem(
                icon: 'TAG',
                label: 'AI Auto-Triage',
                badge: 'CONFIG',
                description: 'Auto-sorts thoughts into General, Project, Research, or Job.',
              ),
              FeatureOptionItem(
                icon: 'FAST',
                label: 'Daily Focus Reminders',
                badge: 'ALARMS',
                description: 'Set exact alarm notifications (9 AM - 12 AM) to revisit ideas daily.',
              ),
              FeatureOptionItem(
                icon: 'FIND',
                label: 'Dynamic Search & Filters',
                badge: 'FILTER',
                description: 'Filter instantly by #category tags or keyword search.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'vault_manage',
            targetTabIndex: 0,
            anchorKey: anchorKey,
            emoji: 'SEC',
            themeColor: const Color(0xFFFF006E),
            featureBadge: 'VAULT: MANAGE & SECURE',
            title: 'How to Promote, Delete & Secure',
            subtitle: 'Graduating ideas, 1-swipe delete, and encrypted vaults',
            nextButtonLabel: 'Start Exploring Vault',
            options: const [
              FeatureOptionItem(
                icon: 'GO',
                label: '1-Swipe Promote to Project',
                badge: 'MANAGE',
                description: 'Swipe right on any idea to graduate it into an active Project.',
              ),
              FeatureOptionItem(
                icon: 'PIN',
                label: 'Swipe to Delete with Undo',
                badge: 'DELETE',
                description: 'Swipe left to remove; 1-tap Undo bar recovers it instantly.',
              ),
              FeatureOptionItem(
                icon: 'LOCK',
                label: 'Sovereign Biometric Vault',
                badge: 'SECURE',
                description: 'Move secret ideas to encrypted SQLCipher biometric storage.',
              ),
            ],
          ),
        ];

      case AppTab.projects:
        return [
          SpotlightStep(
            id: 'projects_create',
            targetTabIndex: 1,
            anchorKey: anchorKey,
            emoji: 'GO',
            themeColor: const Color(0xFF10B981),
            featureBadge: 'PROJECTS: CREATE',
            title: 'How to Create Projects',
            subtitle: 'Three ways to initiate projects in Pariyojana',
            tryButtonLabel: 'Try New Project',
            onTry: onTry,
            nextButtonLabel: 'Next: Configure Project →',
            options: const [
              FeatureOptionItem(
                icon: 'DIR',
                label: 'New Project Creator',
                badge: 'CREATE',
                description: 'Tap "New Project" to define project name, deadline, and category.',
              ),
              FeatureOptionItem(
                icon: 'AI',
                label: 'AI Project Organizer',
                badge: 'AI EPICS',
                description: 'Type any high-level objective and AI auto-generates your sprint tasks.',
              ),
              FeatureOptionItem(
                icon: 'DEV',
                label: 'GitHub Repository Import',
                badge: 'SYNC',
                description: 'Link any public or private GitHub repo to sync branches and commits.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'projects_config',
            targetTabIndex: 1,
            anchorKey: anchorKey,
            emoji: 'SYS',
            themeColor: const Color(0xFF059669),
            featureBadge: 'PROJECTS: CONFIGURE',
            title: 'How to Configure & Customize',
            subtitle: 'Milestones, Kanban workflows, and tech stack badges',
            tryButtonLabel: 'Try New Project',
            onTry: onTry,
            nextButtonLabel: 'Next: Manage & Delete →',
            options: const [
              FeatureOptionItem(
                icon: 'DATA',
                label: 'Milestones & Kanban Board',
                badge: 'CONFIG',
                description: 'Track progress percentages, sprint deadlines, and checklists.',
              ),
              FeatureOptionItem(
                icon: 'DEV',
                label: 'Modular Tech Stack',
                badge: 'STACKS',
                description: 'Assign languages, frameworks, DBs, and infrastructure badges.',
              ),
              FeatureOptionItem(
                icon: 'DIR',
                label: 'Storage & Backup Paths',
                badge: 'STORAGE',
                description: 'Map local codebase directories, OS drives, and automated backup folders.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'projects_delete',
            targetTabIndex: 1,
            anchorKey: anchorKey,
            emoji: 'SYS',
            themeColor: const Color(0xFF047857),
            featureBadge: 'PROJECTS: MANAGE & DELETE',
            title: 'How to Manage, Complete & Delete',
            subtitle: 'Lifecycle management and safe project deletion',
            nextButtonLabel: 'Start Working with Projects',
            options: const [
              FeatureOptionItem(
                icon: 'GO',
                label: 'Sprint Lifecycle Stages',
                badge: 'LIFECYCLE',
                description: 'Move projects from Planning → In Progress → Review → Completed.',
              ),
              FeatureOptionItem(
                icon: 'PIN',
                label: 'Safe Project Deletion',
                badge: 'DELETE',
                description: 'Open project details → Tap Delete Project with full subtask purge.',
              ),
              FeatureOptionItem(
                icon: 'SEC',
                label: 'Confidential Storage',
                badge: 'SECURE',
                description: 'All sprint tasks and notes are encrypted at rest with SQLCipher.',
              ),
            ],
          ),
        ];

      case AppTab.research:
        return [
          SpotlightStep(
            id: 'research_create',
            targetTabIndex: 2,
            anchorKey: anchorKey,
            emoji: 'LAB',
            themeColor: const Color(0xFF818CF8),
            featureBadge: 'RESEARCH: LOG PAPERS',
            title: 'How to Log Academic Papers',
            subtitle: 'Track arXiv preprints, SSRN, and literature reviews',
            tryButtonLabel: 'Try Add Paper',
            onTry: onTry,
            nextButtonLabel: 'Next: Summarize with AI →',
            options: const [
              FeatureOptionItem(
                icon: 'DOCS',
                label: 'Paper Metadata Entry',
                badge: 'CREATE',
                description: 'Log titles, authors, venues, keywords, and DOI references.',
              ),
              FeatureOptionItem(
                icon: 'LINK',
                label: 'Cross-Project Linking',
                badge: 'CONNECT',
                description: 'Attach research papers directly to engineering repositories.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'research_config',
            targetTabIndex: 2,
            anchorKey: anchorKey,
            emoji: 'FAST',
            themeColor: const Color(0xFF6366F1),
            featureBadge: 'RESEARCH: CONFIGURE & SUMMARIZE',
            title: 'How to Summarize with AI',
            subtitle: 'Generate executive abstracts and methodology breakdowns',
            tryButtonLabel: 'Try PDF Summarizer',
            onTry: (ctx) => PdfResearchSummarizerSheet.show(ctx),
            nextButtonLabel: 'Next: Annotate & Manage →',
            options: const [
              FeatureOptionItem(
                icon: 'FAST',
                label: 'AI Paper Summarizer',
                badge: 'AI TOOLS',
                description: 'Deep research insights powered by cloud or on-device AI models.',
              ),
              FeatureOptionItem(
                icon: 'TAG',
                label: 'Lifecycle Stages',
                badge: 'CONFIG',
                description: 'Track papers across Draft → Under Review → Published.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'research_manage',
            targetTabIndex: 2,
            anchorKey: anchorKey,
            emoji: 'DOCS',
            themeColor: const Color(0xFF4F46E5),
            featureBadge: 'RESEARCH: ANNOTATE & MANAGE',
            title: 'How to Annotate, Export & Delete',
            subtitle: 'Offline PDF viewer, citations, and paper deletion',
            tryButtonLabel: 'Try PDF Summarizer',
            onTry: (ctx) => PdfResearchSummarizerSheet.show(ctx),
            nextButtonLabel: 'Start Research Hub',
            options: const [
              FeatureOptionItem(
                icon: 'DOC',
                label: 'Offline PDF Annotator',
                badge: 'VIEWER',
                description: 'Highlight key quotes, formulas, and theorems with persistent notes.',
              ),
              FeatureOptionItem(
                icon: 'PKG',
                label: 'Markdown Summary Export',
                badge: 'EXPORT',
                description: 'Copy or export AI summaries as Markdown for your project docs.',
              ),
              FeatureOptionItem(
                icon: 'PIN',
                label: 'Safe Paper Deletion',
                badge: 'DELETE',
                description: 'Cleanly delete or archive papers from your encrypted catalog.',
              ),
            ],
          ),
        ];

      case AppTab.jobs:
        return [
          SpotlightStep(
            id: 'jobs_create',
            targetTabIndex: 3,
            anchorKey: anchorKey,
            emoji: 'JOB',
            themeColor: const Color(0xFF06B6D4),
            featureBadge: 'JOBS: CREATE APPLICATION',
            title: 'How to Track Job Applications',
            subtitle: 'Log target companies, interview rounds, and CTC expectations',
            tryButtonLabel: 'Try Add Job',
            onTry: onTry,
            nextButtonLabel: 'Next: ATS Matcher & LPA →',
            options: const [
              FeatureOptionItem(
                icon: 'JOB',
                label: 'Job Application Entry',
                badge: 'CREATE',
                description: 'Track company name, role title, application channel, and dates.',
              ),
              FeatureOptionItem(
                icon: 'GOAL',
                label: 'Recruitment Funnel Pipeline',
                badge: 'PIPELINE',
                description: 'Monitor status from Applied → Screening → Interview → Offer.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'jobs_config',
            targetTabIndex: 3,
            anchorKey: anchorKey,
            emoji: 'DOC',
            themeColor: const Color(0xFF0891B2),
            featureBadge: 'JOBS: CONFIGURE & MATCH (ALL TOOLS)',
            title: 'AI Resume Matcher & LPA Calculator',
            subtitle: 'Scan CV against job descriptions and compute in-hand take-home salary',
            tryButtonLabel: 'Try Resume Matcher',
            onTry: (ctx) => PdfResumeMatcherModal.show(ctx),
            nextButtonLabel: 'Next: Company Dossier & Manage →',
            options: const [
              FeatureOptionItem(
                icon: 'DOC',
                label: 'AI Resume Matcher',
                badge: 'MATCH %',
                description: 'Scan your CV against any job description for keyword fit % score.',
              ),
              FeatureOptionItem(
                icon: 'FIN',
                label: 'LPA Tax & In-Hand Calculator',
                badge: 'TAX CALC',
                description: 'Interactive Indian tax slab model computing monthly take-home salary.',
              ),
            ],
          ),
          SpotlightStep(
            id: 'jobs_manage',
            targetTabIndex: 3,
            anchorKey: anchorKey,
            emoji: 'JOB',
            themeColor: const Color(0xFF0E7490),
            featureBadge: 'JOBS: MANAGE & COMPANY DOSSIER',
            title: 'Company Dossier & In-Hand Tax',
            subtitle: 'Corporate intelligence, take-home tax model, and deletion',
            tryButtonLabel: 'Try LPA Calculator',
            onTry: (ctx) => LpaTaxCalculatorModal.show(ctx),
            nextButtonLabel: 'Start Career Radar',
            options: const [
              FeatureOptionItem(
                icon: 'DATA',
                label: 'Company Dossier',
                badge: 'INTEL',
                description: 'Track tech stacks, interview questions, salary bands, and contacts.',
              ),
              FeatureOptionItem(
                icon: 'FIN',
                label: 'LPA In-Hand Tax Calculator',
                badge: 'IN-HAND',
                description: 'Calculate exact Old vs New tax regime take-home salary.',
              ),
              FeatureOptionItem(
                icon: 'PIN',
                label: 'Safe Application Deletion',
                badge: 'DELETE',
                description: 'Delete rejected or closed applications to keep pipeline clean.',
              ),
            ],
          ),
        ];

      case AppTab.settings:
        return const [];
    }
  }

  static List<_TourStep> _stepsFor(AppTab tab) {
    switch (tab) {
      case AppTab.vault:
        return const [
          _TourStep(
            emoji: 'IDEA',
            badge: 'STEP 1',
            badgeColor: Color(0xFF6C63FF),
            title: 'Capture Ideas Instantly',
            body: 'Tap **+** or speak to save an idea in seconds.\n\nEvery entry is securely encrypted and stored locally on your phone.',
            tip: 'Attach photos , tag categories, or dictate your thoughts with speech-to-text.',
          ),
          _TourStep(
            emoji: 'FAST',
            badge: 'STEP 2',
            badgeColor: Color(0xFFFF9F1C),
            title: 'Custom Daily Reminders',
            body: 'Toggle **Repeat Daily** and set an exact alert time to revisit key ideas every day.\n\nKeeps high-priority thoughts top-of-mind.',
            tip: 'You can customize notification hours and sound anytime.',
          ),
          _TourStep(
            emoji: 'GO',
            badge: 'STEP 3',
            badgeColor: Color(0xFF10B981),
            title: 'Swipe Right to Promote',
            body: 'Swipe any idea card to the **right** to graduate it into an active **Project** with milestone tasks.',
            tip: 'The idea automatically turns into a project without retyping anything.',
          ),
          _TourStep(
            emoji: 'SWIPE',
            badge: 'STEP 4',
            badgeColor: Color(0xFFFF6B6B),
            title: 'Swipe Left to Delete',
            body: 'Swipe any card to the **left** to remove it. An instant **Undo** bar lets you recover it in one tap.',
            tip: 'Fast and fluid without annoying confirmation popups.',
          ),
          _TourStep(
            emoji: 'LOCK',
            badge: 'STEP 5',
            badgeColor: Color(0xFFFF006E),
            title: 'Private Biometric Vault',
            body: 'Tap the lock icon in the top bar to open your **Private Vault**.\n\nProtected by your fingerprint or Master PIN.',
            tip: 'Secret ideas remain completely hidden from the normal screen.',
          ),
          _TourStep(
            emoji: 'ML',
            badge: 'STEP 6',
            badgeColor: Color(0xFF00E5FF),
            title: 'Visual Connections Map',
            body: 'Open the **Map** tab to see your ideas, projects, and research papers as an interactive network.',
            tip: 'Drag nodes near each other to link them together.',
          ),
          _TourStep(
            emoji: 'PLAY',
            badge: 'MINI-GAME',
            badgeColor: Color(0xFFF59E0B),
            title: 'Catch the Sparks!',
            body: 'Tap the floating sparks to capture your first encrypted ideas.',
            tip: 'Interact with the sparks below to test the capture mechanic.',
            miniGameType: 'spark',
          ),
        ];

      case AppTab.projects:
        return const [
          _TourStep(
            emoji: 'DIR',
            badge: 'STEP 1',
            badgeColor: Color(0xFFFF6B6B),
            title: 'Create & Organize Projects',
            body: 'Tap **+** to start a project. Pick from modern tech stacks (Flutter, Python, AI) and assign target dates.',
            tip: 'You can link projects directly to existing ideas from your Vault.',
          ),
          _TourStep(
            emoji: 'AI',
            badge: 'STEP 2',
            badgeColor: Color(0xFF8B5CF6),
            title: 'AI Work Organizer',
            body: 'Tap **AI Organizer** to break down large projects into Sprints, prioritize via an **Eisenhower Matrix**, or harmonize cross-tab tasks.',
            tip: 'Switch between Sprints, Priority Matrix, and Workspace Harmonizer with 1 tap.',
          ),
          _TourStep(
            emoji: 'UP',
            badge: 'STEP 3',
            badgeColor: Color(0xFFFFBE0B),
            title: 'Track Status Stages',
            body: 'Move projects through natural workflow stages:\n**Backlog → Sprint → In Progress → Review → QA → Done**',
            tip: 'Filter stages using the status chips along the top.',
          ),
          _TourStep(
            emoji: 'DATA',
            badge: 'STEP 4',
            badgeColor: Color(0xFF4ECDC4),
            title: 'Interactive Roadmap & Gantt',
            body: 'Tap **Expand Roadmap ▼** to see a visual timeline of all your deliverables and milestones.',
            tip: 'The roadmap updates automatically whenever stages change.',
          ),
          _TourStep(
            emoji: 'DEV',
            badge: 'STEP 5',
            badgeColor: Color(0xFF6C63FF),
            title: 'GitHub Repository Sync',
            body: 'Connect your GitHub repository to view live commit metrics, pull requests, and CI/CD pipelines in-app.',
            tip: 'Sign in once under Settings → GitHub to sync repos effortlessly.',
          ),
          _TourStep(
            emoji: 'PLAY',
            badge: 'MINI-GAME',
            badgeColor: Color(0xFF10B981),
            title: 'Agile Sprint Sorter!',
            body: 'Tap each task card to advance it through stages from Backlog to Done.',
            tip: 'Complete all 3 tasks to ship your sprint deliverables.',
            miniGameType: 'sprint',
          ),
        ];

      case AppTab.research:
        return const [
          _TourStep(
            emoji: 'DOC',
            badge: 'STEP 1',
            badgeColor: Color(0xFF6C63FF),
            title: 'Save Papers & Notes',
            body: 'Tap **+** to save academic papers, articles, or thesis links from **arXiv, SSRN, IEEE**, and notes.',
            tip: 'Abstract IDs and links are formatted automatically without overflow.',
          ),
          _TourStep(
            emoji: 'DOCS',
            badge: 'STEP 2',
            badgeColor: Color(0xFF10B981),
            title: 'Visual PDF Canvas & Zoom',
            body: 'Tap **PDF Opener ** to read documents inside the app with smooth pinch-to-zoom and clean navigation.',
            tip: 'Switch between the visual page layout and clean extracted text.',
          ),
          _TourStep(
            emoji: 'AI',
            badge: 'STEP 3',
            badgeColor: Color(0xFF4ECDC4),
            title: 'AI Summarizer & Insights',
            body: 'Tap **Summarize PDF** or **Annotate ** to extract key formulas, methodologies, and findings.',
            tip: 'Connect your Gemini, OpenAI, or Claude key in Settings for instant summaries.',
          ),
          _TourStep(
            emoji: 'LOCK',
            badge: 'STEP 4',
            badgeColor: Color(0xFFFF006E),
            title: 'Lock Sensitive Research',
            body: 'Tap the icon on any paper to move it into your hardware-encrypted **Secret Vault**.',
            tip: 'Protected by on-device AES-256 and hidden from the standard view.',
          ),
          _TourStep(
            emoji: 'LINK',
            badge: 'STEP 5',
            badgeColor: Color(0xFFFFBE0B),
            title: 'Connect Research to Projects',
            body: 'Link papers directly to projects in the Map to support your code with strong research backing.',
            tip: 'Helps showcase technical rigor when interviewing for jobs.',
          ),
          _TourStep(
            emoji: 'PLAY',
            badge: 'MINI-GAME',
            badgeColor: Color(0xFF6366F1),
            title: 'arXiv Citation Linker!',
            body: 'Tap the technical concepts to wire them into the research citation network.',
            tip: 'Link all 3 concepts to connect the paper.',
            miniGameType: 'citation',
          ),
        ];

      case AppTab.jobs:
        return const [
          _TourStep(
            emoji: 'JOB',
            badge: 'STEP 1',
            badgeColor: Color(0xFFFFBE0B),
            title: 'Track Job Applications',
            body: 'Tap **+** to log roles, target companies, salary expectations, and current application stages.',
            tip: 'Stages: Applied → Screening → Interview → Offer → Accepted.',
          ),
          _TourStep(
            emoji: 'GOAL',
            badge: 'STEP 2',
            badgeColor: Color(0xFF4ECDC4),
            title: 'Resume vs Job Matcher',
            body: 'Tap **Resume Match** to compare your resume against any job description for an instant **ATS match %** and skill gap analysis.',
            tip: 'Shows exact keywords and missing skills to add before submitting.',
          ),
          _TourStep(
            emoji: 'DATA',
            badge: 'STEP 3',
            badgeColor: Color(0xFF6C63FF),
            title: 'Company Intelligence Dossier',
            body: 'Long-press any job card to generate an AI intelligence briefing on the company, tech stack, and culture.',
            tip: 'Walk into your interviews fully prepared with company insights.',
          ),
          _TourStep(
            emoji: 'AI',
            badge: 'STEP 4',
            badgeColor: Color(0xFFFF6B6B),
            title: 'AI Mock Interview Simulator',
            body: 'Tap **AI Simulate** on a job card to practice role-specific technical and behavioral questions with Mitnick AI.',
            tip: 'Receive real-time feedback on your answers to improve confidence.',
          ),
          _TourStep(
            emoji: 'PLAY',
            badge: 'MINI-GAME',
            badgeColor: Color(0xFF06B6D4),
            title: 'ATS Resume Booster!',
            body: 'Tap in-demand competencies to maximize your match score to 100%.',
            tip: 'Top match candidates stand out to technical hiring leads.',
            miniGameType: 'ats',
          ),
        ];

      case AppTab.settings:
        return const [
          _TourStep(
            emoji: 'SEC',
            badge: 'STEP 1',
            badgeColor: Color(0xFFFF6B6B),
            title: 'Master PIN & Biometrics',
            body: 'Protect your workspace with fingerprint authentication and a scrambled anti-shoulder-surfing keypad.',
            tip: 'Configure 6, 8, or 12-digit PINs anytime under Security settings.',
          ),
          _TourStep(
            emoji: 'AI',
            badge: 'STEP 2',
            badgeColor: Color(0xFF6C63FF),
            title: 'AI Provider API Keys',
            body: 'Bring your own API keys for **Google Gemini, OpenAI, Anthropic, or OpenRouter**.',
            tip: 'Keys are stored in your phone’s encrypted hardware chip (KeyStore).',
          ),
          _TourStep(
            emoji: 'SYNC',
            badge: 'STEP 3',
            badgeColor: Color(0xFF4ECDC4),
            title: 'Google Drive Cloud Backup',
            body: 'Backup your entire encrypted database to Google Drive with 1 tap for seamless device transfer.',
            tip: 'Everything is encrypted with AES-256 before leaving your phone.',
          ),
          _TourStep(
            emoji: 'UI',
            badge: 'STEP 4',
            badgeColor: Color(0xFFFFBE0B),
            title: 'Appearance & App Icon',
            body: 'Switch themes (Cream Light / Pitch Black AMOLED), choose custom app launcher icons, and select custom typography.',
            tip: 'Dynamic display scaling smoothly adapts to 60, 90, 120, 144, or 165 Hz.',
          ),
          _TourStep(
            emoji: 'GLOBE',
            badge: 'STEP 5',
            badgeColor: Color(0xFF10B981),
            title: '30+ Languages & Quick Help',
            body: 'Switch languages instantly (English, Hindi, Telugu, Kannada, Spanish, Japanese, and more) and replay any tour anytime.',
            tip: 'Tap any tour chip under Guides & Help to revisit instructions.',
          ),
          _TourStep(
            emoji: 'PLAY',
            badge: 'MINI-GAME',
            badgeColor: Color(0xFFFF006E),
            title: 'Security Shield Lock!',
            body: 'Tap each encryption tumbler to align security keys and arm the vault.',
            tip: 'All 3 keys lock your local database with AES-256 SQLCipher.',
            miniGameType: 'encryption',
          ),
        ];
    }
  }
}

class _TabTourDialog extends StatefulWidget {
  const _TabTourDialog({required this.tab});
  final AppTab tab;

  @override
  State<_TabTourDialog> createState() => _TabTourDialogState();
}

class _TabTourDialogState extends State<_TabTourDialog>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  late AnimationController _pulse;
  late List<_TourStep> _steps;

  @override
  void initState() {
    super.initState();
    _steps = TabTour._stepsFor(widget.tab);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _next() {
    HapticService().selectionClick();
    if (_step >= _steps.length - 1) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step++);
    }
  }

  void _prev() {
    HapticService().selectionClick();
    if (_step > 0) setState(() => _step--);
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_step + 1) / _steps.length;

    return Center(
      child: GestureDetector(
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null) {
            if (details.primaryVelocity! < -150) {
              _next();
            } else if (details.primaryVelocity! > 150) {
              _prev();
            }
          }
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.06, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
          child: _buildCard(step, isDark, progress, key: ValueKey(_step)),
        ),
      ),
    );
  }

  Widget _buildCard(_TourStep step, bool isDark, double progress, {Key? key}) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 22),
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF161B22) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: step.badgeColor.withValues(alpha: isDark ? 0.45 : 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: step.badgeColor.withValues(alpha: isDark ? 0.20 : 0.15),
              blurRadius: 32,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Accent Progress Strip
              LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                color: step.badgeColor,
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  children: [
                    // Top Ribbon: Badge + Step Counter + Close Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: step.badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: step.badgeColor.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            step.badge,
                            style: GoogleFonts.ubuntu(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: step.badgeColor,
                            ),
                          ),
                        ),
                        Text(
                          '${_step + 1} of ${_steps.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: VelvetColors.textSecondary(context),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            HapticService().lightTap();
                            Navigator.of(context).pop();
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: VelvetColors.textSecondary(context),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Animated Emoji Icon Badge
                    AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, __) => Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: step.badgeColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: step.badgeColor.withValues(alpha: 0.35 + (_pulse.value * 0.2)),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: step.badgeColor.withValues(alpha: 0.15 * _pulse.value),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Center(
                          child: ProfessionalIcon(step.emoji, size: 36),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Title
                    Text(
                      step.title,
                      style: GoogleFonts.ubuntu(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFF1F5F9) : VelvetColors.cocoa,
                        letterSpacing: -0.2,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 10),

                    if (step.miniGameType != null) ...[
                      _buildMiniGame(step.miniGameType!, step.badgeColor, isDark),
                    ] else ...[
                      // Body
                      _RichBody(body: step.body, isDark: isDark),

                      const SizedBox(height: 16),

                      // Pro Tip Pill Card
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: isDark
                              ? step.badgeColor.withValues(alpha: 0.09)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: step.badgeColor.withValues(alpha: isDark ? 0.3 : 0.2),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const ProfessionalIcon('IDEA', size: 14),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                step.tip,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.4,
                                  color: isDark
                                      ? const Color(0xFF94A3B8)
                                      : VelvetColors.cocoa.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Step Indicator Dots / Bars
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _steps.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _step ? 22 : 6,
                          height: 5,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: i == _step
                                ? step.badgeColor
                                : (isDark ? Colors.white24 : Colors.black12),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Navigation Actions
                    Row(
                      children: [
                        if (_step > 0) ...[
                          OutlinedButton(
                            onPressed: _prev,
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: step.badgeColor.withValues(alpha: 0.45),
                              ),
                              foregroundColor: step.badgeColor,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Icon(Icons.arrow_back_rounded, size: 18),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _next,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: step.badgeColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              _step < _steps.length - 1
                                  ? 'Next →'
                                  : (step.miniGameType != null ?'Complete & Launch!' : 'Got it!'),
                              style: GoogleFonts.ubuntu(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniGame(String type, Color color, bool isDark) {
    switch (type) {
      case 'spark':
        return _SparkCatcherMiniGame(color: color, isDark: isDark);
      case 'sprint':
        return _SprintSorterMiniGame(color: color, isDark: isDark);
      case 'citation':
        return _CitationLinkerMiniGame(color: color, isDark: isDark);
      case 'ats':
        return _AtsScoreBoosterMiniGame(color: color, isDark: isDark);
      case 'encryption':
        return _EncryptionTumblerMiniGame(color: color, isDark: isDark);
      default:
        return const SizedBox.shrink();
    }
  }
}

class _RichBody extends StatelessWidget {
  const _RichBody({required this.body, required this.isDark});
  final String body;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final parts = body.split('**');
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      spans.add(TextSpan(
        text: parts[i],
        style: TextStyle(
          fontWeight: i.isOdd ? FontWeight.bold : FontWeight.normal,
          color: i.isOdd
              ? (isDark ? const Color(0xFFF1F5F9) : VelvetColors.cocoa)
              : (isDark ? const Color(0xFF94A3B8) : VelvetColors.cocoa.withValues(alpha: 0.85)),
        ),
      ));
    }
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(style: const TextStyle(fontSize: 13.5, height: 1.5), children: spans),
    );
  }
}

class _TourStep {
  const _TourStep({
    required this.emoji,
    required this.badge,
    required this.badgeColor,
    required this.title,
    required this.body,
    required this.tip,
    this.miniGameType,
  });
  final String emoji;
  final String badge;
  final Color badgeColor;
  final String title;
  final String body;
  final String tip;
  final String? miniGameType;
}

// ── 1. Idea Vault Mini-Game: Catch the Spark ──────────────────────────────────
class _SparkCatcherMiniGame extends StatefulWidget {
  final Color color;
  final bool isDark;
  const _SparkCatcherMiniGame({required this.color, required this.isDark});
  @override
  State<_SparkCatcherMiniGame> createState() => _SparkCatcherMiniGameState();
}

class _SparkCatcherMiniGameState extends State<_SparkCatcherMiniGame> {
  final Set<int> _caught = {};
  final List<(String, String)> _sparks = [
    ('IDEA', 'Quantum AI'),
    ('PRO', 'Agile Sprint'),
    ('STAR', 'Research Thesis'),
  ];

  @override
  Widget build(BuildContext context) {
    final allDone = _caught.length == _sparks.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: widget.isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            allDone ?'All Sparks Captured & Encrypted!' : 'Tap each spark to capture it into the Vault:',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: allDone ? const Color(0xFF10B981) : widget.color,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(_sparks.length, (i) {
              final isCaught = _caught.contains(i);
              return GestureDetector(
                onTap: () {
                  HapticService().lightTap();
                  setState(() => _caught.add(i));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isCaught
                        ? const Color(0xFF10B981).withValues(alpha: 0.2)
                        : (widget.isDark ? Colors.white12 : Colors.white),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isCaught ? const Color(0xFF10B981) : widget.color.withValues(alpha: 0.3),
                      width: isCaught ? 2 : 1,
                    ),
                    boxShadow: isCaught
                        ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.3), blurRadius: 8)]
                        : null,
                  ),
                  child: Column(
                    children: [
                      isCaught
                          ? const Icon(Icons.check_circle_rounded, size: 22, color: Color(0xFF10B981))
                          : ProfessionalIcon(_sparks[i].$1, size: 22, color: widget.color),
                      const SizedBox(height: 4),
                      Text(
                        _sparks[i].$2,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: isCaught
                              ? const Color(0xFF10B981)
                              : (widget.isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ── 2. Projects Mini-Game: Agile Sprint Sorter ─────────────────────────────────
class _SprintSorterMiniGame extends StatefulWidget {
  final Color color;
  final bool isDark;
  const _SprintSorterMiniGame({required this.color, required this.isDark});
  @override
  State<_SprintSorterMiniGame> createState() => _SprintSorterMiniGameState();
}

class _SprintSorterMiniGameState extends State<_SprintSorterMiniGame> {
  final List<int> _stages = [0, 0, 0]; // 0: Backlog, 1: Progress, 2: Done
  final List<String> _tasks = [
    'UI Architecture',
    'SQLCipher AES-256',
    'Deploy to Device',
  ];
  final List<String> _stageLabels = ['Backlog', 'Active', 'Done'];

  @override
  Widget build(BuildContext context) {
    final allDone = _stages.every((s) => s == 2);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: widget.isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            allDone ?'Sprint 100% Completed! Velocity Peak.' : 'Tap tasks to progress them to Done:',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: allDone ? const Color(0xFF10B981) : widget.color,
            ),
          ),
          const SizedBox(height: 10),
          Column(
            children: List.generate(_tasks.length, (i) {
              final stage = _stages[i];
              return GestureDetector(
                onTap: () {
                  HapticService().lightTap();
                  setState(() {
                    _stages[i] = (_stages[i] + 1) % 3;
                  });
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: stage == 2
                        ? const Color(0xFF10B981).withValues(alpha: 0.15)
                        : (widget.isDark ? Colors.white10 : Colors.white),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: stage == 2 ? const Color(0xFF10B981) : widget.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tasks[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          decoration: stage == 2 ? TextDecoration.lineThrough : null,
                          color: stage == 2 ? const Color(0xFF10B981) : (widget.isDark ? Colors.white : Colors.black87),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: stage == 2
                              ? const Color(0xFF10B981)
                              : (stage == 1 ? const Color(0xFFF59E0B) : (widget.isDark ? Colors.white24 : Colors.black12)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _stageLabels[stage],
                          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ── 3. Research Mini-Game: ArXiv Citation Linker ───────────────────────────────
class _CitationLinkerMiniGame extends StatefulWidget {
  final Color color;
  final bool isDark;
  const _CitationLinkerMiniGame({required this.color, required this.isDark});
  @override
  State<_CitationLinkerMiniGame> createState() => _CitationLinkerMiniGameState();
}

class _CitationLinkerMiniGameState extends State<_CitationLinkerMiniGame> {
  final Set<int> _linked = {};
  final List<String> _tags = ['Neural Attention', 'Vector DB', 'arXiv Graph'];

  @override
  Widget build(BuildContext context) {
    final allDone = _linked.length == _tags.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: widget.isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            allDone ?'3/3 Research Nodes Linked & Connected!' : 'Tap concepts to link with the research paper:',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: allDone ? const Color(0xFF10B981) : widget.color),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: widget.color),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.menu_book_rounded, size: 15, color: Colors.indigoAccent),
                SizedBox(width: 5),
                Text('Attention Is All You Need', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: List.generate(_tags.length, (i) {
              final isLinked = _linked.contains(i);
              return GestureDetector(
                onTap: () {
                  HapticService().lightTap();
                  setState(() => _linked.add(i));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: isLinked
                        ? const Color(0xFF10B981).withValues(alpha: 0.2)
                        : (widget.isDark ? Colors.white10 : Colors.white),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isLinked ? const Color(0xFF10B981) : widget.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(isLinked ? Icons.link_rounded : Icons.add_link_rounded, size: 13, color: isLinked ? const Color(0xFF10B981) : widget.color),
                      const SizedBox(width: 4),
                      Text(
                        _tags[i],
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: isLinked ? const Color(0xFF10B981) : (widget.isDark ? Colors.white70 : Colors.black87)),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ── 4. Jobs Mini-Game: ATS Score Booster ───────────────────────────────────────
class _AtsScoreBoosterMiniGame extends StatefulWidget {
  final Color color;
  final bool isDark;
  const _AtsScoreBoosterMiniGame({required this.color, required this.isDark});
  @override
  State<_AtsScoreBoosterMiniGame> createState() => _AtsScoreBoosterMiniGameState();
}

class _AtsScoreBoosterMiniGameState extends State<_AtsScoreBoosterMiniGame> {
  final Set<int> _addedSkills = {};
  final List<String> _skills = ['Flutter 3.29', 'Clean Architecture', 'SQLCipher'];

  @override
  Widget build(BuildContext context) {
    final score = 55 + (_addedSkills.length * 15);
    final allDone = _addedSkills.length == _skills.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: widget.isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                allDone ?'100% Top Candidate Match!' : 'Tap skills to boost ATS Score:',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: allDone ? const Color(0xFF10B981) : widget.color),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: allDone ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('$score% ATS', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 5,
              color: allDone ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
              backgroundColor: widget.isDark ? Colors.white12 : Colors.black12,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: List.generate(_skills.length, (i) {
              final added = _addedSkills.contains(i);
              return GestureDetector(
                onTap: () {
                  HapticService().lightTap();
                  setState(() => _addedSkills.add(i));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: added
                        ? const Color(0xFF10B981).withValues(alpha: 0.2)
                        : (widget.isDark ? Colors.white10 : Colors.white),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: added ? const Color(0xFF10B981) : widget.color.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        added ? Icons.check_rounded : Icons.add_rounded,
                        size: 13,
                        color: added ? const Color(0xFF10B981) : widget.color,
                      ),
                      const SizedBox(width: 4),
                      Text(_skills[i], style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: added ? const Color(0xFF10B981) : (widget.isDark ? Colors.white70 : Colors.black87))),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ── 5. Settings Mini-Game: Cryptographic Tumbler Lock ──────────────────────────
class _EncryptionTumblerMiniGame extends StatefulWidget {
  final Color color;
  final bool isDark;
  const _EncryptionTumblerMiniGame({required this.color, required this.isDark});
  @override
  State<_EncryptionTumblerMiniGame> createState() => _EncryptionTumblerMiniGameState();
}

class _EncryptionTumblerMiniGameState extends State<_EncryptionTumblerMiniGame> {
  final Set<int> _locked = {};
  final List<String> _tumblers = ['AES-256 Key', 'SQLCipher Salt', 'KeyStore'];

  @override
  Widget build(BuildContext context) {
    final allDone = _locked.length == _tumblers.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: widget.isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            allDone ?'Master Shield Armed & Encrypted!' : 'Tap each tumbler to arm encryption shield:',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: allDone ? const Color(0xFF10B981) : widget.color),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(_tumblers.length, (i) {
              final isLocked = _locked.contains(i);
              return GestureDetector(
                onTap: () {
                  HapticService().mediumImpact();
                  setState(() => _locked.add(i));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  decoration: BoxDecoration(
                    color: isLocked
                        ? const Color(0xFF10B981).withValues(alpha: 0.2)
                        : (widget.isDark ? Colors.white12 : Colors.white),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isLocked ? const Color(0xFF10B981) : widget.color.withValues(alpha: 0.3), width: isLocked ? 2 : 1),
                  ),
                  child: Column(
                    children: [
                      Icon(isLocked ? Icons.lock_rounded : Icons.lock_open_rounded, size: 20, color: isLocked ? const Color(0xFF10B981) : widget.color),
                      const SizedBox(height: 3),
                      Text(
                        _tumblers[i],
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isLocked ? const Color(0xFF10B981) : (widget.isDark ? Colors.white70 : Colors.black87)),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
