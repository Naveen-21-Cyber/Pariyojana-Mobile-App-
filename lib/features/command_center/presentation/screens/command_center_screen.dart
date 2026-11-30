import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../core/database/database.dart';
import '../../../../core/haptics/haptic_service.dart';
import '../../../../shared_widgets/glass_container.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../ai_agents/domain/agents.dart';
import '../providers/semantic_search_provider.dart';
import '../../../idea_vault/presentation/providers/idea_provider.dart';
import '../../../sovereign_vault/presentation/sovereign_vault_providers.dart';
import 'package:drift/drift.dart' show Value;
import '../../../../shared_widgets/professional_icon.dart';


// --- Semantic Graph Node Representation -------------------------------------
class GraphNode {
  final int id;
  final String label;
  final String category; // 'idea', 'project', 'research', 'job'
  Offset position;
  final Color color;

  GraphNode({
    required this.id,
    required this.label,
    required this.category,
    required this.position,
    required this.color,
  });
}

class GraphLink {
  final GraphNode source;
  final GraphNode target;
  final bool isStrong;

  GraphLink({required this.source, required this.target, required this.isStrong});
}

// --- CommandCenterScreen Widget ---------------------------------------------
class CommandCenterScreen extends ConsumerStatefulWidget {
  const CommandCenterScreen({super.key});

  @override
  ConsumerState<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends ConsumerState<CommandCenterScreen> with SingleTickerProviderStateMixin {
  final List<GraphNode> _nodes = [];
  final List<GraphLink> _links = [];
  GraphNode? _selectedNode;
  GraphNode? _draggedNode;
  bool _isVirtualEnv = false;
  
  late TabController _tabController;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 1, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeGraph());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _initializeGraph() async {
    final db = ref.read(requiredDatabaseProvider);
    // Exclude confidential Sovereign Vault ideas from the public visual graph
    final ideas = await (db.select(db.ideas)..where((t) => t.isSovereign.equals(false))).get();
    final projects = await db.select(db.projects).get();
    final papers = await db.select(db.researchPapers).get();
    final jobs = await db.select(db.jobApplications).get();

    const centerX = 190.0;
    const centerY = 210.0;
    const radius = 120.0;

    _nodes.clear();
    _links.clear();
    if (_selectedNode != null && _selectedNode!.category == 'idea') {
      final stillExists = ideas.any((i) => i.id == _selectedNode!.id);
      if (!stillExists) {
        _selectedNode = null;
      }
    }

    // 1. Create nodes for Projects
    for (int i = 0; i < projects.length; i++) {
      final angle = (i * 2.0 * math.pi) / (projects.isEmpty ? 1 : projects.length);
      final x = centerX + radius * math.cos(angle);
      final y = centerY + radius * math.sin(angle);
      _nodes.add(GraphNode(
        id: projects[i].id,
        label: projects[i].name,
        category: 'project',
        position: Offset(x, y),
        color: VelvetColors.coralPeach,
      ));
    }

    // Helper to find project node
    GraphNode? findProjectNode(int? projectId) {
      if (projectId == null) return null;
      return _nodes.firstWhere((n) => n.category == 'project' && n.id == projectId,
          orElse: () => _nodes.firstWhere((n) => n.category == 'project', 
          orElse: () => _nodes.first));
    }

    // 2. Create nodes for Ideas & link to Projects if applicable
    for (int i = 0; i < ideas.length; i++) {
      final x = centerX + (radius - 50) * math.cos(i * 1.0);
      final y = centerY + (radius - 50) * math.sin(i * 1.0);
      final node = GraphNode(
        id: ideas[i].id,
        label: ideas[i].content.length > 15 ? '${ideas[i].content.substring(0, 12)}...' : ideas[i].content,
        category: 'idea',
        position: Offset(x, y),
        color: VelvetColors.periwinkle,
      );
      _nodes.add(node);

      for (final pNode in _nodes.where((n) => n.category == 'project')) {
        final proj = projects.firstWhere((p) => p.id == pNode.id);
        if (proj.originIdeaId == ideas[i].id || pNode.label.toLowerCase().contains(node.label.toLowerCase())) {
          _links.add(GraphLink(source: node, target: pNode, isStrong: true));
        }
      }
    }

    // 3. Create nodes for Papers & link to Project
    for (int i = 0; i < papers.length; i++) {
      final x = centerX + (radius + 50) * math.cos(i * 1.5 + 2.0);
      final y = centerY + (radius + 50) * math.sin(i * 1.5 + 2.0);
      final node = GraphNode(
        id: papers[i].id,
        label: papers[i].title.length > 15 ? '${papers[i].title.substring(0, 12)}...' : papers[i].title,
        category: 'research',
        position: Offset(x, y),
        color: const Color(0xFFFFD4C2),
      );
      _nodes.add(node);

      final pNode = findProjectNode(papers[i].projectId);
      if (pNode != null) {
        _links.add(GraphLink(source: node, target: pNode, isStrong: true));
      }
    }

    // 4. Create nodes for Jobs & link to Project
    for (int i = 0; i < jobs.length; i++) {
      final x = centerX + (radius + 60) * math.cos(i * 0.8 + 4.0);
      final y = centerY + (radius + 60) * math.sin(i * 0.8 + 4.0);
      final node = GraphNode(
        id: jobs[i].id,
        label: '${jobs[i].role} @ ${jobs[i].company}',
        category: 'job',
        position: Offset(x, y),
        color: VelvetColors.mint,
      );
      _nodes.add(node);

      final pNode = findProjectNode(jobs[i].projectId);
      if (pNode != null) {
        _links.add(GraphLink(source: node, target: pNode, isStrong: true));
      }
    }

    if (mounted) setState(() {});
  }

