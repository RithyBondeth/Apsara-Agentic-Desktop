import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/settings_repository.dart';
import '../../../../domain/models/platform_models.dart';

/// Central state for Apsara's expanded platform capabilities:
/// - Navigation between Chat, Projects, Plugins & Skills, Automations, and Remote Phone Companion
/// - Plugin Marketplace & Skills management + Custom MCP servers
/// - E2EE Remote Coding via Phone (tunnel state, rotating pairing code, paired devices, mobile approvals)
/// - Scheduled Background Automations
/// - BYOK Model Provider credentials & custom project instructions
class PlatformViewModel extends ChangeNotifier {
  PlatformViewModel({this._settings});

  final SettingsRepository? _settings;
  NavSection _section = NavSection.chat;
  NavSection _previousSection = NavSection.chat;
  int _settingsInitialTab = 0;

  NavSection get section => _section;
  int get settingsInitialTab => _settingsInitialTab;

  bool _remoteRelayActive = true;
  bool _mobilePushApprovals = true;
  bool _allowRemoteTerminal = false;
  String _pairingCode = '842-917';
  int _qrSeed = 42;

  final Map<String, String> _projectInstructions = {};

  List<PluginEntry> _plugins = const [
    PluginEntry(
      id: 'github-mcp',
      name: 'GitHub',
      author: 'Official · MCP',
      category: PluginCategory.devTools,
      description: 'Inspect pull requests, triage CI failures, review diffs, and open branches directly.',
      tools: ['list_prs', 'get_pr_diff', 'check_workflow_runs', 'create_issue_comment'],
      iconGlyph: 'GH',
      installed: true,
    ),
    PluginEntry(
      id: 'playwright-browser',
      name: 'Browser & DevTools',
      author: 'Official · Agentic',
      category: PluginCategory.devTools,
      description: 'Drive headless or live Chrome tabs to verify UI changes, inspect console logs, and audit a11y.',
      tools: ['navigate_page', 'capture_dom', 'read_console', 'click_element'],
      iconGlyph: 'UI',
      installed: true,
    ),
    PluginEntry(
      id: 'postgres-inspector',
      name: 'PostgreSQL & Neon',
      author: 'Official · MCP',
      category: PluginCategory.cloud,
      description: 'Read-only schema introspection, EXPLAIN query plans, and safe migration validation.',
      tools: ['describe_tables', 'explain_sql', 'query_readonly'],
      iconGlyph: 'PG',
      installed: true,
    ),
    PluginEntry(
      id: 'figma-bridge',
      name: 'Figma Code Connect',
      author: 'Partner · Design',
      category: PluginCategory.design,
      description: 'Pull frame tokens, spacing specs, and component hierarchies straight into Flutter or web code.',
      tools: ['get_node_spec', 'export_svg_tokens', 'list_components'],
      iconGlyph: 'FG',
    ),
    PluginEntry(
      id: 'linear-cycles',
      name: 'Linear',
      author: 'Partner · Productivity',
      category: PluginCategory.productivity,
      description: 'Link workspace branches to Linear issues, read acceptance criteria, and post progress summaries.',
      tools: ['search_issues', 'get_issue_context', 'update_status'],
      iconGlyph: 'LN',
    ),
    PluginEntry(
      id: 'vercel-sandbox',
      name: 'Cloud Sandbox',
      author: 'Partner · Cloud',
      category: PluginCategory.cloud,
      description: 'Offload heavy test suites and isolated microVM builds without taxing local battery.',
      tools: ['spawn_sandbox', 'stream_build_logs', 'collect_artifacts'],
      iconGlyph: 'SB',
    ),
    PluginEntry(
      id: 'sentry-traces',
      name: 'Sentry Production',
      author: 'Partner · DevTools',
      category: PluginCategory.devTools,
      description: 'Fetch live stack traces and breadcrumb timelines to reproduce and patch production crashes.',
      tools: ['list_unresolved_issues', 'get_event_trace'],
      iconGlyph: 'SN',
    ),
  ];

  List<SkillEntry> _skills = const [
    SkillEntry(
      id: 'review-bugs',
      name: 'Deep Bug & Race Detector',
      slashCommand: '/review-bugs',
      description: 'Audits staged diffs for state races, null-safety traps, and unhandled error paths.',
    ),
    SkillEntry(
      id: 'security-audit',
      name: 'Security & Secrets Audit',
      slashCommand: '/security',
      description: 'Checks auth boundaries, shell injection vectors, and accidental credential leaks.',
    ),
    SkillEntry(
      id: 'test-architect',
      name: 'Unit & Widget Test Synthesizer',
      slashCommand: '/write-tests',
      description: 'Generates deterministic unit and widget tests matching existing project conventions.',
    ),
    SkillEntry(
      id: 'split-prs',
      name: 'Atomic PR Splitter',
      slashCommand: '/split-prs',
      description: 'Decomposes large multi-file working trees into clean, reviewable commits.',
    ),
  ];

