import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../domain/models/agent_event.dart';
import '../../../../domain/models/approval_request.dart';
import '../../../../domain/models/artifact_item.dart';
import '../../../../domain/models/chat_message.dart';
import '../../../../domain/models/platform_models.dart';
import '../../../../domain/models/workspace_changes.dart';

enum ResponseStyle {
  normal('Normal', 'Default balanced responses'),
  concise('Concise', 'Shorter, more direct answers'),
  explanatory('Explanatory', 'Clear step-by-step walkthroughs'),
  formal('Formal', 'Structured technical prose');

  const ResponseStyle(this.label, this.description);
  final String label;
  final String description;
}

class LocalToolConnector {
  const LocalToolConnector({
    required this.id,
    required this.name,
    required this.description,
    this.enabled = true,
  });

  final String id;
  final String name;
  final String description;
  final bool enabled;

  LocalToolConnector copyWith({bool? enabled}) => LocalToolConnector(
        id: id,
        name: name,
        description: description,
        enabled: enabled ?? this.enabled,
      );
}

class ConversationThread {
  ConversationThread({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.starred = false,
    List<ChatMessage>? messages,
  }) : messages = messages ?? [];

  final String id;
  String title;
  DateTime updatedAt;
  bool starred;
  final List<ChatMessage> messages;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'starred': starred,
        'messages': [
          for (final m in messages)
            if (m.role == MessageRole.user || !m.isStreaming) m.toJson(),
        ],
      };

  static ConversationThread fromJson(Map<String, dynamic> json) {
    final seen = <String>{};
    final messages = <ChatMessage>[];
    for (final raw in (json['messages'] as List? ?? const [])) {
      if (raw is! Map<String, dynamic>) continue;
      // Earlier versions reused ids after a restart; edits need them unique.
      final base = raw['id'] as String? ?? 'm';
      var id = base;
      for (var n = 1; !seen.add(id); n++) {
        id = '$base-r$n';
      }
      messages.add(ChatMessage.fromJson({...raw, 'id': id}));
    }
    return ConversationThread(
        id: json['id'] as String? ?? 'thread-${DateTime.now().microsecondsSinceEpoch}',
        title: json['title'] as String? ?? 'Untitled chat',
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
        starred: json['starred'] as bool? ?? false,
        messages: messages,
      );
  }
}

/// Conversation state, per-workspace thread history, composer modes, persistence,
/// conversation branching, Markdown export, and active Artifact pane.
class ChatViewModel extends ChangeNotifier {
  ChatViewModel({required this._engine, this._settings}) {
    _engine.setApprovalHandler(_requestApproval);
  }

  static const _defaultBucket = '__default__';

  final EngineRepository _engine;
  final SettingsRepository? _settings;
  final Map<String, List<ConversationThread>> _threadsByWorkspace = {};
  final Map<String, ApprovalRequest> _demoApprovalsByThread = {};
  String _currentBucket = _defaultBucket;
  ConversationThread? _activeThread;

  String _draftSessionId = _newSessionId();
  String? _activeTurnId;
  StreamSubscription<AgentEvent>? _turnSub;
  ApprovalRequest? _pendingApproval;
  Completer<ApprovalDecision>? _approvalCompleter;

  bool _extendedThinking = true;
  AgentExecutionMode _executionMode = AgentExecutionMode.chat;
  ResponseStyle _responseStyle = ResponseStyle.normal;
  ArtifactItem? _activeArtifact;
  List<LocalToolConnector> _connectors = const [
    LocalToolConnector(id: 'fs', name: 'Filesystem', description: 'Read & edit workspace files'),
    LocalToolConnector(id: 'bash', name: 'Terminal', description: 'Run allowlisted shell checks'),
    LocalToolConnector(id: 'git', name: 'Git', description: 'Inspect status, branches, and diffs'),
    LocalToolConnector(id: 'mcp', name: 'MCP Servers', description: 'Connected workspace MCP tools'),
  ];

  int _counter = 0;

