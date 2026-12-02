import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';

Future<void> showShortcutsSheetDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.38),
    builder: (_) => const _ShortcutsSheetDialog(),
  );
}

class _ShortcutsSheetDialog extends StatelessWidget {
  const _ShortcutsSheetDialog();

  static const _groups = [
    (
      'Workspace & Navigation',
      [
        (['⌘', 'N'], 'Start a new chat'),
        (['⌘', 'O'], 'Open project folder'),
        (['⌘', 'K'], 'Search chats & commands'),
        (['⌘', 'B'], 'Toggle left sidebar'),
        (['⌘', ','], 'Open Settings & Code Themes'),
        (['⌘', '1–6'], 'Switch Chat, Browser, Projects, Plugins, Automations, Remote'),
      ],
    ),
    (
      'Split-Pane & Diagnostics',
      [
        (['⌘', '⇧', 'D'], 'Toggle Workspace Git Diff & Checkpoints'),
        (['⌘', '⇧', 'B'], 'Toggle Split-Pane Built-in Browser'),
        (['⌘', 'J'], 'Toggle Engine Output drawer'),
        (['⌘', '/'], 'Open this keyboard shortcuts guide'),
      ],
    ),
    (
      'Chat & Composer',
      [
        (['⌘', 'L'], 'Focus the prompt composer'),
        (['@'], 'Fuzzy-search workspace files'),
        (['/'], 'Insert an enabled slash skill'),
        (['↑'], 'Recall previous prompt (when composer is empty)'),
        (['⇧', '↵'], 'Insert a newline in prompt'),
      ],
    ),
    (
      'Tool Approvals',
      [
        (['⌘', '↵'], 'Approve gated tool call'),
        (['Esc'], 'Deny gated tool call or dismiss popovers'),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Dialog(
      backgroundColor: t.card,
      insetPadding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 14),
              child: Row(
                children: [
                  const ApsaraBrandIcon(size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Keyboard Shortcuts',
                          style: AppTheme.serifStyle(size: 20, wght: 520, color: t.ink, height: 1.2),
                        ),
                        Text(
                          'Navigate Apsara Desktop without lifting your hands from the keyboard.',
                          style: AppTheme.sansStyle(size: 12.5, wght: 420, color: t.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  ChromeIconButton(
                    icon: Icons.close_rounded,
                    size: 18,
                    tooltip: 'Close (Esc)',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: t.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 20,
                  children: [
                    for (final (title, items) in _groups)
                      SizedBox(
                        width: 320,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTheme.sansStyle(size: 11.5, wght: 620, color: t.accent),
                            ),
                            const SizedBox(height: 10),
                            for (final (keys, label) in items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: AppTheme.sansStyle(
                                          size: 12.8,
                                          wght: 430,
                                          color: t.inkSecondary,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var i = 0; i < keys.length; i++) ...[
                                          if (i > 0) const SizedBox(width: 3),
                                          _Keycap(keys[i]),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3),
      decoration: BoxDecoration(
        color: t.subtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: t.borderStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            offset: const Offset(0, 1),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTheme.monoStyle(size: 11, wght: 580, color: t.ink, height: 1.1),
      ),
    );
  }
}
