import 'agent_event.dart';
import 'workspace_changes.dart';

enum MessageRole { user, assistant }

enum ToolStatus { running, succeeded, failed }

class ToolActivity {
  const ToolActivity({
    required this.callId,
    required this.name,
    required this.summary,
    this.status = ToolStatus.running,
    this.result,
  });

  final String callId;
  final String name;
  final String summary;
  final ToolStatus status;
  final String? result;

  ToolActivity complete({required bool ok, required String result}) => ToolActivity(
        callId: callId,
        name: name,
        summary: summary,
        status: ok ? ToolStatus.succeeded : ToolStatus.failed,
        result: result,
      );

  Map<String, dynamic> toJson() => {
        'callId': callId,
        'name': name,
        'summary': summary,
        'status': status.name,
        if (result != null) 'result': result,
      };

  static ToolActivity fromJson(Map<String, dynamic> json) => ToolActivity(
        callId: json['callId'] as String? ?? '',
        name: json['name'] as String? ?? 'tool',
        summary: json['summary'] as String? ?? '',
        status: ToolStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => ToolStatus.succeeded,
        ),
        result: json['result'] as String?,
      );
}

/// Immutable chat entry. Assistant messages accumulate reasoning (`thinking`),
/// tool activity, and response text as events stream in.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    this.text = '',
    this.attachments = const [],
    this.thinking = '',
    this.thinkingSeconds,
    this.tools = const [],
    this.phase,
    this.outcome,
    this.error,
    this.elapsedMs,
  });

  final String id;
  final MessageRole role;
  final String text;
  final List<PromptAttachment> attachments;
  final String thinking;
  final int? thinkingSeconds;
  final List<ToolActivity> tools;
  final RunPhase? phase;
  final TurnOutcome? outcome;
  final String? error;
  final int? elapsedMs;

  bool get isStreaming => role == MessageRole.assistant && outcome == null;
  bool get isThinkingActively => isStreaming && thinking.isNotEmpty && text.isEmpty;

  String? get elapsedLabel {
    final ms = elapsedMs;
    if (ms == null || ms <= 0) return null;
    if (ms < 1000) return '${ms}ms';
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  ChatMessage copyWith({
    String? text,
    List<PromptAttachment>? attachments,
    String? thinking,
    int? thinkingSeconds,
    List<ToolActivity>? tools,
    RunPhase? phase,
    TurnOutcome? outcome,
    String? error,
    int? elapsedMs,
  }) =>
      ChatMessage(
        id: id,
        role: role,
        text: text ?? this.text,
        attachments: attachments ?? this.attachments,
        thinking: thinking ?? this.thinking,
        thinkingSeconds: thinkingSeconds ?? this.thinkingSeconds,
        tools: tools ?? this.tools,
        phase: phase ?? this.phase,
        outcome: outcome ?? this.outcome,
        error: error ?? this.error,
        elapsedMs: elapsedMs ?? this.elapsedMs,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'text': text,
        if (attachments.isNotEmpty)
          'attachments': [
            for (final a in attachments)
              {'path': a.path, if (a.byteSize != null) 'byteSize': a.byteSize},
          ],
        if (thinking.isNotEmpty) 'thinking': thinking,
        if (thinkingSeconds != null) 'thinkingSeconds': thinkingSeconds,
        if (tools.isNotEmpty) 'tools': [for (final t in tools) t.toJson()],
        if (outcome != null) 'outcome': outcome!.name,
        if (error != null) 'error': error,
        if (elapsedMs != null) 'elapsedMs': elapsedMs,
      };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String? ?? 'm0',
        role: MessageRole.values.firstWhere(
          (r) => r.name == json['role'],
          orElse: () => MessageRole.assistant,
        ),
        text: json['text'] as String? ?? '',
        attachments: [
          for (final raw in (json['attachments'] as List? ?? const []))
            if (raw is Map<String, dynamic>)
              PromptAttachment(
                path: raw['path'] as String? ?? '',
                byteSize: raw['byteSize'] as int?,
              ),
        ],
        thinking: json['thinking'] as String? ?? '',
        thinkingSeconds: json['thinkingSeconds'] as int?,
        tools: [
          for (final raw in (json['tools'] as List? ?? const []))
            if (raw is Map<String, dynamic>) ToolActivity.fromJson(raw),
        ],
        outcome: json['outcome'] != null
            ? TurnOutcome.values.firstWhere(
                (o) => o.name == json['outcome'],
                orElse: () => TurnOutcome.completed,
              )
            : null,
        error: json['error'] as String?,
        elapsedMs: json['elapsedMs'] as int?,
      );

  /// Folds one engine event into this assistant message.
  ChatMessage apply(AgentEvent event) => switch (event) {
        RunStateEvent(:final phase) => copyWith(phase: phase),
        ThinkingDelta(text: final delta, :final durationSeconds) => copyWith(
            thinking: thinking + delta,
            thinkingSeconds: durationSeconds ?? thinkingSeconds,
          ),
        TextDelta(text: final delta) => copyWith(text: text + delta),
        ToolCallEvent() => copyWith(tools: [
            ...tools,
            ToolActivity(callId: event.callId, name: event.name, summary: event.summary),
          ]),
        ToolResultEvent() => copyWith(tools: [
            for (final t in tools)
              t.callId == event.callId ? t.complete(ok: event.ok, result: event.summary) : t,
          ]),
        ErrorEvent(:final message, :final hint) =>
          copyWith(error: hint == null ? message : '$message\n$hint'),
        TurnDone(:final outcome) => copyWith(outcome: outcome),
        UnknownEvent() => this,
      };
}