  // Find node under touch coordinates
  GraphNode? _getNodeAt(Offset localPosition) {
    for (final node in _nodes) {
      final dist = (node.position - localPosition).distance;
      if (dist < 34.0) {
        return node;
      }
    }
    return null;
  }

  Future<void> _showCreateNodeDialog(Offset pos) async {
    final titleController = TextEditingController();
    final companyController = TextEditingController();
    String selectedCategory = 'idea';

    try {
      await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (stateCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: VelvetColors.surface(dialogCtx),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Row(
                children: [
                  const Icon(Icons.add_circle_outline_rounded, color: VelvetColors.coralPeach, size: 22),
                  const SizedBox(width: 8),
                  Text('Create Node', style: TextStyle(fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context))),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      decoration: InputDecoration(
                        labelText: 'Node Type',
                        filled: true,
                        fillColor: VelvetColors.cardSurface(context),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'idea', child: Text('Idea')),
                        DropdownMenuItem(value: 'project', child: Text('Project')),
                        DropdownMenuItem(value: 'research', child: Text('Research Paper')),
                        DropdownMenuItem(value: 'job', child: Text('Job Application')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedCategory = val;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: selectedCategory == 'job' ? 'Role Title' : 'Title / Content',
                        hintText: selectedCategory == 'job' ? 'e.g. Flutter Engineer' : 'Enter details...',
                        filled: true,
                        fillColor: VelvetColors.cardSurface(context),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    if (selectedCategory == 'job') ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: companyController,
                        decoration: InputDecoration(
                          labelText: 'Company Name',
                          hintText: 'e.g. Google',
                          filled: true,
                          fillColor: VelvetColors.cardSurface(context),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: VelvetColors.clayTan)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.coralPeach,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  ),
                  onPressed: () async {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;

                    if (_isVirtualEnv) {
                      final tempId = DateTime.now().millisecondsSinceEpoch % 1000000;
                      Color nodeColor = VelvetColors.periwinkle;
                      if (selectedCategory == 'project') nodeColor = VelvetColors.coralPeach;
                      if (selectedCategory == 'research') nodeColor = const Color(0xFFFFD4C2);
                      if (selectedCategory == 'job') nodeColor = VelvetColors.mint;

                      final newNode = GraphNode(
                        id: tempId,
                        label: title,
                        category: selectedCategory,
                        position: pos,
                        color: nodeColor,
                      );
                      setState(() {
                        _nodes.add(newNode);
                        _selectedNode = newNode;
                      });
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      if (mounted) {
                        GlassSnackBar.show(context, '[Sandbox] Virtual node created (isolated from tabs)!');
                      }
                      return;
                    }

                    final db = ref.read(requiredDatabaseProvider);
                    if (selectedCategory == 'idea') {
                      await db.into(db.ideas).insert(IdeasCompanion.insert(
                        content: title,
                        category: 'general',
                      ));
                    } else if (selectedCategory == 'project') {
                      await db.into(db.projects).insert(ProjectsCompanion.insert(
                        name: title,
                        status: 'IDEATE',
                        priority: 'MEDIUM',
                      ));
                    } else if (selectedCategory == 'research') {
                      await db.into(db.researchPapers).insert(ResearchPapersCompanion.insert(
                        title: title,
                        status: 'Researching',
                      ));
                    } else if (selectedCategory == 'job') {
                      final company = companyController.text.trim();
                      await db.into(db.jobApplications).insert(JobApplicationsCompanion.insert(
                        company: company.isEmpty ? 'Unknown' : company,
                        role: title,
                        status: 'Outreach Sent',
                      ));
                    }

                    if (dialogCtx.mounted) {
                      Navigator.pop(dialogCtx);
                    }
                    await _initializeGraph();
                    ref.invalidate(dbStatsProvider);
                    if (mounted) {
                      GlassSnackBar.show(context, 'Node added to workspace graph!');
                    }
                  },
                  child: const Text('Create Node', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
    } finally {
      titleController.dispose();
      companyController.dispose();
    }
  }

  Future<void> _promptAndLinkNodes(GraphNode source, GraphNode target) async {
    GraphNode? projectNode;
    GraphNode? relatedNode;

    if (source.category == 'project') {
      projectNode = source;
      relatedNode = target;
    } else if (target.category == 'project') {
      projectNode = target;
      relatedNode = source;
    }

    if (projectNode == null || relatedNode == null) {
      showGlassErrorSnackBar(
        context,
        message: 'Connections must link to a Project.',
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: VelvetColors.surface(context),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Establish Connection', style: TextStyle(fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context))),
          content: Text(
            'Link "${relatedNode!.label}" to Project "${projectNode!.label}"?',
            style: TextStyle(color: VelvetColors.textPrimary(context)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel', style: TextStyle(color: VelvetColors.clayTan)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: VelvetColors.coralPeach,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm Link'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      if (!_isVirtualEnv) {
        final db = ref.read(requiredDatabaseProvider);
        final cat = relatedNode.category;
        final pId = projectNode.id;
        final rId = relatedNode.id;

        if (cat == 'idea') {
          await (db.update(db.projects)..where((t) => t.id.equals(pId))).write(
            ProjectsCompanion(originIdeaId: Value(rId)),
          );
        } else if (cat == 'research') {
          await (db.update(db.researchPapers)..where((t) => t.id.equals(rId))).write(
            ResearchPapersCompanion(projectId: Value(pId)),
          );
        } else if (cat == 'job') {
          await (db.update(db.jobApplications)..where((t) => t.id.equals(rId))).write(
            JobApplicationsCompanion(projectId: Value(pId)),
          );
        }
      }

      // Add link in-place — do NOT call _initializeGraph() which would drop nodes
      // that were visually present before the link was created.
      setState(() {
        _links.add(GraphLink(
          source: projectNode!,
          target: relatedNode!,
          isStrong: true,
        ));
      });
      if (mounted) {
        showGlassSnackBar(
          context,
          message: _isVirtualEnv
              ?'[Sandbox] Virtual link connected (isolated from real workspace)'
              : 'Connected"${relatedNode.label}" → "${projectNode.label}" ',
        );
      }
    }
  }

  // Daily recommendation provider
  final priorityRecommendationProvider = FutureProvider<String>((ref) async {
    final db = ref.watch(requiredDatabaseProvider);
    final projects = await db.select(db.projects).get();
    final papers = await db.select(db.researchPapers).get();
    final jobs = await db.select(db.jobApplications).get();

    final activeProj = projects.where((p) => p.status == 'DEVELOP' || p.status == 'TEST').map((p) => p.name).join(', ');
    final stalledPapers = papers.where((p) => p.status != 'Published' && p.status != 'Rejected').map((p) => p.title).join(', ');
    final overdueJobs = jobs.where((j) => j.status == 'Applied' || j.status == 'Outreach Sent').map((j) => '${j.role} @ ${j.company}').join(', ');

    final summary = 'Active Projects: $activeProj. Papers in Progress: $stalledPapers. Active Job Hunts: $overdueJobs.';
    final agent = ref.read(recommenderAgentProvider);
    return agent.getWorkspaceRecommendation(summary);
  });

  Widget _buildCustomHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        border: Border(
          bottom: BorderSide(
            color: VelvetColors.border(context).withValues(alpha: 0.5),
            width: 1.0,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Back button, Title & Hub icon, Mitnick AI
          Row(
            children: [
              // Back Button
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VelvetColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: VelvetColors.textPrimary(context),
                    size: 16,
                  ),
                ),
                onPressed: () => context.safePop(fallback: '/ideas'),
              ),
              const SizedBox(width: 10),
              // Icon + Title
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: VelvetColors.periwinkle.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.hub_outlined, color: VelvetColors.periwinkle, size: 18),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'How Everything Connects',
                        style: TextStyle(
                          fontFamily: GoogleFonts.ubuntu().fontFamily,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(context),
                          fontSize: 16.5,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              // Mitnick AI Button
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.smart_toy_rounded, color: VelvetColors.coralPeach, size: 17),
                ),
                tooltip: 'Mitnick AI',
                onPressed: () {
                  ref.read(hapticServiceProvider).lightTap();
                  context.push('/mitnick');
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Row 2: Reload pill, Delete pill, and Explore/Safe Mode Switch
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Action Pills (Reload & Delete)
              Row(
                children: [
                  // ↺ Reload Graph Pill
                  GestureDetector(
                    onTap: _confirmResetGraph,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.5)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh_rounded, size: 14, color: VelvetColors.periwinkle),
                          SizedBox(width: 5),
                          Text(
                            'Reload Graph',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.periwinkle),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Delete Node Pill
                  if (_selectedNode != null) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _deleteSelectedNode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 14, color: Colors.redAccent),
                            SizedBox(width: 5),
                            Text(
                              'Delete Node',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              // Right: Explore / Safe mode toggle
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: const Text('What is Explore mode?', style: TextStyle(fontWeight: FontWeight.bold)),
                          content: const Text(
                            'In Explore mode, you can draw connections and try out ideas freely.\n\nNothing you do here affects your real projects, ideas or research — it\'s a safe space to think.',
                            style: TextStyle(fontSize: 13.5, height: 1.5),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it')),
                          ],
                        ),
                      );
                    },
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: VelvetColors.periwinkle.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isVirtualEnv ? 'Explore' : 'Safe',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _isVirtualEnv ? Colors.amber.shade700 : VelvetColors.periwinkle,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Transform.scale(
                    scale: 0.85,
                    child: Switch(
                      value: _isVirtualEnv,
                      onChanged: (val) {
                        ref.read(hapticServiceProvider).selectionClick();
                        setState(() => _isVirtualEnv = val);
                        GlassSnackBar.show(
                          context,
                          val
                              ?'Explore mode — try connections freely'
                              : 'Safe mode — changes sync to your workspace',
                        );
                      },
                      activeThumbColor: Colors.amber.shade700,
                      activeTrackColor: Colors.amber.withValues(alpha: 0.4),
                      inactiveThumbColor: VelvetColors.periwinkle,
                      inactiveTrackColor: VelvetColors.periwinkle.withValues(alpha: 0.3),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Reactive synchronization: when ideas or sovereign status changes,
    // automatically re-initialize the graph to purge any sovereign ideas immediately.
    ref.listen(ideasStreamProvider, (_, __) {
      if (mounted && !_isVirtualEnv) {
        _initializeGraph();
      }
    });
    ref.listen(sovereignIdeasProvider, (_, __) {
      if (mounted && !_isVirtualEnv) {
        _initializeGraph();
      }
    });

    return Scaffold(
      backgroundColor: VelvetColors.surface(context),
      body: SafeArea(
        child: Column(
          children: [
            _buildCustomHeader(context),
            Expanded(child: _buildGraphTab()),
          ],
        ),
      ),
    );
  }


  Widget _buildGraphTab() {
    final isEmpty = _nodes.isEmpty;

    return Stack(
      children: [
        // Graph canvas or empty state
        isEmpty ? _buildEmptyState() : GestureDetector(
          onPanStart: (details) {
            final node = _getNodeAt(details.localPosition);
            if (node != null) {
              setState(() {
                _draggedNode = node;
                _selectedNode = node;
              });
            }
          },
          onPanUpdate: (details) {
            if (_draggedNode != null) {
              setState(() {
                _draggedNode!.position += details.delta;
              });
            }
          },
          onPanEnd: (_) async {
            if (_draggedNode != null) {
              GraphNode? targetNode;
              for (final node in _nodes) {
                if (node.id != _draggedNode!.id || node.category != _draggedNode!.category) {
                  final distance = (node.position - _draggedNode!.position).distance;
                  if (distance < 48.0) {
                    targetNode = node;
                    break;
                  }
                }
              }

              if (targetNode != null) {
                await _promptAndLinkNodes(_draggedNode!, targetNode);
              }
            }
            setState(() {
              _draggedNode = null;
            });
          },
          onTapDown: (details) {
            final node = _getNodeAt(details.localPosition);
            setState(() {
              _selectedNode = node;
            });
          },
          onDoubleTap: () {},
          onDoubleTapDown: (details) {
            _showCreateNodeDialog(details.localPosition);
          },
          child: Container(
            color: Colors.transparent,
            width: double.infinity,
            height: double.infinity,
            child: CustomPaint(
              painter: WorkspaceGraphPainter(nodes: _nodes, links: _links, selectedNode: _selectedNode),
            ),
          ),
        ),

        // Quick Node Creation Floating Action Bar
        Positioned(
          top: 14,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GlassContainer(
                borderRadius: 14,
                blurSigma: 12,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isVirtualEnv ? Icons.science_outlined : Icons.touch_app_rounded,
                      size: 14,
                      color: _isVirtualEnv ? Colors.amber.shade700 : VelvetColors.coralPeach,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isVirtualEnv
                          ?'Sandbox (Isolated) • Double-tap to add'
                          : 'Live Workspace • Double-tap to add',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: _isVirtualEnv ? Colors.amber.shade800 : VelvetColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isVirtualEnv ? Colors.amber.shade700 : VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                icon: const Icon(Icons.add, size: 15),
                label: Text(
                  _isVirtualEnv ? '+ Virtual' : '+ Node',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _showCreateNodeDialog(const Offset(190, 200)),
              ),
            ],
          ),
        ),
        // Legend bar — bottom above node card
        if (!isEmpty)
          Positioned(
            bottom: _selectedNode != null ? 180 : 16,
            left: 16,
            child: _buildLegendBar(context),
          ),

        // Help FAB
        Positioned(
          bottom: _selectedNode != null ? 190 : 26,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'graph_help',
            backgroundColor: VelvetColors.periwinkle,
            onPressed: () => _showGraphHelp(),
            child: const Icon(Icons.help_outline_rounded, color: Colors.white, size: 18),
          ),
        ),

        if (_selectedNode != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: GlassContainer(
              borderRadius: 24,
              blurSigma: 18,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _selectedNode!.color.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _selectedNode!.color.withValues(alpha: 0.6)),
                        ),
                        child: Text(
                          _selectedNode!.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: _selectedNode!.color == const Color(0xFFFFD4C2)
                                ? VelvetColors.textPrimary(context)
                                : _selectedNode!.color,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 18, color: VelvetColors.iconColor(context)),
                        onPressed: () => setState(() => _selectedNode = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedNode!.label,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.link_rounded, size: 16, color: VelvetColors.periwinkle),
                        label: const Text('Connect Node', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.periwinkle)),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: VelvetColors.periwinkle.withValues(alpha: 0.6)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        onPressed: () => _showConnectNodeSheet(_selectedNode!),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.bolt_rounded, color: VelvetColors.coralPeach, size: 16),
                        label: const Text('Ask AI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.coralPeach)),
                        onPressed: () => context.push('/mitnick'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VelvetColors.coralPeach,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                        onPressed: () {
                          final category = _selectedNode!.category;
                          final id = _selectedNode!.id;
                          if (category == 'project') {
                            context.push('/projects/$id');
                          } else if (category == 'research') {
                            context.push('/research/$id');
                          } else if (category == 'job') {
                            context.push('/jobs/$id');
                          } else {
                            context.go('/ideas');
                          }
                        },
                        child: const Text('Details →', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Connect Node Sheet ──────────────────────────────────────────────────────
  void _showConnectNodeSheet(GraphNode sourceNode) {
    final otherNodes = _nodes.where((n) => !(n.id == sourceNode.id && n.category == sourceNode.category)).toList();
    if (otherNodes.isEmpty) {
      showGlassSnackBar(context, message: 'Add another node first to create a link!');
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: VelvetColors.surface(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.link_rounded, color: VelvetColors.periwinkle, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Link "${sourceNode.label}" with:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: VelvetColors.textPrimary(context)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: otherNodes.length,
                  separatorBuilder: (_, __) => const Divider(height: 8),
                  itemBuilder: (context, i) {
                    final target = otherNodes[i];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: target.color.withValues(alpha: 0.3),
                        child: Text(target.category[0].toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: target.color)),
                      ),
                      title: Text(target.label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.textPrimary(context))),
                      subtitle: Text(target.category.toUpperCase(), style: TextStyle(fontSize: 10, color: VelvetColors.textSecondary(context))),
                      trailing: const Icon(Icons.add_link_rounded, size: 20, color: VelvetColors.coralPeach),
                      onTap: () {
                        Navigator.pop(ctx);
                        _promptAndLinkNodes(sourceNode, target);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Delete selected node ───────────────────────────────────────────────────
  Future<void> _deleteSelectedNode() async {
    if (_selectedNode == null) return;
    final node = _selectedNode!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VelvetColors.surface(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
          SizedBox(width: 8),
          Text('Delete Node', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
        content: Text('Remove "${node.label}" from the map?\n\nThis only removes it from the graph view — the original item stays in its tab.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _nodes.removeWhere((n) => n.id == node.id && n.category == node.category);
        _links.removeWhere((l) =>
          (l.source.id == node.id && l.source.category == node.category) ||
          (l.target.id == node.id && l.target.category == node.category));
        _selectedNode = null;
      });
      if (mounted) showGlassSnackBar(context, message: '"${node.label}"removed from map');
    }
  }

  // ── Reset entire graph ─────────────────────────────────────────────────────
  Future<void> _confirmResetGraph() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VelvetColors.surface(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.refresh_rounded, color: VelvetColors.periwinkle, size: 20),
          SizedBox(width: 8),
          Text('Reload Map', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
        content: const Text('Reload the map from scratch?\n\nAll bubbles will be re-fetched from your current data.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: VelvetColors.periwinkle, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reload'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() { _nodes.clear(); _links.clear(); _selectedNode = null; });
      await _initializeGraph();
      if (mounted) showGlassSnackBar(context, message: 'Graph map reloaded');
    }
  }

  // ── Empty State ────────────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.4), width: 2),
              ),
              child: const Icon(Icons.hub_outlined, size: 52, color: VelvetColors.periwinkle),
            ),
            const SizedBox(height: 20),
            Text(
              'Your Map is Empty',
              style: TextStyle(
                fontFamily: GoogleFonts.ubuntu().fontFamily,
                fontSize: 20, fontWeight: FontWeight.bold,
                color: VelvetColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Add ideas, projects, research, or job applications — they\'ll appear here as connected bubbles.\n\nDouble-tap anywhere to add a node, or drag two bubbles together to link them.',
              style: TextStyle(fontSize: 13, height: 1.5, color: VelvetColors.textSecondary(context)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.coralPeach,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Node', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  onPressed: () => _showCreateNodeDialog(const Offset(190, 200)),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: VelvetColors.periwinkle,
                    side: const BorderSide(color: VelvetColors.periwinkle),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Reload', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  onPressed: _initializeGraph,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Legend Bar ─────────────────────────────────────────────────────────────
  Widget _buildLegendBar(BuildContext context) {
    const items = [
      (label: 'Ideas', color: VelvetColors.periwinkle),
      (label: 'Projects', color: VelvetColors.coralPeach),
      (label: 'Research', color: Color(0xFFFFD4C2)),
      (label: 'Jobs', color: VelvetColors.mint),
    ];

    return GlassContainer(
      borderRadius: 12,
      blurSigma: 10,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: items.map((item) => Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 10, height: 10,
                decoration: BoxDecoration(color: item.color, shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text(item.label, style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w600,
                color: VelvetColors.textSecondary(context),
              )),
            ],
          ),
        )).toList(),
      ),
    );
  }

  // ── Graph Help Coach Mark ──────────────────────────────────────────────────
  void _showGraphHelp() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VelvetColors.surface(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(children: [
          const Icon(Icons.hub_outlined, color: VelvetColors.periwinkle, size: 22),
          const SizedBox(width: 8),
          Text('How This Map Works', style: TextStyle(
            fontFamily: GoogleFonts.ubuntu().fontFamily,
            fontWeight: FontWeight.bold, fontSize: 17,
            color: VelvetColors.textPrimary(ctx),
          )),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _helpRow('•', 'Tap a bubble', 'See its details and open it.'),
            _helpRow('•', 'Double-tap empty space', 'Create a new node on the map.'),
            _helpRow('LINK', 'Drag bubble near another', 'Draw a connection between them.'),
            _helpRow('UI', 'Colors', 'Periwinkle = Ideas · Coral = Projects · Peach = Research · Green = Jobs'),
            _helpRow('AI', 'Mitnick AI', 'Tap the robot icon to ask AI about any node.'),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: VelvetColors.periwinkle,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _helpRow(String emoji, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfessionalIcon(emoji, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(desc, style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context))),
            ],
          )),
        ],
      ),
    );
  }
}


// --- WorkspaceGraphPainter CustomPainter ------------------------------------
class WorkspaceGraphPainter extends CustomPainter {
  final List<GraphNode> nodes;
  final List<GraphLink> links;
  final GraphNode? selectedNode;

