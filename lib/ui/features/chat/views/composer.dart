import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../data/services/native_file_drop_service.dart';
import '../../../../data/services/workspace_indexer_service.dart';
import '../../../../domain/models/engine_info.dart';
import '../../../../domain/models/workspace_changes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/makor_widgets.dart';
import '../view_models/chat_view_model.dart';

typedef PromptSubmitCallback = void Function(String text, List<PromptAttachment> attachments);

/// Claude Desktop + Antigravity floating composer card with:
/// - `@file` fuzzy workspace file autocomplete popup (`↑`/`↓`, `Enter`/`Tab`, click)
/// - Native macOS Finder drag-and-drop + `📎` file/screenshot attachment tray
/// - Project folder pill, MCP Tools popover, Extended Thinking toggle, Style & Model selectors
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.enabled,
    required this.running,
    required this.workspacePath,
    required this.models,
    required this.selectedModel,
    required this.extendedThinking,
    required this.responseStyle,
    required this.connectors,
    required this.onToggleThinking,
    required this.onSelectStyle,
    required this.onToggleConnector,
    required this.onPickWorkspace,
    required this.onSelectModel,
    required this.onSend,
    required this.onStop,
    this.onSendWithAttachments,
    this.placeholder = 'How can I help you today?',
    this.minLines = 1,
  });

  final bool enabled;
  final bool running;
  final String? workspacePath;
  final List<EngineModel> models;
  final String? selectedModel;
  final bool extendedThinking;
  final ResponseStyle responseStyle;
  final List<LocalToolConnector> connectors;
  final VoidCallback onToggleThinking;
  final ValueChanged<ResponseStyle> onSelectStyle;
  final ValueChanged<String> onToggleConnector;
  final VoidCallback? onPickWorkspace;
  final ValueChanged<String>? onSelectModel;
  final ValueChanged<String> onSend;
  final PromptSubmitCallback? onSendWithAttachments;
  final VoidCallback onStop;
  final String placeholder;
  final int minLines;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  late final FocusNode _focus = FocusNode(onKeyEvent: _handleKeyEvent);
  final List<PromptAttachment> _attachments = [];
  List<String> _indexedFiles = const [];
  List<String> _mentionMatches = const [];
  int? _mentionStartOffset;
  int _selectedMentionIndex = 0;

  bool _focused = false;
  bool _hovered = false;
  NativeFileDropService? _dropService;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
    unawaited(_refreshFileIndex());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final drop = context.read<NativeFileDropService?>();
    if (drop != _dropService) {
      _dropService?.removeDropHandler(_onFilesDropped);
      _dropService = drop;
      _dropService?.addDropHandler(_onFilesDropped);
    }
  }

  @override
  void didUpdateWidget(Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspacePath != widget.workspacePath) {
      unawaited(_refreshFileIndex());
    }
  }

  @override
  void dispose() {
    _dropService?.removeDropHandler(_onFilesDropped);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _refreshFileIndex() async {
    final files = await WorkspaceIndexerService.indexWorkspace(widget.workspacePath);
    if (mounted) {
      setState(() => _indexedFiles = files);
    }
  }

  void _onFilesDropped(List<PromptAttachment> incoming) {
    if (!mounted || !widget.enabled) return;
    setState(() {
      for (final item in incoming) {
        if (!_attachments.any((existing) => existing.path == item.path)) {
          _attachments.add(item);
        }
      }
    });
    _focus.requestFocus();
  }

  Future<void> _pickAttachments() async {
    final files = await openFiles(confirmButtonText: 'Attach');
    if (files.isEmpty || !mounted) return;
    final items = <PromptAttachment>[];
    for (final xf in files) {
      int? size;
      try {
        final f = File(xf.path);
        if (f.existsSync()) size = f.lengthSync();
      } catch (_) {}
      items.add(PromptAttachment(path: xf.path, byteSize: size));
    }
    _onFilesDropped(items);
  }

  void _onTextChanged() {
    final text = _controller.text;
    final selection = _controller.selection;
    final cursor = selection.isValid ? selection.baseOffset : text.length;

    final token = _detectActiveAtMention(text, cursor);
    if (token == null) {
      if (_mentionMatches.isNotEmpty || _mentionStartOffset != null) {
        setState(() {
          _mentionMatches = const [];
          _mentionStartOffset = null;
          _selectedMentionIndex = 0;
        });
      } else {
        setState(() {});
      }
      return;
    }

    final matches = WorkspaceIndexerService.searchFiles(_indexedFiles, token.$2, limit: 7);
    setState(() {
      _mentionStartOffset = token.$1;
      _mentionMatches = matches;
      _selectedMentionIndex = 0;
    });
  }

  /// Returns `(atIndex, queryAfterAt)` when cursor is inside an `@file` token.
  static (int, String)? _detectActiveAtMention(String text, int cursor) {
    if (cursor <= 0 || cursor > text.length) return null;
    var i = cursor - 1;
    while (i >= 0) {
      final ch = text[i];
      if (ch == ' ' || ch == '\n' || ch == '\t') return null;
      if (ch == '@') {
        final validBoundary = i == 0 || text[i - 1] == ' ' || text[i - 1] == '\n' || text[i - 1] == '(';
        if (!validBoundary) return null;
        return (i, text.substring(i + 1, cursor));
      }
      i--;
    }
    return null;
  }

  void _applyMention(String filePath) {
    final start = _mentionStartOffset;
    if (start == null) return;
    final text = _controller.text;
    final cursor = _controller.selection.isValid ? _controller.selection.baseOffset : text.length;
    final insertion = '@$filePath ';
    final updated = text.replaceRange(start, cursor.clamp(start, text.length), insertion);
    final newCursor = start + insertion.length;

    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    setState(() {
      _mentionMatches = const [];
      _mentionStartOffset = null;
      _selectedMentionIndex = 0;
    });
    _focus.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    // 1. Intercept keys when `@file` autocomplete popup is open
    if (_mentionMatches.isNotEmpty) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() => _selectedMentionIndex = (_selectedMentionIndex + 1) % _mentionMatches.length);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() {
          _selectedMentionIndex =
              (_selectedMentionIndex - 1 + _mentionMatches.length) % _mentionMatches.length;
        });
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.tab) {
        _applyMention(_mentionMatches[_selectedMentionIndex]);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() {
          _mentionMatches = const [];
          _mentionStartOffset = null;
        });
        return KeyEventResult.handled;
      }
    }

    // 2. Enter submits (Shift+Enter inserts newline)
    if (event.logicalKey == LogicalKeyboardKey.enter && !HardwareKeyboard.instance.isShiftPressed) {
      _submit();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _submit() {
    final text = _controller.text;
    final hasContent = text.trim().isNotEmpty || _attachments.isNotEmpty;
    if (!widget.enabled || widget.running || !hasContent) return;

    final sentAttachments = List<PromptAttachment>.of(_attachments);
    _controller.clear();
    setState(() {
      _attachments.clear();
      _mentionMatches = const [];
      _mentionStartOffset = null;
    });

    if (widget.onSendWithAttachments != null) {
      widget.onSendWithAttachments!(text, sentAttachments);
    } else {
      widget.onSend(text);
    }
    _focus.requestFocus();
  }

  void _triggerAtButton() {
    final text = _controller.text;
    final prefix = text.isEmpty || text.endsWith(' ') || text.endsWith('\n') ? '@' : ' @';
    final updated = '$text$prefix';
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dropHover = context.watch<NativeFileDropService?>()?.draggingOverWindow ?? false;
    final hasContent = _controller.text.trim().isNotEmpty || _attachments.isNotEmpty;
    final canSend = widget.enabled && !widget.running && hasContent;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Floating `@file` fuzzy mention popover
        if (_mentionMatches.isNotEmpty)
          FadeSlideIn(
            duration: ClaudeMotion.fast,
            offsetY: 6,
            child: _AtMentionPopupCard(
              matches: _mentionMatches,
              selectedIndex: _selectedMentionIndex,
              onSelect: _applyMention,
            ),
          ),
        MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: ClaudeMotion.medium,
            curve: ClaudeMotion.springOut,
            decoration: BoxDecoration(
              color: dropHover ? t.accent.withValues(alpha: 0.05) : t.bg000,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: dropHover
                    ? t.accent
                    : _focused
                        ? t.borderFocus
                        : _hovered
                            ? t.borderStrong
                            : t.border,
                width: dropHover ? 1.6 : 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (_focused ? 0.36 : 0.22)
                        : (_focused ? 0.075 : 0.04),
                  ),
                  blurRadius: _focused ? 28 : 18,
                  offset: Offset(0, _focused ? 6 : 3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dropHover)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: t.accent.withValues(alpha: 0.11),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.upload_file_rounded, size: 15, color: t.accent),
                        const SizedBox(width: 7),
                        Text(
                          'Drop files or screenshots to attach to prompt',
                          style: AppTheme.sansStyle(size: 12.5, wght: 540, color: t.accent),
                        ),
                      ],
                    ),
                  ),
                if (_attachments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _attachments.length; i++)
                          _AttachmentChip(
                            attachment: _attachments[i],
                            onRemove: () => setState(() => _attachments.removeAt(i)),
                          ),
                      ],
                    ),
                  ),
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  autofocus: true,
                  minLines: widget.minLines,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  style: AppTheme.sansStyle(size: 15, wght: 420, color: t.ink, height: 1.5),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(18, 15, 18, 8),
                    hintText: widget.placeholder,
                    hintStyle: AppTheme.sansStyle(size: 15, wght: 405, color: t.inkFaint, height: 1.5),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 2, 11, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _WorkspaceAttachButton(
                                workspacePath: widget.workspacePath,
                                onTap: widget.running ? null : widget.onPickWorkspace,
                              ),
                              const SizedBox(width: 5),
                              _SmallComposerActionButton(
                                icon: Icons.attach_file_rounded,
                                tooltip: 'Attach files or images (or drag from Finder)',
                                onTap: widget.running ? null : _pickAttachments,
                              ),
                              const SizedBox(width: 5),
                              _SmallComposerActionButton(
                                icon: Icons.alternate_email_rounded,
                                tooltip: 'Mention workspace file (@file)',
                                onTap: widget.running ? null : _triggerAtButton,
                              ),
                              const SizedBox(width: 5),
                              _ToolsConnectorButton(
                                connectors: widget.connectors,
                                onToggle: widget.onToggleConnector,
                              ),
                              const SizedBox(width: 5),
                              _ExtendedThinkingButton(
                                active: widget.extendedThinking,
                                onTap: widget.onToggleThinking,
                              ),
                              const SizedBox(width: 5),
                              _StylePickerButton(
                                selected: widget.responseStyle,
                                onSelected: widget.onSelectStyle,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (widget.models.isNotEmpty) ...[
                        _ClaudeModelSelector(
                          models: widget.models,
                          selectedModel: widget.selectedModel,
                          onSelected: widget.running ? null : widget.onSelectModel,
                        ),
                        const SizedBox(width: 6),
                      ],
                      _SendOrStopButton(
                        running: widget.running,
                        canSend: canSend,
                        onSend: _submit,
                        onStop: widget.onStop,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AtMentionPopupCard extends StatelessWidget {
  const _AtMentionPopupCard({
    required this.matches,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<String> matches;
  final int selectedIndex;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.borderStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.09),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 5),
            child: Row(
              children: [
                Text(
                  'Workspace files',
                  style: AppTheme.sansStyle(size: 11, wght: 560, color: t.inkFaint),
                ),
                const Spacer(),
                Text(
                  '↑↓ navigate · ↵ insert',
                  style: AppTheme.sansStyle(size: 10.5, wght: 440, color: t.inkFaint),
                ),
              ],
            ),
          ),
          for (var i = 0; i < matches.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(matches[i]),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                decoration: BoxDecoration(
                  color: i == selectedIndex ? t.subtle : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.insert_drive_file_outlined,
                      size: 14.5,
                      color: i == selectedIndex ? t.accent : t.inkMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      p.basename(matches[i]),
                      style: AppTheme.sansStyle(
                        size: 12.8,
                        wght: i == selectedIndex ? 560 : 480,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        matches[i],
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.monoStyle(size: 11, color: t.inkFaint),
                      ),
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

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.attachment, required this.onRemove});

  final PromptAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final file = File(attachment.path);
    final canRenderThumb = attachment.isImage && file.existsSync();

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
      decoration: BoxDecoration(
        color: t.subtle.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canRenderThumb)
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Image.file(file, width: 22, height: 22, fit: BoxFit.cover),
            )
          else
            Icon(
              attachment.isImage ? Icons.image_outlined : Icons.description_outlined,
              size: 15,
              color: t.accent,
            ),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              attachment.name,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.sansStyle(size: 12, wght: 510, color: t.ink),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            attachment.sizeLabel,
            style: AppTheme.sansStyle(size: 10.5, wght: 430, color: t.inkFaint),
          ),
          const SizedBox(width: 5),
          GestureDetector(
            onTap: onRemove,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Icon(Icons.close_rounded, size: 14, color: t.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallComposerActionButton extends StatefulWidget {
  const _SmallComposerActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  State<_SmallComposerActionButton> createState() => _SmallComposerActionButtonState();
}

class _SmallComposerActionButtonState extends State<_SmallComposerActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 8.5),
            decoration: BoxDecoration(
              color: _hovered && widget.onTap != null ? t.subtle : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: t.border),
            ),
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: 15.5,
              color: _hovered ? t.ink : t.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceAttachButton extends StatefulWidget {
  const _WorkspaceAttachButton({required this.workspacePath, required this.onTap});

  final String? workspacePath;
  final VoidCallback? onTap;

  @override
  State<_WorkspaceAttachButton> createState() => _WorkspaceAttachButtonState();
}

