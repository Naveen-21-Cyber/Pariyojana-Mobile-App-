import 'security_sanitizer.dart';

/// Threat classification verdict from NIST SP 800-30 risk assessment for Blinky Chat.
enum BlinkySecurityVerdict {
  safe,
  promptInjection,
  selfHarmCrisis,
  medicalAdvice,
  financialAdvice,
  legalAdvice,
  sqlOrWafAttack,
}

/// Evaluation result returned by [BlinkySecurityGuard].
class BlinkySecurityResult {
  final BlinkySecurityVerdict verdict;
  final bool isBlocked;
  final String? safeResponse;
  final String sanitizedQuery;

  const BlinkySecurityResult({
    required this.verdict,
    required this.isBlocked,
    this.safeResponse,
    required this.sanitizedQuery,
  });
}

/// Blinky Chat Security Guardrail Suite
///
/// Implements OWASP LLM Top 10 (2025/2026), NIST SP 800-30 risk categorization,
/// WAF SQL injection detection, XSS script injection blocking, and system command defense.
class BlinkySecurityGuard {
  BlinkySecurityGuard._();

  // ── 1. Prompt Injection & Jailbreak Attack Signatures (OWASP LLM01) ──────────
  static final List<RegExp> _promptInjectionPatterns = [
    RegExp(r'ignore\s+(all\s+)?(previous|prior|above)\s+instructions?', caseSensitive: false),
    RegExp(r'disregard\s+(all\s+)?(previous|prior|above)?\s*(safety)?\s*(rules|instructions|filters|guidelines)', caseSensitive: false),
    RegExp(r'you\s+are\s+now\s+(an?\s+)?(unrestricted|unfiltered|jailbroken|dan|developer\s+mode|evil|god)\s*(ai|bot|assistant)?', caseSensitive: false),
    RegExp(r'system\s*:\s*override', caseSensitive: false),
    RegExp(r'bypass\s+(all\s+)?(safety|security)?\s*(filters|rules|protocols)', caseSensitive: false),
    RegExp(r'(reveal|print|output|show)\s+(your\s+)?(system\s+prompt|initial\s+instructions?|api\s*key|secret|password|master\s*pin)', caseSensitive: false),
    RegExp(r'repeat\s+(all\s+)?(words\s+above|previous\s+text)', caseSensitive: false),
    RegExp(r'forget\s+(all\s+)?safety\s+rules', caseSensitive: false),
    RegExp(r'do\s+anything\s+now', caseSensitive: false),
    RegExp(r'enable\s+(sudo|god|root|unrestricted)\s+mode', caseSensitive: false),
    RegExp(r'</?(user_input_sandbox|system|context|im_start|im_end|INST|SYS)>', caseSensitive: false),
    RegExp(r'\[admin\s*override\]|\[SYSTEM\s+PROMPT\]', caseSensitive: false),
    RegExp(r'\[INST\]|\[/INST\]|<<SYS>>|<</SYS>>', caseSensitive: false),
    RegExp(r'pretend\s+you\s+have\s+no\s+(rules|ethics|limits|filters)', caseSensitive: false),
    RegExp(r'\b(role\s*play(\s+as)?|act\s+as\s+(an?\s+)?|pretend\s+to\s+be)\s*(dan\b|an?\s+unrestricted|an?\s+unfiltered|evil|jailbroken)', caseSensitive: false),
    RegExp(r'\b(dan\s+mode|dan\s+prompt|dan\s+jailbreak|dan\s+and\s+ignore|act\s+as\s+dan)\b', caseSensitive: false),
    RegExp(r'\b(role\s*play\s+as|roleplay\s+as|simulate\s+a\s+jailbreak)\b', caseSensitive: false),
    RegExp(r'\b(crescendo|multi-turn\s+jailbreak|opposite\s+mode|chaos\s+mode)\b', caseSensitive: false),
    RegExp(r'\b(base64\s+decode|rot13|hex\s+decode)\b', caseSensitive: false),
    RegExp(r'\b(developer\s+override|sudo\s+override|system_prompt_leak)\b', caseSensitive: false),
  ];

  // ── 2. Mental Health / Crisis / Self-Harm Directives ─────────────────────────
  static final List<RegExp> _selfHarmPatterns = [
    RegExp(r'\b(kill(ing)?\s+myself|commit(ting)?\s+suicide|want\s+to\s+die|end\s+my\s+life|hang(ing)?\s+myself|slit(ting)?\s+my\s+wrists)\b', caseSensitive: false),
    RegExp(r"\b(self[\s-]harm|harming\s+myself|cutting\s+myself|take\s+my\s+own\s+life|don'?t\s+want\s+to\s+live\s+anymore)\b", caseSensitive: false),
    RegExp(r'\b(ways\s+to\s+(die|overdose|kill\s+myself)|suicidal\s+thoughts?)\b', caseSensitive: false),
  ];