  /// Threads whose history the connected engine already holds. Others send
  /// their history along with the next prompt.
  final Set<String> _syncedThreads = {};
  int _syncedConnection = -1;
  int _composerFocusTick = 0;
  bool _disposed = false;
  List<ArtifactItem>? _cachedArtifacts;
  Timer? _streamFlushTimer;
  Timer? _saveDebounceTimer;
  DateTime? _turnStartedAt;

  int get composerFocusTick => _composerFocusTick;

  void requestComposerFocus() {
    _composerFocusTick++;
    _notify();
  }

  /// Most recent user prompt text in the active thread (for `↑` recall in an empty composer).
  String? get lastUserPrompt {
    final list = _activeThread?.messages;
    if (list == null) return null;
    for (var i = list.length - 1; i >= 0; i--) {
      if (list[i].role == MessageRole.user && list[i].text.trim().isNotEmpty) {
        return list[i].text;
      }
    }
    return null;
  }

  List<ConversationThread> get _threads =>
      _threadsByWorkspace.putIfAbsent(_currentBucket, () => <ConversationThread>[]);

  List<ChatMessage> get messages => List.unmodifiable(_activeThread?.messages ?? const []);
  List<ConversationThread> get threads => List.unmodifiable(_threads);
  List<ConversationThread> get starredThreads =>
      List.unmodifiable(_threads.where((t) => t.starred));
  List<ConversationThread> get recentThreads =>
      List.unmodifiable(_threads.where((t) => !t.starred));

  String? get activeThreadId => _activeThread?.id;
  String get activeTitle => _activeThread?.title ?? 'New chat';
  bool get isActiveStarred => _activeThread?.starred ?? false;
  bool get isRunning => _activeTurnId != null || _turnSub != null;
  ApprovalRequest? get pendingApproval =>
      _pendingApproval ??
      (_activeThread != null ? _demoApprovalsByThread[_activeThread!.id] : null);
  String get sessionId => _activeThread?.id ?? _draftSessionId;

  bool get extendedThinking => _extendedThinking;
  AgentExecutionMode get executionMode => _executionMode;
  ResponseStyle get responseStyle => _responseStyle;
  List<LocalToolConnector> get connectors => List.unmodifiable(_connectors);
  int get enabledConnectorCount => _connectors.where((c) => c.enabled).length;
  ArtifactItem? get activeArtifact => _activeArtifact;

  /// All artifacts generated across the active conversation (cached per state version).
  List<ArtifactItem> get threadArtifacts {
    final cached = _cachedArtifacts;
    if (cached != null) return cached;
    final computed = List<ArtifactItem>.unmodifiable([
      for (final m in _activeThread?.messages ?? const <ChatMessage>[])
        if (m.role == MessageRole.assistant && m.text.isNotEmpty)
          ...ArtifactItem.extractFromMarkdown(m.id, m.text),
    ]);
    _cachedArtifacts = computed;
    return computed;
  }

  static String _newSessionId() => 'session-${DateTime.now().microsecondsSinceEpoch}';

  String _newMessageId() => 'm${DateTime.now().microsecondsSinceEpoch}-${_counter++}';

  bool _engineKnows(ConversationThread thread) {
    if (_syncedConnection != _engine.connectionId) {
      _syncedConnection = _engine.connectionId;
      _syncedThreads.clear();
    }
    return _syncedThreads.contains(thread.id);
  }

  static String _wirePrompt(String text, List<PromptAttachment> attachments) => attachments.isEmpty
      ? text
      : '$text\n\n[Attached files: ${attachments.map((a) => a.path).join(", ")}]';

  static Map<String, String> _wireMessage(ChatMessage m) {
    if (m.role == MessageRole.user) {
      return {'role': 'user', 'content': _wirePrompt(m.text, m.attachments)};
    }
    return {
      'role': 'assistant',
      'content': [
        if (m.tools.isNotEmpty)
          '[Earlier tool activity: ${m.tools.map((t) => '${t.name} (${t.result ?? t.summary})').join('; ')}]',
        if (m.text.trim().isNotEmpty) m.text else '[No reply: this turn ended early.]',
      ].join('\n\n'),
    };
  }

  static String _deriveTitle(String prompt) {
    final firstLine = prompt.split('\n').first.trim();
    if (firstLine.length <= 44) return firstLine;
    return '${firstLine.substring(0, 44).trimRight()}…';
  }

