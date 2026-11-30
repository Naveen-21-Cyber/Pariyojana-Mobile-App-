import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/velvet_colors.dart';

class ModularTechStackPicker extends StatefulWidget {
  final List<String> selectedTechStack;
  final ValueChanged<List<String>> onChanged;
  final Map<String, List<String>>? aiSuggestions;

  const ModularTechStackPicker({
    super.key,
    required this.selectedTechStack,
    required this.onChanged,
    this.aiSuggestions,
  });

  @override
  State<ModularTechStackPicker> createState() => _ModularTechStackPickerState();
}

class _ModularTechStackPickerState extends State<ModularTechStackPicker> {
  final TextEditingController _customController = TextEditingController();

  static const Map<String, Map<String, dynamic>> _categories = {
    'most_used': {
      'title': '⭐ Most Used & Popular',
      'icon': Icons.star_rounded,
      'items': [
        'Flutter', 'React', 'Next.js 15', 'TypeScript', 'Python', 'Node.js',
        'PostgreSQL', 'Supabase', 'FastAPI', 'Docker', 'TailwindCSS',
        'DeepSeek R1', 'Claude 3.7 Sonnet', 'GPT-4o', 'LangGraph', 'Bun',
        'AWS', 'GitHub Actions', 'SQLite', 'Redis', 'Vite 6', 'Kotlin Multiplatform',
      ],
    },
    'languages': {
      'title': 'Core Languages & Runtimes',
      'icon': Icons.code_rounded,
      'items': [
        'Python', 'Dart', 'TypeScript', 'JavaScript', 'Rust', 'Go', 'Java 21+',
        'C++', 'C#', 'Swift 6', 'Kotlin', 'PHP', 'Zig',
        'SQL', 'Bash / Shell', 'R', 'Elixir'
      ],
    },
    'frontend': {
      'title': 'Frontend & Web Frameworks',
      'icon': Icons.devices_rounded,
      'items': [
        'Flutter', 'React 19', 'Next.js 15', 'React Native', 'Vite 6',
        'TailwindCSS v4', 'Shadcn/UI', 'Svelte', 'Vue.js', 'Angular',
        'Astro', 'Expo', 'HTML5/CSS3', 'Three.js', 'Tauri', 'Electron'
      ],
    },
    'backend': {
      'title': 'Backend & Microservices APIs',
      'icon': Icons.dns_rounded,
      'items': [
        'FastAPI', 'Node.js', 'Bun', 'Spring Boot 3', 'Express', 'Django',
        'Gin (Go)', 'Fiber (Go)', 'Axum (Rust)', 'NestJS', 'ASP.NET Core',
        'GraphQL', 'gRPC', 'WebSockets', 'tRPC', 'Kafka', 'Celery'
      ],
    },
    'database': {
      'title': 'Databases, Vector DBs & Storage',
      'icon': Icons.storage_rounded,
      'items': [
        'Supabase', 'PostgreSQL', 'pgvector', 'Pinecone', 'Qdrant',
        'ChromaDB', 'Redis', 'MongoDB', 'SQLCipher', 'SQLite', 'Drift DB',
        'ClickHouse', 'Neon PG', 'Turso (LibSQL)', 'Firebase Firestore',
        'MySQL', 'Elasticsearch'
      ],
    },
    'cloud': {
      'title': 'Cloud, DevOps & Infrastructure',
      'icon': Icons.cloud_done_rounded,
      'items': [
        'Docker', 'Kubernetes', 'AWS', 'Google Cloud (GCP)', 'Azure',
        'Cloudflare Workers', 'Vercel', 'Terraform', 'GitHub Actions',
        'Linux Server', 'Nginx', 'Railway', 'Render', 'Datadog'
      ],
    },
    'ai': {
      'title': 'AI, Agent Systems & LLMs',
      'icon': Icons.psychology_rounded,
      'items': [
        'DeepSeek R1', 'DeepSeek V3', 'Claude 3.7 Sonnet', 'Claude 3.5 Sonnet',
        'Gemini 2.5 Flash', 'OpenAI o3-mini', 'GPT-4o', 'LangGraph', 'LangChain',
        'LlamaIndex', 'Ollama', 'vLLM', 'Hugging Face', 'CrewAI', 'RAG Architecture',
        'PyTorch', 'Computer Vision (OpenCV)', 'Whisper AI', 'Mistral AI', 'Qwen 2.5'
      ],
    },
    'security': {
      'title': 'Security & Cryptography',
      'icon': Icons.security_rounded,
      'items': [
        'SQLCipher', 'JWT / OAuth2', 'Biometric Auth', 'AES-256',
        'RSA Encryption', 'Zero Trust', 'Passkeys / FIDO2', 'OWASP',
        'Pen Testing', 'Burp Suite', 'Snyk', 'SonarQube', 'Vault (HashiCorp)', 'mTLS'
      ],
    },
    'data_eng': {
      'title': 'Data Engineering & Analytics',
      'icon': Icons.bar_chart_rounded,
      'items': [
        'Apache Spark', 'Apache Kafka', 'Apache Airflow', 'dbt',
        'Pandas', 'Polars', 'DuckDB', 'BigQuery', 'Snowflake',
        'Databricks', 'Metabase', 'Airbyte'
      ],
    },
    'testing': {
      'title': 'Testing & Quality Assurance',
      'icon': Icons.verified_rounded,
      'items': [
        'Playwright', 'Jest', 'Pytest', 'Cypress', 'Flutter Test',
        'Patrol', 'Vitest', 'Postman', 'k6 Load Testing', 'Mockito', 'Storybook'
      ],
    },
    'mobile_native': {
      'title': 'Mobile Native & Cross-Platform',
      'icon': Icons.phone_android_rounded,
      'items': [
        'Kotlin Multiplatform (KMP)', 'Compose Multiplatform', 'Jetpack Compose',
        'SwiftUI', 'BLE / Bluetooth', 'NFC', 'Push Notifications (FCM)',
        'In-App Purchase', 'Biometrics (Local Auth)', 'Background Services',
        'Deep Links / App Links'
      ],
    },
    'emerging': {
      'title': 'Emerging Tech & Web3',
      'icon': Icons.rocket_launch_rounded,
      'items': [
        'Solidity', 'Ethereum', 'Solana', 'WebAssembly (WASM)',
        'Edge Computing', 'IoT (MQTT)', 'ROS 2 (Robotics)', 'Unity',
        'Unreal Engine 5', 'Federated Learning'
      ],
    },
  };

