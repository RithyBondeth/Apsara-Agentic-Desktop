enum ApprovalDecision {
  approve('approve'),
  approveAlways('approve_always'),
  deny('deny');

  const ApprovalDecision(this.wire);
  final String wire;
}

/// The engine is waiting for the user before running a gated action.
class ApprovalRequest {
  const ApprovalRequest({
    required this.turnId,
    required this.action,
    required this.title,
    required this.detail,
    required this.allowAlways,
  });

  factory ApprovalRequest.fromJson(Map<String, Object?> json) => ApprovalRequest(
        turnId: json['turnId'] as String? ?? '',
        action: json['action'] as String? ?? 'action',
        title: json['title'] as String? ?? 'Approval required',
        detail: json['detail'] as String? ?? '',
        allowAlways: json['allowAlways'] as bool? ?? false,
      );

  final String turnId;
  final String action;
  final String title;
  final String detail;
  final bool allowAlways;
}
