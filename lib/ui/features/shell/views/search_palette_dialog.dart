import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../settings/views/settings_dialog.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../../workspace/views/workspace_sidebar.dart';

Future<void> showSearchPaletteDialog(
  BuildContext context, {
  required WorkspaceViewModel workspaces,
  required ChatViewModel chat,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => SearchPaletteDialog(workspaces: workspaces, chat: chat),
  );
}

/// Claude Desktop `⌘K` search & quick-command palette.
class SearchPaletteDialog extends StatefulWidget {
  const SearchPaletteDialog({
    super.key,
    required this.workspaces,
    required this.chat,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;

  @override
  State<SearchPaletteDialog> createState() => _SearchPaletteDialogState();
}

class _SearchPaletteDialogState extends State<SearchPaletteDialog> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final matches = widget.chat.searchThreads(_controller.text);

    return Dialog(
      alignment: const Alignment(0, -0.35),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 18, color: t.inkMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      style: AppTheme.sansStyle(size: 14.5, wght: 430, color: t.ink),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search chats and commands…',
                        hintStyle: AppTheme.sansStyle(size: 14.5, wght: 410, color: t.inkFaint),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: t.subtle,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text('ESC', style: AppTheme.sansStyle(size: 10.5, wght: 520, color: t.inkFaint)),
                  ),
                ],
              ),
            ),
            Divider(color: t.border, height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(8),
                children: [
                  if (_controller.text.trim().isEmpty) ...[
                    _PaletteHeader(label: 'Actions'),
                    _PaletteRow(
                      icon: Icons.add_circle_outline_rounded,
                      title: 'Start a new chat',
                      shortcut: '⌘N',
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.chat.newSession();
                      },
                    ),
                    _PaletteRow(
                      icon: Icons.folder_open_outlined,
                      title: 'Open project folder…',
                      onTap: () {
                        Navigator.of(context).pop();
                        pickAndOpenWorkspace(widget.workspaces, widget.chat);
                      },
                    ),
                    _PaletteRow(
                      icon: Icons.settings_outlined,
                      title: 'Settings, Profile & Code Theme',
                      shortcut: '⌘,',
                      onTap: () {
                        Navigator.of(context).pop();
                        openSettingsPage(context);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  _PaletteHeader(label: 'Chats'),
                  if (matches.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      child: Text(
                        'No matching conversations.',
                        style: AppTheme.sansStyle(size: 13, wght: 420, color: t.inkFaint),
                      ),
                    )
                  else
                    for (final thread in matches)
                      _PaletteRow(
                        icon: thread.starred ? Icons.star_rounded : Icons.chat_bubble_outline_rounded,
                        title: thread.title,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.chat.selectThread(thread.id);
                        },
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteHeader extends StatelessWidget {
  const _PaletteHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Text(
        label,
        style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint),
      ),
    );
  }
}

class _PaletteRow extends StatefulWidget {
  const _PaletteRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.shortcut,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? shortcut;

  @override
  State<_PaletteRow> createState() => _PaletteRowState();
}

class _PaletteRowState extends State<_PaletteRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 16, color: t.inkMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.title,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.sansStyle(size: 13.5, wght: 450, color: t.ink),
                ),
              ),
              if (widget.shortcut != null)
                Text(
                  widget.shortcut!,
                  style: AppTheme.sansStyle(size: 11.5, wght: 460, color: t.inkFaint),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