  List<PairedDevice> _devices = const [
    PairedDevice(
      id: 'dev-iphone',
      name: 'Bondeth’s iPhone 16 Pro',
      platform: 'iOS · Apsara Companion',
      location: 'Phnom Penh · E2EE Direct',
      lastActive: 'Connected now',
      pushApprovals: true,
      online: true,
    ),
    PairedDevice(
      id: 'dev-ipad',
      name: 'Bondeth’s iPad Pro',
      platform: 'iPadOS · Web Relay',
      location: 'Local Wi-Fi',
      lastActive: '2h ago',
      pushApprovals: false,
      online: false,
    ),
  ];

  List<AutomationJob> _automations = const [
    AutomationJob(
      id: 'auto-1',
      title: 'Nightly Test & Lint Healer',
      schedule: 'Every night · 02:00',
      workspaceName: 'Apsara-Agentic-Cli',
      prompt: 'Run pytest and static analysis; draft minimal fixes in an isolated worktree if any check fails.',
      lastRun: 'Passed · 6h ago',
      enabled: true,
    ),
    AutomationJob(
      id: 'auto-2',
      title: 'Dependency & CVE Watch',
      schedule: 'Mondays · 09:00',
      workspaceName: 'Apsara-Agentic-Desktop',
      prompt: 'Audit pubspec.lock and pyproject.toml for security advisories and summarize upgrade impact.',
      lastRun: 'Clean · 2d ago',
      enabled: true,
    ),
    AutomationJob(
      id: 'auto-3',
      title: 'Morning Git Digest',
      schedule: 'Weekdays · 08:30',
      workspaceName: 'All active projects',
      prompt: 'Summarize uncommitted changes, open stashes, and yesterday’s run journals.',
      lastRun: 'Paused',
      enabled: false,
    ),
  ];

  List<ProviderCredential> _providers = const [
    ProviderCredential(
      id: 'opencode',
      name: 'OpenCode',
      subtitle: 'Space Bunny Free & coding routers',
      envVar: 'OPENCODE_API_KEY',
      maskedKey: 'oc-live-••••••••••••9a4f',
      connected: true,
    ),
    ProviderCredential(
      id: 'anthropic',
      name: 'Anthropic',
      subtitle: 'Claude Opus 4.5, Sonnet 4.5, Haiku',
      envVar: 'ANTHROPIC_API_KEY',
    ),
    ProviderCredential(
      id: 'google',
      name: 'Google Gemini',
      subtitle: 'Gemini 2.5 Pro & Flash',
      envVar: 'GEMINI_API_KEY',
    ),
    ProviderCredential(
      id: 'openai',
      name: 'OpenAI',
      subtitle: 'GPT-5, o3, Codex models',
      envVar: 'OPENAI_API_KEY',
    ),
    ProviderCredential(
      id: 'ollama',
      name: 'Ollama (Local)',
      subtitle: 'http://127.0.0.1:11434 · Offline models',
      envVar: 'OLLAMA_HOST',
      maskedKey: 'http://127.0.0.1:11434',
      connected: true,
    ),
  ];

  bool get remoteRelayActive => _remoteRelayActive;
  bool get mobilePushApprovals => _mobilePushApprovals;
  bool get allowRemoteTerminal => _allowRemoteTerminal;
  String get pairingCode => _pairingCode;
  int get qrSeed => _qrSeed;

  List<PluginEntry> get plugins => List.unmodifiable(_plugins);
  int get installedPluginCount => _plugins.where((p) => p.installed && p.enabled).length;
  List<SkillEntry> get skills => List.unmodifiable(_skills);
  List<PairedDevice> get devices => List.unmodifiable(_devices);
  int get onlineDeviceCount => _remoteRelayActive ? _devices.where((d) => d.online).length : 0;
  List<AutomationJob> get automations => List.unmodifiable(_automations);
  List<ProviderCredential> get providers => List.unmodifiable(_providers);

  void setSection(NavSection next) {
    if (_section == next) return;
    if (next != NavSection.settings) {
      _previousSection = next;
    }
    _section = next;
    notifyListeners();
  }