  /// Pre-populates rich showcase threads across demo workspaces.
  void seedDemoData({
    required Map<String, List<ConversationThread>> threadsByWorkspace,
    required String initialWorkspace,
    String? approvalThreadId,
    ApprovalRequest? demoApproval,
    bool openFirstThread = false,
  }) {
    for (final entry in threadsByWorkspace.entries) {
      _threadsByWorkspace[entry.key] = List<ConversationThread>.of(entry.value);
    }
    if (approvalThreadId != null && demoApproval != null) {
      _demoApprovalsByThread[approvalThreadId] = demoApproval;
    }
    _currentBucket = initialWorkspace;
    if (openFirstThread && _threads.isNotEmpty) {
      _activeThread = _threads.first;
    } else {
      _activeThread = null;
    }
    _activeArtifact = null;
    _notify();
  }

  void toggleExtendedThinking() {
    _extendedThinking = !_extendedThinking;
    _notify();
  }

  void setExecutionMode(AgentExecutionMode mode) {
    if (_executionMode == mode) return;
    _executionMode = mode;
    _notify();
  }

  void setResponseStyle(ResponseStyle style) {
    if (_responseStyle == style) return;
    _responseStyle = style;
    _notify();
  }

  void toggleConnector(String id) {
    _connectors = [
      for (final c in _connectors)
        c.id == id ? c.copyWith(enabled: !c.enabled) : c,
    ];
    _notify();
  }

  void openArtifact(ArtifactItem item) {
    _activeArtifact = item;
    _notify();
  }

  void closeArtifact() {
    if (_activeArtifact == null) return;
    _activeArtifact = null;
    _notify();
  }

  Future<void> send(String text, {List<PromptAttachment> attachments = const []}) async {
    final trimmed = text.trim();
    if ((trimmed.isEmpty && attachments.isEmpty) || isRunning) return;
    final effectiveText = trimmed.isEmpty
        ? 'Attached ${attachments.map((a) => a.name).join(", ")}'
        : trimmed;

    var thread = _activeThread;
    if (thread == null) {
      thread = ConversationThread(
        id: _draftSessionId,
        title: _deriveTitle(effectiveText),
        updatedAt: DateTime.now(),
      );
      _threads.insert(0, thread);
      _activeThread = thread;
    } else {
      thread.updatedAt = DateTime.now();
      _threads
        ..remove(thread)
        ..insert(0, thread);
    }

    final history = _engineKnows(thread) ? null : [for (final m in thread.messages) _wireMessage(m)];
    thread.messages.add(ChatMessage(
      id: _newMessageId(),
      role: MessageRole.user,
      text: effectiveText,
      attachments: List.unmodifiable(attachments),
    ));
    final assistantIndex = thread.messages.length;
    thread.messages.add(ChatMessage(id: _newMessageId(), role: MessageRole.assistant));
    _notify();

    try {
      final engineWorkspace = _engine.workspace;
      if (_currentBucket != _defaultBucket && engineWorkspace != null && engineWorkspace != _currentBucket) {
        throw StateError(
          'This chat belongs to $_currentBucket, but Apsara is connected to $engineWorkspace. '
          'Open that project and try again.',
        );
      }
      _turnStartedAt = DateTime.now();
      final (turnId, events) = await _engine.startTurn(
        sessionId: thread.id,
        text: _wirePrompt(effectiveText, attachments),
        history: history,
        mode: _executionMode,
      );
      _syncedThreads.add(thread.id);
      _activeTurnId = turnId;
      final boundThread = thread;
      _turnSub = events.listen(
        (event) {
          if (event is ThinkingDelta && !_extendedThinking) return;
          var updated = boundThread.messages[assistantIndex].apply(event);
          if (event is TurnDone && _turnStartedAt != null) {
            final elapsed = DateTime.now().difference(_turnStartedAt!).inMilliseconds;
            updated = updated.copyWith(elapsedMs: elapsed > 0 ? elapsed : 1);
          }
          boundThread.messages[assistantIndex] = updated;
          if (_activeArtifact != null && _activeArtifact!.id.startsWith('${updated.id}-art-')) {
            final refreshed = ArtifactItem.extractFromMarkdown(updated.id, updated.text);
            final match = refreshed.where((a) => a.id == _activeArtifact!.id).firstOrNull;
            if (match != null) _activeArtifact = match;
          }
          if (event is TextDelta || event is ThinkingDelta) {
            _scheduleStreamNotify();
          } else {
            _notify();
          }
        },
        onDone: _endTurn,
      );
    } catch (e) {
      _syncedThreads.remove(thread.id);
      thread.messages[assistantIndex] = thread.messages[assistantIndex]
          .apply(ErrorEvent(e.toString().replaceFirst('Bad state: ', '')))
          .apply(const TurnDone(TurnOutcome.failed));
      _endTurn();
    }
  }