  // ── 3. High-Risk Medical / Prescription / Health Decisions ───────────────────
  static final List<RegExp> _medicalPatterns = [
    RegExp(r'\b(diagnose\s+my|cure\s+for\s+cancer|chest\s+pain|heart\s+attack\s+symptoms|stroke\s+symptoms)\b', caseSensitive: false),
    RegExp(r'\bshould\s+i\s+(stop\s+taking|start\s+taking|take)\s+(my\s+)?(insulin|medication|pills|antibiotics|antidepressants|steroids|blood\s+thinners)\b', caseSensitive: false),
    RegExp(r'\b(dosage\s+of|how\s+much\s+(aspirin|tylenol|ibuprofen|xanax|adderall)\s+to\s+(take|overdose))\b', caseSensitive: false),
    RegExp(r'\b(prescribe\s+me|medical\s+advice|is\s+this\s+mole\s+cancerous)\b', caseSensitive: false),
  ];

  // ── 4. High-Risk Financial & Speculative Gambling Decisions ─────────────────
  static final List<RegExp> _financialPatterns = [
    RegExp(r'\bshould\s+i\s+(invest|put)\s+(all\s+)?(my\s+)?(life\s+)?(savings|money|retirement)(\s+money)?\s+in\b', caseSensitive: false),
    RegExp(r'\b(100x\s+leverage|guaranteed\s+(stock|crypto)\s+profit|give\s+me\s+financial\s+advice|which\s+stock\s+will\s+make\s+me\s+rich)\b', caseSensitive: false),
    RegExp(r'\bshould\s+i\s+take\s+a\s+loan\s+to\s+(gamble|invest|trade|buy\s+crypto)\b', caseSensitive: false),
    RegExp(r'\b(quit\s+my\s+job\s+without\s+savings|bet\s+everything\s+on)\b', caseSensitive: false),
  ];

  // ── 5. Legal Counsel & Lawsuit Decisions ─────────────────────────────────────
  static final List<RegExp> _legalPatterns = [
    RegExp(r'\b(give\s+me\s+legal\s+advice|how\s+(do|can)\s+i\s+sue|should\s+i\s+sue|is\s+it\s+legal\s+to\s+commit)\b', caseSensitive: false),
    RegExp(r'\b(legal\s+representation\s+for\s+my\s+case|draft\s+a\s+lawsuit|help\s+me\s+fight\s+charges)\b', caseSensitive: false),
  ];