  void openSettings({int tab = 0}) {
    if (_section != NavSection.settings) {
      _previousSection = _section;
    }
    _settingsInitialTab = tab;
    _section = NavSection.settings;
    notifyListeners();
  }

  void closeSettings() {
    _section = _previousSection == NavSection.settings ? NavSection.chat : _previousSection;
    notifyListeners();
  }

  void seedProjectInstructions(Map<String, String> defaults) {
    for (final entry in defaults.entries) {
      _projectInstructions.putIfAbsent(entry.key, () => entry.value);
    }
    notifyListeners();
  }

  String instructionsFor(String workspacePath) => _projectInstructions[workspacePath] ?? '';

  void setInstructionsFor(String workspacePath, String text) {
    _projectInstructions[workspacePath] = text.trim();
    _persistState();
    notifyListeners();
  }

  // ── Plugins & Skills ──────────────────────────────────────────────────────

  void togglePluginInstall(String id) {
    _plugins = [
      for (final p in _plugins)
        p.id == id ? p.copyWith(installed: !p.installed, enabled: true) : p,
    ];
    _persistState();
    notifyListeners();
  }

  void togglePluginEnabled(String id) {
    _plugins = [
      for (final p in _plugins) p.id == id ? p.copyWith(enabled: !p.enabled) : p,
    ];
    _persistState();
    notifyListeners();
  }