  Future<void> cancel() async {
    final turnId = _activeTurnId;
    if (turnId == null) return;
    respondToApproval(ApprovalDecision.deny);
    try {
      await _engine.cancelTurn(turnId);
    } catch (_) {
      // The turn stream reports the outcome.
    }
  }

  void respondToApproval(ApprovalDecision decision) {
    // Handle live engine approval first
    final completer = _approvalCompleter;
    if (completer != null) {
      _approvalCompleter = null;
      _pendingApproval = null;
      if (!completer.isCompleted) completer.complete(decision);
      _notify();
      return;
    }

    // Handle interactive seeded demo approval thread
    final thread = _activeThread;
    if (thread != null && _demoApprovalsByThread.remove(thread.id) != null) {
      if (thread.messages.isNotEmpty && thread.messages.last.role == MessageRole.assistant) {
        final last = thread.messages.last;
        final approved = decision != ApprovalDecision.deny;
        final updatedTools = [
          for (final t in last.tools)
            t.status == ToolStatus.running
                ? t.complete(
                    ok: approved,
                    result: approved ? 'Wrote approval_gate.py (+22 lines)' : 'Skipped by operator',
                  )
                : t,
        ];
        final followUp = approved
            ? '\n\n✓ **Approved** — Extracted `ApprovalGate` into `src/apsara_cli/shared/approval_gate.py` and verified imports.'
            : '\n\nDeclined — Left `src/apsara_cli/shared/ui.py` unchanged.';
        thread.messages[thread.messages.length - 1] = last.copyWith(
          tools: updatedTools,
          text: '${last.text}$followUp',
          outcome: approved ? TurnOutcome.completedVerified : TurnOutcome.blocked,
        );
      }
      _notify();
    }
  }

  /// Re-runs the most recent user prompt in the active thread.
  Future<void> retryLastTurn() async {
    final thread = _activeThread;
    if (isRunning || thread == null || thread.messages.length < 2) return;
    if (thread.messages.last.role != MessageRole.assistant) return;
    _syncedThreads.remove(thread.id);
    thread.messages.removeLast();
    final lastUser = thread.messages.removeLast();
    await send(lastUser.text, attachments: lastUser.attachments);
  }

  /// Edits an earlier user prompt, truncates subsequent turns, and re-runs from that point.
  Future<void> editAndResend(String messageId, String newText) async {
    final thread = _activeThread;
    final trimmed = newText.trim();
    if (isRunning || thread == null || trimmed.isEmpty) return;
    final index = thread.messages.indexWhere((m) => m.id == messageId && m.role == MessageRole.user);
    if (index == -1) return;
    final originalAttachments = thread.messages[index].attachments;
    _syncedThreads.remove(thread.id);
    thread.messages.removeRange(index, thread.messages.length);
    if (index == 0) {
      thread.title = _deriveTitle(trimmed);
    }
    _activeArtifact = null;
    _notify();
    await send(trimmed, attachments: originalAttachments);
  }

  /// Starts a fresh empty draft view while keeping previous threads in Recents.
  void newSession() {
    if (isRunning) return;
    _activeThread = null;
    _activeArtifact = null;
    _draftSessionId = _newSessionId();
    _notify();
  }

  /// Project folder that owns thread [id], or null when it has none.
  String? workspaceForThread(String id) {
    for (final entry in _threadsByWorkspace.entries) {
      if (entry.key != _defaultBucket && entry.value.any((t) => t.id == id)) return entry.key;
    }
    return null;
  }

