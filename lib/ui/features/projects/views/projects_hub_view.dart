import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../../workspace/views/workspace_sidebar.dart';

/// Claude Desktop Projects Hub: browse local repositories, configure per-project
/// custom instructions (`APSARA.md` / context), and jump straight into coding.
class ProjectsHubView extends StatelessWidget {
  const ProjectsHubView({
    super.key,
    required this.workspaces,
    required this.chat,
    required this.platform,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;

  Future<void> _editInstructions(BuildContext context, String path) async {
    final ctrl = TextEditingController(text: platform.instructionsFor(path));
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Project instructions · ${p.basename(path)}',
          style: AppTheme.serifStyle(size: 20, wght: 500, color: ctx.tokens.ink),
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Custom conventions, build commands, or architectural guidelines Apsara should follow inside this workspace.',
                style: AppTheme.sansStyle(size: 13, wght: 420, color: ctx.tokens.inkMuted),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                minLines: 5,
                maxLines: 9,
                style: AppTheme.sansStyle(size: 13.5, wght: 420, color: ctx.tokens.ink),
                decoration: const InputDecoration(
                  hintText: 'e.g. Always run `pytest -q` before finishing. Prefer immutable dataclasses…',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save instructions')),
        ],
      ),
    );
    if (saved == true) {
      platform.setInstructionsFor(path, ctrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: Listenable.merge([workspaces, platform]),
      builder: (context, _) {
        final paths = workspaces.recent;

        return LayoutBuilder(
          builder: (context, viewport) {
            final compact = viewport.maxWidth < 680;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(compact ? 20 : 36, 28, compact ? 20 : 36, 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 940),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FadeSlideIn(
                        offsetY: 6,
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: compact ? viewport.maxWidth : 640),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Projects',
                                    style: AppTheme.serifStyle(
                                      size: 32,
                                      wght: 430,
                                      opsz: 36,
                                      color: t.ink,
                                      letterSpacing: -0.5,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Mount local repositories with persistent instructions, isolated checkpoints, and MCP tools.',
                                    style: AppTheme.sansStyle(size: 14, wght: 415, color: t.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () async {
                                await pickAndOpenWorkspace(workspaces, chat);
                                if (workspaces.current != null) {
                                  platform.setSection(NavSection.chat);
                                }
                          },
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('New project'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (paths.isEmpty)
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 50),
                      child: HoverLiftCard(
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 38),
                        onTap: () async {
                          await pickAndOpenWorkspace(workspaces, chat);
                          if (workspaces.current != null) platform.setSection(NavSection.chat);
                        },
                        child: Center(
                          child: Column(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: t.subtle,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Icon(Icons.folder_open_rounded, size: 22, color: t.inkSecondary),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Open your first local project',
                                style: AppTheme.serifStyle(size: 19, wght: 500, color: t.ink),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Choose any directory on your Mac to let Apsara read files, propose diffs, and verify changes.',
                                textAlign: TextAlign.center,
                                style: AppTheme.sansStyle(size: 13.5, wght: 420, color: t.inkMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 640 ? 2 : 1;
                        const spacing = 14.0;
                        final width = (constraints.maxWidth - (cols - 1) * spacing) / cols;

                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            for (var i = 0; i < paths.length; i++)
                              SizedBox(
                                width: width,
                                child: FadeSlideIn(
                                  delay: Duration(milliseconds: i * 30),
                                  offsetY: 10,
                                  child: _ProjectCard(
                                    path: paths[i],
                                    active: paths[i] == workspaces.current,
                                    instructions: platform.instructionsFor(paths[i]),
                                    onOpen: () async {
                                      await openWorkspace(workspaces, chat, paths[i]);
                                      platform.setSection(NavSection.chat);
                                    },
                                    onConfigure: () => _editInstructions(context, paths[i]),
                                    onRemove: () => workspaces.forget(paths[i]),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        );
          },
        );
      },
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.path,
    required this.active,
    required this.instructions,
    required this.onOpen,
    required this.onConfigure,
    required this.onRemove,
  });

  final String path;
  final bool active;
  final String instructions;
  final VoidCallback onOpen;
  final VoidCallback onConfigure;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return HoverLiftCard(
      selected: active,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: active ? t.accent.withValues(alpha: 0.14) : t.subtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.folder_outlined,
                  size: 18,
                  color: active ? t.accent : t.inkSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.basename(path),
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.serifStyle(size: 17, wght: 530, color: t.ink, height: 1.2),
                    ),
                    Text(
                      path,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.monoStyle(size: 11, wght: 400, color: t.inkFaint, height: 1.3),
                    ),
                  ],
                ),
              ),
              if (active)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.success.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Active',
                    style: AppTheme.sansStyle(size: 11, wght: 560, color: t.success),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            instructions.isEmpty
                ? 'No custom project instructions yet. Click Instructions to set workspace conventions.'
                : instructions,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.sansStyle(
              size: 12.8,
              wght: 420,
              color: instructions.isEmpty ? t.inkFaint : t.inkMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                ),
                onPressed: onConfigure,
                icon: const Icon(Icons.tune_rounded, size: 14),
                label: const Text('Instructions'),
              ),
              const Spacer(),
              ChromeIconButton(
                icon: Icons.delete_outline_rounded,
                size: 16,
                tooltip: 'Remove from recent projects',
                onPressed: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
