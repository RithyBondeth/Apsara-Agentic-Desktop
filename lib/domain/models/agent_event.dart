/// Events streamed by the engine during a turn. See docs/ENGINE_PROTOCOL.md.
sealed class AgentEvent {
  const AgentEvent();

  static AgentEvent fromJson(Map<String, Object?> json) {
    String str(String key) => json[key] as String? ?? '';
    return switch (json['type']) {
      'state' => RunStateEvent(RunPhase.parse(str('state'))),
      'thinking_delta' => ThinkingDelta(
          str('text'),
          durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
        ),
      'text_delta' => TextDelta(str('text')),
      'tool_call' => ToolCallEvent(callId: str('callId'), name: str('name'), summary: str('summary')),
      'tool_result' => ToolResultEvent(
          callId: str('callId'),
          ok: json['ok'] as bool? ?? true,
          summary: str('summary'),
        ),
      'error' => ErrorEvent(str('message'), hint: json['hint'] as String?),
      'done' => TurnDone(TurnOutcome.parse(str('outcome'))),
      _ => UnknownEvent(json),
    };
  }
}

enum RunPhase {
  planning,
  executing,
  verifying,
  unknown;

  static RunPhase parse(String value) =>
      RunPhase.values.firstWhere((p) => p.name == value, orElse: () => RunPhase.unknown);
}

enum TurnOutcome {
  completedVerified('completed_verified'),
  completedUnverified('completed_unverified'),
  completed('completed'),
  blocked('blocked'),
  failed('failed'),
  cancelled('cancelled');

  const TurnOutcome(this.wire);
  final String wire;

  static TurnOutcome parse(String value) =>
      TurnOutcome.values.firstWhere((o) => o.wire == value, orElse: () => TurnOutcome.failed);
}

class RunStateEvent extends AgentEvent {
  const RunStateEvent(this.phase);
  final RunPhase phase;
}

class ThinkingDelta extends AgentEvent {
  const ThinkingDelta(this.text, {this.durationSeconds});
  final String text;
  final int? durationSeconds;
}

class TextDelta extends AgentEvent {
  const TextDelta(this.text);
  final String text;
}

class ToolCallEvent extends AgentEvent {
  const ToolCallEvent({required this.callId, required this.name, required this.summary});
  final String callId;
  final String name;
  final String summary;
}

class ToolResultEvent extends AgentEvent {
  const ToolResultEvent({required this.callId, required this.ok, required this.summary});
  final String callId;
  final bool ok;
  final String summary;
}

class ErrorEvent extends AgentEvent {
  const ErrorEvent(this.message, {this.hint});
  final String message;
  final String? hint;
}

class TurnDone extends AgentEvent {
  const TurnDone(this.outcome);
  final TurnOutcome outcome;
}

class UnknownEvent extends AgentEvent {
  const UnknownEvent(this.raw);
  final Map<String, Object?> raw;
}