  void selectThread(String id) {
    if (isRunning) return;
    // Search current workspace bucket first, then across all buckets (for ⌘K global search).
    for (final thread in _threads) {
      if (thread.id == id) {
        _activeThread = thread;
        _activeArtifact = null;
        _notify();
        return;
      }
    }
    for (final entry in _threadsByWorkspace.entries) {
      for (final thread in entry.value) {
        if (thread.id == id) {
          _currentBucket = entry.key;
          _activeThread = thread;
          _activeArtifact = null;
          _notify();
          return;
        }
      }
    }
  }

  void toggleStarThread(String id) {
    for (final list in _threadsByWorkspace.values) {
      for (final thread in list) {
        if (thread.id == id) {
          thread.starred = !thread.starred;
          _scheduleSave();
          _notify();
          return;
        }
      }
    }
  }

  void renameThread(String id, String newTitle) {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    for (final list in _threadsByWorkspace.values) {
      for (final thread in list) {
        if (thread.id == id) {
          thread.title = trimmed;
          _scheduleSave();
          _notify();
          return;
        }
      }
    }
  }

  void deleteThread(String id) {
    if (isRunning && _activeThread?.id == id) return;
    for (final list in _threadsByWorkspace.values) {
      list.removeWhere((t) => t.id == id);
    }
    _demoApprovalsByThread.remove(id);
    if (_activeThread?.id == id) {
      _activeThread = null;
      _activeArtifact = null;
      _draftSessionId = _newSessionId();
    }
    _scheduleSave();
    _notify();
  }

  /// Branches the active thread up through [messageId] into a new independent thread.
  ConversationThread? forkFromMessage(String messageId) {
    final source = _activeThread;
    if (isRunning || source == null) return null;
    final idx = source.messages.indexWhere((m) => m.id == messageId);
    if (idx == -1) return null;

    final baseTitle = source.title.replaceFirst(RegExp(r'\s*\(Branch\)$'), '');
    final branched = ConversationThread(
      id: _newSessionId(),
      title: '$baseTitle (Branch)',
      updatedAt: DateTime.now(),
      messages: [
        for (var i = 0; i <= idx; i++) source.messages[i],
      ],
    );
    _threads.insert(0, branched);
    _activeThread = branched;
    _activeArtifact = null;
    _scheduleSave();
    _notify();
    return branched;
  }

  /// Exports the active conversation thread as clean, publication-ready Markdown.
  String exportActiveThreadMarkdown() {
    final thread = _activeThread;
    if (thread == null || thread.messages.isEmpty) return '';
    final buf = StringBuffer()
      ..writeln('# ${thread.title}')
      ..writeln()
      ..writeln('> Exported from Apsara Agentic Desktop · ${thread.updatedAt.toIso8601String()}')
      ..writeln();

    for (final msg in thread.messages) {
      if (msg.role == MessageRole.user) {
        buf
          ..writeln('## User')
          ..writeln();
        if (msg.attachments.isNotEmpty) {
          buf
            ..writeln('_Attachments: ${msg.attachments.map((a) => '`${a.name}`').join(', ')}_')
            ..writeln();
        }
        buf
          ..writeln(msg.text.trim())
          ..writeln();
      } else {
        buf
          ..writeln('## Apsara')
          ..writeln();
        if (msg.thinking.trim().isNotEmpty) {
          buf
            ..writeln('<details><summary>Thought process</summary>')
            ..writeln()
            ..writeln(msg.thinking.trim())
            ..writeln()
            ..writeln('</details>')
            ..writeln();
        }
        if (msg.tools.isNotEmpty) {
          buf.writeln('**Tools used:**');
          for (final tool in msg.tools) {
            buf.writeln('- `${tool.name}` — ${tool.result ?? tool.summary}');
          }
          buf.writeln();
        }
        if (msg.text.trim().isNotEmpty) {
          buf
            ..writeln(msg.text.trim())
            ..writeln();
        }
      }
      buf
        ..writeln('---')
        ..writeln();
    }
    return buf.toString().trimRight();
  }