class _WorkspaceAttachButtonState extends State<_WorkspaceAttachButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasWorkspace = widget.workspacePath != null;
    final label = hasWorkspace ? p.basename(widget.workspacePath!) : 'Select project folder';

    return Tooltip(
      message: widget.workspacePath ?? 'Open a local project folder',
      child: MouseRegion(
        cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 9.5),
            decoration: BoxDecoration(
              color: _hovered
                  ? t.subtle
                  : hasWorkspace
                      ? t.subtle.withValues(alpha: 0.6)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: hasWorkspace ? Colors.transparent : t.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasWorkspace ? Icons.folder_outlined : Icons.add_rounded,
                  size: 16,
                  color: _hovered ? t.ink : t.inkMuted,
                ),
                const SizedBox(width: 5.5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 145),
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sansStyle(
                      size: 12.5,
                      wght: 470,
                      color: _hovered ? t.ink : t.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolsConnectorButton extends StatefulWidget {
  const _ToolsConnectorButton({required this.connectors, required this.onToggle});

  final List<LocalToolConnector> connectors;
  final ValueChanged<String> onToggle;

  @override
  State<_ToolsConnectorButton> createState() => _ToolsConnectorButtonState();
}

class _ToolsConnectorButtonState extends State<_ToolsConnectorButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabledCount = widget.connectors.where((c) => c.enabled).length;

    return PopupMenuButton<String>(
      tooltip: 'Search and tools',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onToggle,
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 30,
          child: Text(
            'Workspace & MCP tools',
            style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint),
          ),
        ),
        for (final c in widget.connectors)
          PopupMenuItem<String>(
            value: c.id,
            height: 44,
            child: SizedBox(
              width: 230,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(c.name, style: AppTheme.sansStyle(size: 13, wght: 500, color: t.ink)),
                        Text(c.description, style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkFaint)),
                      ],
                    ),
                  ),
                  Icon(
                    c.enabled ? Icons.toggle_on_rounded : Icons.toggle_off_outlined,
                    size: 26,
                    color: c.enabled ? t.thinkingAccent : t.inkFaint,
                  ),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8.5),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: t.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 15.5, color: _hovered ? t.ink : t.inkMuted),
              if (enabledCount > 0) ...[
                const SizedBox(width: 5),
                Text(
                  '$enabledCount',
                  style: AppTheme.sansStyle(size: 11.5, wght: 540, color: t.thinkingAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExtendedThinkingButton extends StatefulWidget {
  const _ExtendedThinkingButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  State<_ExtendedThinkingButton> createState() => _ExtendedThinkingButtonState();
}

class _ExtendedThinkingButtonState extends State<_ExtendedThinkingButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = widget.active ? t.thinkingAccent : (_hovered ? t.ink : t.inkMuted);

    return Tooltip(
      message: widget.active ? 'Extended thinking: On' : 'Extended thinking: Off',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 8.5),
            decoration: BoxDecoration(
              color: widget.active
                  ? t.thinkingAccent.withValues(alpha: 0.11)
                  : (_hovered ? t.subtle : Colors.transparent),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: widget.active ? t.thinkingAccent.withValues(alpha: 0.38) : t.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 15.5, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StylePickerButton extends StatefulWidget {
  const _StylePickerButton({required this.selected, required this.onSelected});

  final ResponseStyle selected;
  final ValueChanged<ResponseStyle> onSelected;

  @override
  State<_StylePickerButton> createState() => _StylePickerButtonState();
}

class _StylePickerButtonState extends State<_StylePickerButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final customized = widget.selected != ResponseStyle.normal;

    return PopupMenuButton<ResponseStyle>(
      tooltip: 'Choose style',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onSelected,
      itemBuilder: (ctx) => [
        PopupMenuItem<ResponseStyle>(
          enabled: false,
          height: 30,
          child: Text('Choose style', style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint)),
        ),
        for (final s in ResponseStyle.values)
          PopupMenuItem<ResponseStyle>(
            value: s,
            height: 44,
            child: SizedBox(
              width: 210,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.label, style: AppTheme.sansStyle(size: 13, wght: 500, color: t.ink)),
                        Text(s.description, style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkFaint)),
                      ],
                    ),
                  ),
                  if (s == widget.selected) Icon(Icons.check_rounded, size: 16, color: t.accent),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8.5),
          decoration: BoxDecoration(
            color: customized
                ? t.thinkingAccent.withValues(alpha: 0.11)
                : (_hovered ? t.subtle : Colors.transparent),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: customized ? t.thinkingAccent.withValues(alpha: 0.38) : t.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.draw_outlined,
                size: 15.5,
                color: customized ? t.thinkingAccent : (_hovered ? t.ink : t.inkMuted),
              ),
              if (customized) ...[
                const SizedBox(width: 5),
                Text(
                  widget.selected.label,
                  style: AppTheme.sansStyle(size: 12, wght: 500, color: t.thinkingAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ClaudeModelSelector extends StatefulWidget {
  const _ClaudeModelSelector({
    required this.models,
    required this.selectedModel,
    required this.onSelected,
  });

  final List<EngineModel> models;
  final String? selectedModel;
  final ValueChanged<String>? onSelected;

  @override
  State<_ClaudeModelSelector> createState() => _ClaudeModelSelectorState();
}

class _ClaudeModelSelectorState extends State<_ClaudeModelSelector> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final active = widget.models.where((m) => m.id == widget.selectedModel).firstOrNull ?? widget.models.first;

    return PopupMenuButton<String>(
      enabled: widget.onSelected != null,
      tooltip: 'Select model',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onSelected,
      itemBuilder: (context) => [
        for (final m in widget.models)
          PopupMenuItem<String>(
            value: m.id,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: SizedBox(
              width: 245,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                m.label,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.serifStyle(
                                  size: 14.5,
                                  wght: m.id == active.id ? 540 : 440,
                                  color: t.ink,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (m.free) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: t.subtle,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Free',
                                  style: AppTheme.sansStyle(size: 10.5, wght: 520, color: t.inkMuted),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.provider.isEmpty ? m.id : m.provider,
                          style: AppTheme.sansStyle(size: 11.5, wght: 410, color: t.inkFaint, height: 1.25),
                        ),
                      ],
                    ),
                  ),
                  if (m.id == active.id) Icon(Icons.check_rounded, size: 17, color: t.thinkingAccent),
                ],
              ),
            ),
          ),
      ],
      child: MouseRegion(
        cursor: widget.onSelected != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: _hovered ? t.subtle.withValues(alpha: 0.7) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                active.label,
                style: AppTheme.serifStyle(
                  size: 13.8,
                  wght: 460,
                  color: _hovered ? t.ink : t.inkMuted,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: _hovered ? t.ink : t.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendOrStopButton extends StatefulWidget {
  const _SendOrStopButton({
    required this.running,
    required this.canSend,
    required this.onSend,
    required this.onStop,
  });

  final bool running;
  final bool canSend;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  State<_SendOrStopButton> createState() => _SendOrStopButtonState();
}

class _SendOrStopButtonState extends State<_SendOrStopButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final interactive = widget.running || widget.canSend;

    final Color bg;
    final Color fg;
    if (widget.running) {
      bg = _hovered ? t.ink : t.subtle;
      fg = _hovered ? t.canvas : t.ink;
    } else if (widget.canSend) {
      bg = _hovered ? t.accentHover : t.accent;
      fg = Colors.white;
    } else {
      bg = t.subtle.withValues(alpha: 0.75);
      fg = t.inkFaint;
    }

    return Tooltip(
      message: widget.running ? 'Stop response' : 'Send message (Enter)',
      child: MouseRegion(
        cursor: interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: interactive ? (_) => setState(() => _pressed = true) : null,
          onTapUp: interactive ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: interactive ? () => setState(() => _pressed = false) : null,
          onTap: widget.running ? widget.onStop : (widget.canSend ? widget.onSend : null),
          child: AnimatedScale(
            scale: _pressed ? 0.91 : 1.0,
            duration: ClaudeMotion.micro,
            curve: ClaudeMotion.springOut,
            child: AnimatedContainer(
              duration: ClaudeMotion.fast,
              curve: ClaudeMotion.smooth,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(widget.running ? 16 : 10),
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: ClaudeMotion.fast,
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.running ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                  key: ValueKey(widget.running),
                  size: 17,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