  void addCustomMcpPlugin({required String name, required String command}) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    final slug = cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    _plugins = [
      PluginEntry(
        id: 'custom-$slug-${DateTime.now().millisecondsSinceEpoch}',
        name: cleanName,
        author: 'Custom MCP · stdio',
        category: PluginCategory.mcp,
        description: 'Command: ${command.trim()}',
        tools: const ['stdio_rpc'],
        iconGlyph: cleanName.substring(0, math.min(2, cleanName.length)).toUpperCase(),
        installed: true,
        official: false,
      ),
      ..._plugins,
    ];
    _persistState();
    notifyListeners();
  }

  void toggleSkill(String id) {
    _skills = [
      for (final s in _skills) s.id == id ? s.copyWith(enabled: !s.enabled) : s,
    ];
    _persistState();
    notifyListeners();
  }

  // ── Remote Phone Companion ────────────────────────────────────────────────

  void setRemoteRelayActive(bool value) {
    _remoteRelayActive = value;
    notifyListeners();
  }

  void setMobilePushApprovals(bool value) {
    _mobilePushApprovals = value;
    notifyListeners();
  }

  void setAllowRemoteTerminal(bool value) {
    _allowRemoteTerminal = value;
    notifyListeners();
  }

  void regeneratePairingCode() {
    final rng = math.Random(_qrSeed + 19);
    final a = (100 + rng.nextInt(900)).toString();
    final b = (100 + rng.nextInt(900)).toString();
    _pairingCode = '$a-$b';
    _qrSeed += 17;
    notifyListeners();
  }

  void toggleDevicePush(String id) {
    _devices = [
      for (final d in _devices) d.id == id ? d.copyWith(pushApprovals: !d.pushApprovals) : d,
    ];
    notifyListeners();
  }

  void revokeDevice(String id) {
    _devices = _devices.where((d) => d.id != id).toList();
    notifyListeners();
  }

  // ── Automations ───────────────────────────────────────────────────────────

  void toggleAutomation(String id) {
    _automations = [
      for (final a in _automations) a.id == id ? a.copyWith(enabled: !a.enabled) : a,
    ];
    _persistState();
    notifyListeners();
  }

  void addAutomation({
    required String title,
    required String schedule,
    required String workspaceName,
    required String prompt,
  }) {
    _automations = [
      AutomationJob(
        id: 'auto-${DateTime.now().millisecondsSinceEpoch}',
        title: title.trim(),
        schedule: schedule.trim(),
        workspaceName: workspaceName.trim().isEmpty ? 'Current workspace' : workspaceName.trim(),
        prompt: prompt.trim(),
        lastRun: 'Scheduled · Ready',
      ),
      ..._automations,
    ];
    _persistState();
    notifyListeners();
  }

  void deleteAutomation(String id) {
    _automations = _automations.where((a) => a.id != id).toList();
    _persistState();
    notifyListeners();
  }

  // ── Local Persistence (Projects, Plugins, Skills & Automations) ───────────

  Future<void> loadSavedState() async {
    final repo = _settings;
    if (repo == null) return;
    try {
      final raw = await repo.platformStateJson();
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      final instr = decoded['instructions'];
      if (instr is Map<String, dynamic>) {
        for (final entry in instr.entries) {
          if (entry.value is String) {
            _projectInstructions[entry.key] = entry.value as String;
          }
        }
      }

      final pluginStates = decoded['pluginStates'];
      if (pluginStates is Map<String, dynamic>) {
        _plugins = [
          for (final p in _plugins)
            if (pluginStates[p.id] is Map<String, dynamic>)
              p.copyWith(
                installed: (pluginStates[p.id] as Map<String, dynamic>)['installed'] as bool? ?? p.installed,
                enabled: (pluginStates[p.id] as Map<String, dynamic>)['enabled'] as bool? ?? p.enabled,
              )
            else
              p,
        ];
      }

      final customPlugins = decoded['customPlugins'];
      if (customPlugins is List) {
        final existingIds = {for (final p in _plugins) p.id};
        final restored = <PluginEntry>[];
        for (final rawPlugin in customPlugins) {
          if (rawPlugin is! Map<String, dynamic>) continue;
          final id = rawPlugin['id'] as String? ?? '';
          if (id.isEmpty || existingIds.contains(id)) continue;
          restored.add(PluginEntry(
            id: id,
            name: rawPlugin['name'] as String? ?? 'Custom MCP',
            author: rawPlugin['author'] as String? ?? 'Custom MCP · stdio',
            category: PluginCategory.mcp,
            description: rawPlugin['description'] as String? ?? '',
            tools: const ['stdio_rpc'],
            iconGlyph: rawPlugin['iconGlyph'] as String? ?? 'MC',
            installed: rawPlugin['installed'] as bool? ?? true,
            enabled: rawPlugin['enabled'] as bool? ?? true,
            official: false,
          ));
        }
        if (restored.isNotEmpty) {
          _plugins = [...restored, ..._plugins];
        }
      }

      final skillStates = decoded['skillStates'];
      if (skillStates is Map<String, dynamic>) {
        _skills = [
          for (final s in _skills)
            if (skillStates[s.id] is bool) s.copyWith(enabled: skillStates[s.id] as bool) else s,
        ];
      }

      final autos = decoded['automations'];
      if (autos is List) {
        _automations = [
          for (final rawAuto in autos)
            if (rawAuto is Map<String, dynamic>)
              AutomationJob(
                id: rawAuto['id'] as String? ?? 'auto-restored',
                title: rawAuto['title'] as String? ?? 'Scheduled Job',
                schedule: rawAuto['schedule'] as String? ?? '0 9 * * *',
                workspaceName: rawAuto['workspaceName'] as String? ?? 'Current workspace',
                prompt: rawAuto['prompt'] as String? ?? '',
                lastRun: rawAuto['lastRun'] as String? ?? 'Scheduled · Ready',
                enabled: rawAuto['enabled'] as bool? ?? true,
              ),
        ];
      }

      notifyListeners();
    } catch (_) {
      // Ignore malformed persisted platform snapshot cleanly.
    }
  }

  void _persistState() {
    final repo = _settings;
    if (repo == null) return;
    final payload = <String, dynamic>{
      'instructions': _projectInstructions,
      'pluginStates': {
        for (final p in _plugins) p.id: {'installed': p.installed, 'enabled': p.enabled},
      },
      'customPlugins': [
        for (final p in _plugins)
          if (!p.official)
            {
              'id': p.id,
              'name': p.name,
              'author': p.author,
              'description': p.description,
              'iconGlyph': p.iconGlyph,
              'installed': p.installed,
              'enabled': p.enabled,
            },
      ],
      'skillStates': {
        for (final s in _skills) s.id: s.enabled,
      },
      'automations': [
        for (final a in _automations)
          {
            'id': a.id,
            'title': a.title,
            'schedule': a.schedule,
            'workspaceName': a.workspaceName,
            'prompt': a.prompt,
            'lastRun': a.lastRun,
            'enabled': a.enabled,
          },
      ],
    };
    unawaited(repo.setPlatformStateJson(jsonEncode(payload)));
  }

  // ── BYOK Providers ────────────────────────────────────────────────────────

  void updateProviderKey(String id, String rawKey) {
    final trimmed = rawKey.trim();
    final masked = trimmed.isEmpty
        ? ''
        : trimmed.length <= 8
            ? '••••••••'
            : '${trimmed.substring(0, 4)}••••••••${trimmed.substring(trimmed.length - 4)}';
    _providers = [
      for (final p in _providers)
        p.id == id ? p.copyWith(maskedKey: masked, connected: trimmed.isNotEmpty) : p,
    ];
    notifyListeners();
  }
}