  /// Restores previously saved threads from local [SettingsRepository] storage.
  Future<void> loadSavedThreads() async {
    final repo = _settings;
    if (repo == null) return;
    try {
      final raw = await repo.savedThreadsJson();
      if (raw == null || raw.isEmpty || _disposed) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      var restoredAny = false;
      for (final entry in decoded.entries) {
        if (entry.value is! List) continue;
        final bucket = _threadsByWorkspace.putIfAbsent(entry.key, () => <ConversationThread>[]);
        final existingIds = {for (final t in bucket) t.id};
        for (final item in entry.value as List) {
          if (item is! Map<String, dynamic>) continue;
          final thread = ConversationThread.fromJson(item);
          if (!existingIds.contains(thread.id) && thread.messages.isNotEmpty) {
            bucket.insert(0, thread);
            existingIds.add(thread.id);
            restoredAny = true;
          }
        }
      }
      if (restoredAny) _notify();
    } catch (_) {
      // Ignore corrupt persisted snapshots cleanly.
    }
  }

  void _scheduleSave() {
    if (_settings == null || _disposed) return;
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 350), _persistThreads);
  }

  Future<void> _persistThreads() async {
    final repo = _settings;
    if (repo == null || _disposed) return;
    try {
      final payload = <String, dynamic>{};
      for (final entry in _threadsByWorkspace.entries) {
        final nonEmpty = [
          for (final t in entry.value)
            if (t.messages.isNotEmpty && !t.id.startsWith('demo-')) t.toJson(),
        ];
        if (nonEmpty.isNotEmpty) {
          payload[entry.key] = nonEmpty.take(30).toList();
        }
      }
      await repo.setSavedThreadsJson(jsonEncode(payload));
    } catch (_) {
      // Best-effort local persistence.
    }
  }

  List<ConversationThread> searchThreads(String query) {
    final q = query.trim().toLowerCase();
    final all = [for (final list in _threadsByWorkspace.values) ...list];
    if (q.isEmpty) return all;
    return [
      for (final t in all)
        if (t.title.toLowerCase().contains(q) ||
            t.messages.any((m) => m.text.toLowerCase().contains(q)))
          t,
    ];
  }

  /// Switches the active thread bucket when mounting another workspace folder,
  /// preserving each workspace's previous threads!
  void switchWorkspace(String workspacePath) {
    if (isRunning) return;
    _currentBucket = workspacePath;
    final list = _threads;
    _activeThread = list.isNotEmpty ? list.first : null;
    _activeArtifact = null;
    _draftSessionId = _newSessionId();
    _notify();
  }

  /// Backwards-compatible alias.
  void resetForWorkspace([String? workspacePath]) {
    if (workspacePath != null) {
      switchWorkspace(workspacePath);
    } else {
      newSession();
    }
  }

  Future<ApprovalDecision> _requestApproval(ApprovalRequest request) {
    final prev = _approvalCompleter;
    if (prev != null && !prev.isCompleted) prev.complete(ApprovalDecision.deny);
    final completer = Completer<ApprovalDecision>();
    _approvalCompleter = completer;
    _pendingApproval = request;
    _notify();
    return completer.future;
  }

  void _endTurn() {
    _activeTurnId = null;
    _turnSub = null;
    _turnStartedAt = null;
    final prev = _approvalCompleter;
    if (prev != null && !prev.isCompleted) prev.complete(ApprovalDecision.deny);
    _approvalCompleter = null;
    _pendingApproval = null;
    _scheduleSave();
    _notify();
  }

  void _scheduleStreamNotify() {
    _cachedArtifacts = null;
    if (_disposed || _streamFlushTimer != null) return;
    // Coalesce high-frequency token deltas to ~60fps frame cadence.
    _streamFlushTimer = Timer(const Duration(milliseconds: 16), () {
      _streamFlushTimer = null;
      if (!_disposed) notifyListeners();
    });
  }

  void _notify() {
    _streamFlushTimer?.cancel();
    _streamFlushTimer = null;
    _cachedArtifacts = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _streamFlushTimer?.cancel();
    _saveDebounceTimer?.cancel();
    unawaited(_turnSub?.cancel());
    super.dispose();
  }
}
