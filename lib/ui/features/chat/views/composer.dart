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
import '../../../../domain/models/platform_models.dart';
import '../../../../domain/models/workspace_changes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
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
    this.onRefreshModels,
    required this.onSend,
    required this.onStop,
    this.onSendWithAttachments,
    this.skills = const [],
    this.lastUserPrompt,
    this.focusTick = 0,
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
  final List<SkillEntry> skills;
  final String? lastUserPrompt;
  final int focusTick;
  final VoidCallback onToggleThinking;
  final ValueChanged<ResponseStyle> onSelectStyle;
  final ValueChanged<String> onToggleConnector;
  final VoidCallback? onPickWorkspace;
  final ValueChanged<String>? onSelectModel;
  final VoidCallback? onRefreshModels;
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

  List<SkillEntry> _slashMatches = const [];
  int? _slashStartOffset;
  int _selectedSlashIndex = 0;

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
    if (oldWidget.focusTick != widget.focusTick) {
      _focus.requestFocus();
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
    var added = 0;
    setState(() {
      for (final item in incoming) {
        if (!_attachments.any((existing) => existing.path == item.path)) {
          _attachments.add(item);
          added++;
        }
      }
    });
    if (added > 0) {
      ApsaraToast.show(
        context,
        added == 1 ? 'Attached ${incoming.first.name}' : 'Attached $added files',
        icon: Icons.attach_file_rounded,
      );
    }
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

    final atToken = _detectActivePrefixToken(text, cursor, '@');
    if (atToken != null) {
      final matches = WorkspaceIndexerService.searchFiles(_indexedFiles, atToken.$2, limit: 7);
      setState(() {
        _mentionStartOffset = atToken.$1;
        _mentionMatches = matches;
        _selectedMentionIndex = 0;
        _slashMatches = const [];
        _slashStartOffset = null;
        _selectedSlashIndex = 0;
      });
      return;
    }

    final slashToken = _detectActivePrefixToken(text, cursor, '/');
    if (slashToken != null && widget.skills.isNotEmpty) {
      final q = slashToken.$2.toLowerCase();
      final matches = widget.skills
          .where(
            (s) =>
                s.enabled &&
                (q.isEmpty ||
                    s.slashCommand.toLowerCase().contains(q) ||
                    s.name.toLowerCase().contains(q) ||
                    s.description.toLowerCase().contains(q)),
          )
          .take(6)
          .toList();
      setState(() {
        _slashStartOffset = slashToken.$1;
        _slashMatches = matches;
        _selectedSlashIndex = 0;
        _mentionMatches = const [];
        _mentionStartOffset = null;
        _selectedMentionIndex = 0;
      });
      return;
    }

    if (_mentionMatches.isNotEmpty ||
        _mentionStartOffset != null ||
        _slashMatches.isNotEmpty ||
        _slashStartOffset != null) {
      setState(() {
        _mentionMatches = const [];
        _mentionStartOffset = null;
        _selectedMentionIndex = 0;
        _slashMatches = const [];
        _slashStartOffset = null;
        _selectedSlashIndex = 0;
      });
    } else {
      setState(() {});
    }
  }

  /// Returns `(triggerIndex, queryAfterTrigger)` when cursor is inside an `@file` or `/skill` token.
  static (int, String)? _detectActivePrefixToken(String text, int cursor, String trigger) {
    if (cursor <= 0 || cursor > text.length) return null;
    var i = cursor - 1;
    while (i >= 0) {
      final ch = text[i];
      if (ch == ' ' || ch == '\n' || ch == '\t') return null;
      if (ch == trigger) {
        final validBoundary = i == 0 || text[i - 1] == ' ' || text[i - 1] == '\n' || text[i - 1] == '(';
        if (!validBoundary) return null;
        return (i, text.substring(i + 1, cursor));
      }
      i--;
    }
    return null;
  }

  void _applySlashSkill(SkillEntry skill) {
    final start = _slashStartOffset;
    if (start == null) return;
    final text = _controller.text;
    final cursor = _controller.selection.isValid ? _controller.selection.baseOffset : text.length;
    final insertion = '${skill.slashCommand} ';
    final updated = text.replaceRange(start, cursor.clamp(start, text.length), insertion);
    final newCursor = start + insertion.length;

    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    setState(() {
      _slashMatches = const [];
      _slashStartOffset = null;
      _selectedSlashIndex = 0;
    });
    _focus.requestFocus();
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

    // 1b. Intercept keys when `/slash` skill popup is open
    if (_slashMatches.isNotEmpty) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() => _selectedSlashIndex = (_selectedSlashIndex + 1) % _slashMatches.length);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() {
          _selectedSlashIndex =
              (_selectedSlashIndex - 1 + _slashMatches.length) % _slashMatches.length;
        });
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.tab) {
        _applySlashSkill(_slashMatches[_selectedSlashIndex]);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() {
          _slashMatches = const [];
          _slashStartOffset = null;
        });
        return KeyEventResult.handled;
      }
    }

    // 1c. Up arrow in an empty composer recalls the last user prompt
    if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
        _controller.text.isEmpty &&
        widget.lastUserPrompt != null &&
        widget.lastUserPrompt!.isNotEmpty) {
      final recalled = widget.lastUserPrompt!;
      _controller.value = TextEditingValue(
        text: recalled,
        selection: TextSelection.collapsed(offset: recalled.length),
      );
      return KeyEventResult.handled;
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
      _slashMatches = const [];
      _slashStartOffset = null;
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

  void _triggerSlashButton() {
    final text = _controller.text;
    final prefix = text.isEmpty || text.endsWith(' ') || text.endsWith('\n') ? '/' : ' /';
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
        // Floating `/slash` skills popover
        if (_slashMatches.isNotEmpty)
          FadeSlideIn(
            duration: ClaudeMotion.fast,
            offsetY: 6,
            child: _SlashSkillPopupCard(
              matches: _slashMatches,
              selectedIndex: _selectedSlashIndex,
              onSelect: _applySlashSkill,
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
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: dropHover
                    ? t.accent
                    : _focused
                        ? t.borderFocus
                        : _hovered
                            ? t.borderStrong
                            : t.border,
                width: dropHover ? 1.5 : 1.0,
              ),
              boxShadow: [
                if (_focused)
                  BoxShadow(
                    color: t.accent.withValues(alpha: isDark ? 0.20 : 0.16),
                    blurRadius: 0,
                    offset: const Offset(3, 3),
                  ),
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (_focused ? 0.34 : 0.22)
                        : (_focused ? 0.06 : 0.035),
                  ),
                  blurRadius: _focused ? 18 : 12,
                  offset: Offset(0, _focused ? 4 : 2),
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
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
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
                              if (widget.skills.any((s) => s.enabled)) ...[
                                const SizedBox(width: 5),
                                _SmallComposerActionButton(
                                  icon: Icons.bolt_rounded,
                                  tooltip: 'Insert slash skill (/command)',
                                  onTap: widget.running ? null : _triggerSlashButton,
                                ),
                              ],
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
                          onRefresh: widget.onRefreshModels,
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
        borderRadius: BorderRadius.circular(6),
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

class _SlashSkillPopupCard extends StatelessWidget {
  const _SlashSkillPopupCard({
    required this.matches,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<SkillEntry> matches;
  final int selectedIndex;
  final ValueChanged<SkillEntry> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(6),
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
                  'Slash skills',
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
            InkWell(
              onTap: () => onSelect(matches[i]),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                color: i == selectedIndex ? t.subtle : Colors.transparent,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: i == selectedIndex
                            ? t.accent.withValues(alpha: 0.14)
                            : t.subtle.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        matches[i].slashCommand,
                        style: AppTheme.monoStyle(
                          size: 12,
                          wght: 580,
                          color: i == selectedIndex ? t.accent : t.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            matches[i].name,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.sansStyle(size: 12.5, wght: 540, color: t.ink),
                          ),
                          Text(
                            matches[i].description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkMuted),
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
    );
  }
}

class _AttachmentChip extends StatefulWidget {
  const _AttachmentChip({required this.attachment, required this.onRemove});

  final PromptAttachment attachment;
  final VoidCallback onRemove;

  @override
  State<_AttachmentChip> createState() => _AttachmentChipState();
}

class _AttachmentChipState extends State<_AttachmentChip> {
  bool _hovered = false;

  void _openLightbox(BuildContext context, File file) {
    final t = context.tokens;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: t.card,
          insetPadding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820, maxHeight: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  child: Row(
                    children: [
                      Icon(Icons.image_outlined, size: 16, color: t.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${widget.attachment.name} · ${widget.attachment.sizeLabel}',
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.sansStyle(size: 13, wght: 540, color: t.ink),
                        ),
                      ),
                      ChromeIconButton(
                        icon: Icons.close_rounded,
                        size: 17,
                        tooltip: 'Close preview',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: t.border),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(file, fit: BoxFit.contain),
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final attachment = widget.attachment;
    final file = File(attachment.path);
    final canRenderThumb = attachment.isImage && file.existsSync();

    if (canRenderThumb) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Tooltip(
          message: '${attachment.name} (${attachment.sizeLabel}) · Click to preview',
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                onTap: () => _openLightbox(context, file),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: AnimatedContainer(
                    duration: ClaudeMotion.fast,
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: _hovered ? t.accent : t.borderStrong,
                        width: _hovered ? 1.4 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: _hovered ? 0.12 : 0.05),
                          blurRadius: _hovered ? 10 : 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.file(file, fit: BoxFit.cover),
                  ),
                ),
              ),
              Positioned(
                top: -6,
                right: -6,
                child: GestureDetector(
                  onTap: widget.onRemove,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1E1C),
                        shape: BoxShape.circle,
                        border: Border.all(color: t.card, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.close_rounded, size: 11.5, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
            onTap: widget.onRemove,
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
              borderRadius: BorderRadius.circular(5),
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
              borderRadius: BorderRadius.circular(5),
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
            borderRadius: BorderRadius.circular(5),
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
              borderRadius: BorderRadius.circular(5),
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
            borderRadius: BorderRadius.circular(5),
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
    this.onRefresh,
  });

  final List<EngineModel> models;
  final String? selectedModel;
  final ValueChanged<String>? onSelected;
  final VoidCallback? onRefresh;

  @override
  State<_ClaudeModelSelector> createState() => _ClaudeModelSelectorState();
}

class _ClaudeModelSelectorState extends State<_ClaudeModelSelector> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final selected = widget.selectedModel;
    final active = widget.models.where((m) => m.id == selected).firstOrNull;
    // A model the engine no longer lists still has to be named correctly.
    final activeLabel = active?.label ?? (selected == null ? 'Select model' : selected.split('/').last);

    return PopupMenuButton<String>(
      enabled: widget.onSelected != null,
      tooltip: 'Select model',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: widget.onSelected,
      constraints: const BoxConstraints(maxWidth: 330, maxHeight: 480),
      itemBuilder: (context) => [
        for (final level in ModelLevel.values)
          if (widget.models.any((m) => m.level == level)) ...[
            PopupMenuItem<String>(
              enabled: false,
              height: 30,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
              child: Text(
                level.label,
                style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkMuted),
              ),
            ),
            for (final m in widget.models)
              if (m.level == level)
                PopupMenuItem<String>(
                  value: m.id,
                  enabled: m.available,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: _ModelMenuRow(model: m, selected: m.id == selected),
                ),
          ],
      ],
      child: MouseRegion(
        cursor: widget.onSelected != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) {
          setState(() => _hovered = true);
          widget.onRefresh?.call();
        },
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
                activeLabel,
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

class _ModelMenuRow extends StatelessWidget {
  const _ModelMenuRow({required this.model, required this.selected});

  final EngineModel model;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final detail = [
      if (model.provider.isNotEmpty) model.provider else model.id,
      if (model.price.isNotEmpty) model.price,
    ].join(' · ');
    // What stands between the user and this model comes before its description.
    final hint = !model.available
        ? model.note
        : !model.keyReady
            ? 'Needs an API key'
            : model.note.isNotEmpty
                ? model.note
                : model.description;

    return SizedBox(
      width: 290,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  model.label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.serifStyle(
                    size: 14.5,
                    wght: selected ? 540 : 440,
                    color: model.available ? t.ink : t.inkFaint,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.sansStyle(size: 11.5, wght: 410, color: t.inkMuted, height: 1.25),
                ),
                if (hint.isNotEmpty)
                  Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sansStyle(size: 11.5, wght: 410, color: t.inkFaint, height: 1.3),
                  ),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_rounded, size: 17, color: t.thinkingAccent),
        ],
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
      fg = t.accentInk;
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
                borderRadius: BorderRadius.circular(5),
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
