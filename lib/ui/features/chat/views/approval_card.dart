import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../domain/models/approval_request.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';

/// Calm rounded permission prompt modeled after Claude Desktop's MCP / tool approval card.
class ApprovalCard extends StatelessWidget {
  const ApprovalCard({super.key, required this.request, required this.onDecision});

  final ApprovalRequest request;
  final ValueChanged<ApprovalDecision> onDecision;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.accent.withValues(alpha: isDark ? 0.42 : 0.36)),
        boxShadow: [
          BoxShadow(
            color: t.accent.withValues(alpha: isDark ? 0.10 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ApsaraMascot(
                state: ApsaraMascotState.approval,
                height: 50,
                interactive: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Allow Apsara to ${request.action.replaceAll('_', ' ')}?',
                      style: AppTheme.sansStyle(size: 14, wght: 580, color: t.ink, height: 1.25),
                    ),
                    Text(
                      request.title,
                      style: AppTheme.sansStyle(size: 12.5, wght: 420, color: t.inkMuted, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (request.detail.isNotEmpty) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: SyntaxCodeBlock(
                  code: request.detail,
                  language: 'diff',
                  showHeader: false,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): () =>
                  onDecision(ApprovalDecision.approve),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  onDecision(ApprovalDecision.deny),
            },
            child: Focus(
              autofocus: true,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => onDecision(ApprovalDecision.approve),
                    child: const Text('Allow once'),
                  ),
                  if (request.allowAlways)
                    OutlinedButton(
                      onPressed: () => onDecision(ApprovalDecision.approveAlways),
                      child: const Text('Allow for this chat'),
                    ),
                  TextButton(
                    onPressed: () => onDecision(ApprovalDecision.deny),
                    child: const Text('Deny'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