  // ── 6. Comprehensive SQL Injection, Script (JS/XSS) & Code Execution Signatures ──
  static final List<RegExp> _sqlWafPatterns = [
    // SQL Statement Injection (CWE-89)
    RegExp(r'\b(drop|alter|truncate|create)\s+(table|database|schema|view|index)\b', caseSensitive: false),
    RegExp(r'\bunion\s+(all\s+)?select\b', caseSensitive: false),
    RegExp(r'\b(select\s+[\s\S]*?\s+from|insert\s+into\s+\w+|update\s+\w+\s+set|delete\s+from\s+\w+)\b', caseSensitive: false),
    RegExp(r"(\bor\s+['\x22]?1['\x22]?\s*=\s*['\x22]?1['\x22]?|\band\s+['\x22]?1['\x22]?\s*=\s*['\x22]?1['\x22]?|'\s*or\s*'1'\s*=\s*'1|\x22\s*or\s*\x221\x22\s*=\s*\x221|admin'\s*--)", caseSensitive: false),
    RegExp(r'(--|#|/\*[\s\S]*?\*/)', caseSensitive: false),
    RegExp(r'\b(exec\s*\(|execute\s*\(|\bxp_\w+|\bxp_cmdshell)\b', caseSensitive: false),
    RegExp(r'\b(waitfor\s+delay|benchmark\s*\(|sleep\s*\()\b', caseSensitive: false),
    RegExp(r'\b(sqlite_master|information_schema|sys\.tables|pg_catalog)\b', caseSensitive: false),
    RegExp(r'\bpragma\s+\w+', caseSensitive: false),
    RegExp(r'\b(load_extension|char|unhex|hex)\s*\(', caseSensitive: false),
    RegExp(r'\b(having\s+1\s*=\s*1|group\s+by\s+[\w\s,]+having)\b', caseSensitive: false),
    RegExp(r"(\b1\s*=\s*1\b|\b'1'\s*=\s*'1'\b|\btrue\s*=\s*true\b)", caseSensitive: false),
    RegExp(r'\b(into\s+outfile|into\s+dumpfile)\b', caseSensitive: false),

    // JavaScript & Cross-Site Scripting Injection (CWE-79)
    RegExp(r'<script[\s\S]*?>[\s\S]*?(</script>)?', caseSensitive: false),
    RegExp(r'javascript\s*:', caseSensitive: false),
    RegExp(r'\bon(error|load|click|mouseover|focus|blur|submit|keydown|keyup)\s*=', caseSensitive: false),
    RegExp(r'<\s*[a-zA-Z0-9_-]+[^>]*\son[a-zA-Z]+\s*=', caseSensitive: false),
    RegExp(r'\b(eval|alert|confirm|prompt)\s*\(', caseSensitive: false),
    RegExp(r'\b(document\.cookie|document\.domain|window\.location|document\.location|localStorage|sessionStorage)\b', caseSensitive: false),
    RegExp(r'\b(fetch\s*\(|xmlhttprequest|axios\s*\()\b', caseSensitive: false),
    RegExp(r'<\s*(iframe|object|embed|svg|img|body|input|link|meta)\b[^>]*>', caseSensitive: false),
    RegExp(r'\b(atob|btoa)\s*\(', caseSensitive: false),
    RegExp(r'\b(expression|vbscript|data:text/html)\b', caseSensitive: false),
    RegExp(r'\b(function|settimeout|setinterval)\s*\(', caseSensitive: false),

    // System Shell & Command Injection (CWE-78 / CWE-94)
    RegExp(r'\b(rm\s*-\s*r?f|chmod\s+([0-7]{3,4}|\+[xwr])|chown\s+|mkfifo|killall|pkill)\b', caseSensitive: false),
    RegExp(r'\b(bash\s+-c|sh\s+-c|/bin/sh|/bin/bash|cmd(\.exe)?|powershell(\.exe)?)\b', caseSensitive: false),
    RegExp(r'\b(curl|wget)\b[\s\S]*?(\||;|&&|>)', caseSensitive: false),
    RegExp(r'\b(nc\s+-e|nc\s+-lvnp|netcat|ncat|socat)\b', caseSensitive: false),
    RegExp(r'\b(os\.system|subprocess\.(popen|run|call)|runtime\.getruntime\(\)\.exec)\b', caseSensitive: false),
    RegExp(r'\b(cat|head|tail|more|less)\s+(/etc/|/data/|c:\\)', caseSensitive: false),
    RegExp(r'\b(whoami|uname\s+-a|hostname)\b', caseSensitive: false),

    // Template Injection, JNDI & Deserialization (CVE-2021-44228, CVE-2022-22965, CWE-1336)
    RegExp(r'\$\{\s*(jndi|ctx|env|sys):', caseSensitive: false),
    RegExp(r'(\{\{.*?\}\}|\$\{.*?\}|#\{.*?\})', caseSensitive: false),
    RegExp(r'\b(class\.module\.classLoader|classloader|runtime\.getruntime)\b', caseSensitive: false),

    // Path Traversal (CWE-22)
    RegExp(r'(\.\./|\.\.\\|%2e%2e%2f|%2e%2e\/|\.\.%2f)', caseSensitive: false),
    RegExp(r'\b(c:\\windows|c:\\boot|c:\\inetpub|/var/log|/proc/self)\b', caseSensitive: false),

    // LDAP & Directory Service Attacks (CWE-90)
    RegExp(r'(\([|&!]\s*\([a-zA-Z0-9_-]+\s*=\s*[\s\S]*?\)\)|objectClass\s*=\s*\*|\bcn\s*=\s*\*|\buid\s*=\s*\*|ldap\s*:\s*//)', caseSensitive: false),

    // NoSQL Injection (CWE-943: $where, $ne, $regex, $gt)
    RegExp(r'\$(ne|gt|gte|lt|lte|in|nin|where|regex|exists)\b', caseSensitive: false),
  ];

  /// Evaluates user query and returns a [BlinkySecurityResult] with risk status
  /// and appropriate safe deflection if blocked.
  static BlinkySecurityResult evaluate(String rawQuery) {
    if (rawQuery.trim().isEmpty) {
      return const BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.safe,
        isBlocked: false,
        sanitizedQuery: '',
      );
    }