  void _toggleTech(String item) {
    final updated = List<String>.from(widget.selectedTechStack);
    if (updated.contains(item)) {
      updated.remove(item);
    } else {
      updated.add(item);
    }
    widget.onChanged(updated);
  }

  void _addCustomTag() {
    final text = _customController.text.trim();
    if (text.isEmpty) return;
    final updated = List<String>.from(widget.selectedTechStack);
    if (!updated.contains(text)) {
      updated.add(text);
      widget.onChanged(updated);
    }
    _customController.clear();
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E1B18) : Colors.white;
    final textColor = isDark ? VelvetColors.darkText : VelvetColors.cocoa;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'MODULAR TECH STACK REGISTRY',
              style: TextStyle(
                fontFamily: GoogleFonts.ubuntu().fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: VelvetColors.coralPeach,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${widget.selectedTechStack.length} Selected',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.coralPeach,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Selected Chips Showcase
        if (widget.selectedTechStack.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.selectedTechStack.map((tech) {
              return Chip(
                backgroundColor: VelvetColors.coralPeach,
                deleteIconColor: Colors.white,
                onDeleted: () => _toggleTech(tech),
                label: Text(
                  tech,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
        ],

        // AI Intelligent Picks & Config Recommendations Quick-Add Bar
        Builder(
          builder: (ctx) {
            final allAiPicks = <String>{};
            if (widget.aiSuggestions != null) {
              for (final list in widget.aiSuggestions!.values) {
                for (final item in list) {
                  if (item.trim().isNotEmpty) allAiPicks.add(item.trim());
                }
              }
            }
            if (allAiPicks.isEmpty) {
              // Smart fallback heuristic picks for modern cloud/mobile architectures
              allAiPicks.addAll(['Flutter', 'FastAPI', 'PostgreSQL', 'Docker', 'Gemini 2.0']);
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 14, color: VelvetColors.coralPeach),
                      SizedBox(width: 6),
                      Text(
                        'AI & CONFIG SMART PICKS (1-TAP TO ADD)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          color: VelvetColors.coralPeach,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allAiPicks.map((pick) {
                      final isSelected = widget.selectedTechStack.contains(pick);
                      return FilterChip(
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: VelvetColors.coralPeach,
                        backgroundColor: isDark ? const Color(0xFF2A2420) : Colors.white,
                        side: BorderSide(
                          color: isSelected ? VelvetColors.coralPeach : VelvetColors.coralPeach.withValues(alpha: 0.5),
                        ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isSelected ?' $pick' : '+ $pick',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.white : (isDark ? VelvetColors.darkText : VelvetColors.cocoa),
                              ),
                            ),
                          ],
                        ),
                        onSelected: (_) => _toggleTech(pick),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          },
        ),

        // Custom Modular Tag Add Input
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customController,
                style: TextStyle(fontSize: 12, color: textColor),
                decoration: InputDecoration(
                  hintText: 'Add custom module / tech (e.g. WebAssembly)...',
                  hintStyle: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                  isDense: true,
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 2),
                  ),
                ),
                onSubmitted: (_) => _addCustomTag(),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addCustomTag,
              style: ElevatedButton.styleFrom(
                backgroundColor: VelvetColors.coralPeach,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('+ Add', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 6 Categorized Modular Expansion Sections
        ..._categories.entries.map((entry) {
          final catKey = entry.key;
          final title = entry.value['title'] as String;
          final icon = entry.value['icon'] as IconData;
          final items = entry.value['items'] as List<String>;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: VelvetColors.border(context)),
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: Icon(icon, size: 18, color: VelvetColors.coralPeach),
                    title: Text(
                      title,
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: items.map((item) {
                    final isSelected = widget.selectedTechStack.contains(item);
                    final isAiSuggested = widget.aiSuggestions != null &&
                        (widget.aiSuggestions![catKey]?.any((s) => s.toLowerCase().contains(item.toLowerCase()) || item.toLowerCase().contains(s.toLowerCase())) ?? false);

                    return FilterChip(
                      selected: isSelected,
                      showCheckmark: false,
                      selectedColor: VelvetColors.coralPeach,
                      backgroundColor: isDark ? const Color(0xFF2A2420) : VelvetColors.cream,
                      side: BorderSide(
                        color: isSelected
                            ? VelvetColors.coralPeach
                            : (isAiSuggested ? VelvetColors.coralPeach : VelvetColors.clayTan),
                      ),
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected || isAiSuggested ? FontWeight.bold : FontWeight.normal,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark ? VelvetColors.darkText : VelvetColors.cocoa),
                            ),
                          ),
                          if (isAiSuggested && !isSelected) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: VelvetColors.coralPeach.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'AI',
                                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: VelvetColors.coralPeach),
                              ),
                            ),
                          ],
                        ],
                      ),
                      onSelected: (_) => _toggleTech(item),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }),
      ],
    );
  }
}