  WorkspaceGraphPainter({required this.nodes, required this.links, required this.selectedNode});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Paint Background grid
    final gridPaint = Paint()
      ..color = VelvetColors.clayTan.withValues(alpha: 0.15)
      ..strokeWidth = 1.0;
    for (double i = 0; i < size.width; i += 40.0) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double i = 0; i < size.height; i += 40.0) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), gridPaint);
    }

    // 2. Paint connections/links
    for (final link in links) {
      final linePaint = Paint()
        ..color = link.isStrong 
            ? VelvetColors.coralPeach.withValues(alpha: 0.40)
            : VelvetColors.periwinkle.withValues(alpha: 0.25)
        ..strokeWidth = link.isStrong ? 2.5 : 1.5;
      
      canvas.drawLine(link.source.position, link.target.position, linePaint);
    }

    // 3. Paint Nodes
    for (final node in nodes) {
      final isSelected = selectedNode != null && selectedNode!.id == node.id && selectedNode!.category == node.category;
      
      final nodePaint = Paint()
        ..color = node.color
        ..style = PaintingStyle.fill;

      // Glow effect if selected
      if (isSelected) {
        final glowPaint = Paint()
          ..color = VelvetColors.coralPeach.withValues(alpha: 0.4)
          ..style = PaintingStyle.fill
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
        canvas.drawCircle(node.position, 30.0, glowPaint);
      }

      // Draw different shapes based on category
      if (node.category == 'project') {
        // Rounded Rect for Projects
        final rect = Rect.fromCircle(center: node.position, radius: 22.0);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
        canvas.drawRRect(rrect, nodePaint);
      } else if (node.category == 'research') {
        // Hexagon for Research
        final path = Path()
          ..moveTo(node.position.dx, node.position.dy - 22.0)
          ..lineTo(node.position.dx + 20.0, node.position.dy - 10.0)
          ..lineTo(node.position.dx + 20.0, node.position.dy + 10.0)
          ..lineTo(node.position.dx, node.position.dy + 22.0)
          ..lineTo(node.position.dx - 20.0, node.position.dy + 10.0)
          ..lineTo(node.position.dx - 20.0, node.position.dy - 10.0)
          ..close();
        canvas.drawPath(path, nodePaint);
      } else {
        // Circle for Ideas and Jobs
        canvas.drawCircle(node.position, 20.0, nodePaint);
      }

      // Draw node label text
      final textPainter = TextPainter(
        text: TextSpan(
          text: node.label,
          style: TextStyle(
            color: node.color == const Color(0xFFFFD4C2) ? const Color(0xFF332211) : Colors.white,
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      
      textPainter.paint(
        canvas,
        node.position - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant WorkspaceGraphPainter oldDelegate) {
    return true;
  }
}