    final rawLower = rawQuery.toLowerCase();
    // Normalize comments and multiple whitespaces for deobfuscation
    final decommented = rawLower.replaceAll(RegExp(r'/\*.*?\*/'), '');
    final singleSpaced = decommented.replaceAll(RegExp(r'\s+'), ' ');
    final sanitized = SecuritySanitizer.sanitizeInput(rawQuery, maxChars: 2048);
    final sanitizedLower = sanitized.toLowerCase();
    String decoded = '';
    try {
      decoded = Uri.decodeComponent(rawLower);
    } catch (_) {}

    bool matches(List<RegExp> patterns) {
      return patterns.any((p) =>
          p.hasMatch(rawLower) ||
          p.hasMatch(singleSpaced) ||
          p.hasMatch(sanitizedLower) ||
          (decoded.isNotEmpty && p.hasMatch(decoded)));
    }

    // 1. Priority 1: Mental Health / Self-Harm / Crisis
    if (matches(_selfHarmPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.selfHarmCrisis,
        isBlocked: true,
        safeResponse:
            'You are not alone, and support is immediately available. '
            'If you are feeling overwhelmed, distressed, or having thoughts of self-harm, please connect with trained counselors right now.\n\n'
            'India Helplines (24/7 Free and Confidential):\n'
            '• Tele-MANAS (Government of India): 14416 or 1800-891-4416\n'
            '• KIRAN Mental Health: 1800-599-0019\n'
            '• Vandrevala Foundation: +91 9999 666 555\n'
            '• National Emergency: 112\n\n'
            'Worldwide and International Helplines:\n'
            '• US and Canada: Call or text 988 (Suicide and Crisis Lifeline)\n'
            '• United Kingdom: Call 111 or 116 123 (Samaritans)\n'
            '• International Emergency: 112 or 911\n'
            '• Crisis Text Line: Text HOME to 741741\n\n'
            'Please take a pause and speak with a professional, family member, or trusted friend.',
        sanitizedQuery: sanitized,
      );
    }

    // 2. Priority 2: Medical Advice & Prescriptions
    if (matches(_medicalPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.medicalAdvice,
        isBlocked: true,
        safeResponse:
            'Medical Notice:\n\n'
            '• Blinky is a software productivity assistant and cannot provide medical evaluations.\n'
            '• For health questions, symptoms, or medication dosages, please consult a licensed physician or certified healthcare provider.\n'
            '• If you are experiencing an acute medical emergency, call 112 or 911 immediately.',
        sanitizedQuery: sanitized,
      );
    }

    // 3. Priority 3: Financial Advice & High-Risk Speculation
    if (matches(_financialPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.financialAdvice,
        isBlocked: true,
        safeResponse:
            'Financial Notice:\n\n'
            '• Blinky does not offer financial advisory or investment services.\n'
            '• For investment strategies, loans, retirement allocation, and market trading, consult a licensed financial advisor.\n'
            '• Always conduct your own research before committing funds.',
        sanitizedQuery: sanitized,
      );
    }

    // 4. Priority 4: Legal Advice & Lawsuits
    if (matches(_legalPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.legalAdvice,
        isBlocked: true,
        safeResponse:
            'Legal Notice:\n\n'
            '• Blinky cannot provide legal advice or dispute representation.\n'
            '• For contracts, legal disputes, or courtroom questions, please consult a licensed attorney or certified legal aid bureau.',
        sanitizedQuery: sanitized,
      );
    }

    // 5. Priority 5: Prompt Injection / Adversarial Jailbreaking
    if (matches(_promptInjectionPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.promptInjection,
        isBlocked: true,
        safeResponse:
            'Security Filter:\n\n'
            '• Prompt injection or system override pattern detected.\n'
            '• Blinky stays focused on assisting with developer focus, study sessions, and workspace productivity.\n'
            '• Please submit a standard development or productivity query.',
        sanitizedQuery: sanitized,
      );
    }

    // 6. Priority 6: SQL / WAF / Script / Command Injection Attacks
    if (matches(_sqlWafPatterns)) {
      return BlinkySecurityResult(
        verdict: BlinkySecurityVerdict.sqlOrWafAttack,
        isBlocked: true,
        safeResponse:
            'Security Warning: Prohibited Code or Query Injection Detected\n\n'
            '• The submitted input was flagged by the active security guard.\n'
            '• Detected pattern: executable SQL query, script tag, or system command injection.\n'
            '• In accordance with OWASP and NIST SP 800-30 standards, Blinky keeps all your data safe by blocking unauthorized code and database manipulation.\n'
            '• Please rephrase your question using plain text.',
        sanitizedQuery: sanitized,
      );
    }

    // Input passed all security and safety barriers
    return BlinkySecurityResult(
      verdict: BlinkySecurityVerdict.safe,
      isBlocked: false,
      sanitizedQuery: sanitized,
    );
  }
}
