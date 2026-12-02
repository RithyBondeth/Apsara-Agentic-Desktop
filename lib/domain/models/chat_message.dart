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

  bool get isStreaming => role == MessageRole.assistant && outcome == null;
  bool get isThinkingActively => isStreaming && thinking.isNotEmpty && text.isEmpty;

  ChatMessage copyWith({
    String? text,
    List<PromptAttachment>? attachments,
    String? thinking,
    int? thinkingSeconds,
    List<ToolActivity>? tools,
    RunPhase? phase,
    TurnOutcome? outcome,
    String? error,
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
