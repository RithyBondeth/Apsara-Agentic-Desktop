import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:provider/provider.dart';

import '../../../../domain/models/agent_event.dart';
import '../../../../domain/models/artifact_item.dart';
import '../../../../domain/models/chat_message.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../settings/view_models/preferences_view_model.dart';

class MessageTile extends StatelessWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.activeArtifactId,
    required this.onOpenArtifact,
    this.onRetry,
    this.onFork,
    this.onEditUserMessage,
  });

  final ChatMessage message;
  final String? activeArtifactId;
  final ValueChanged<ArtifactItem> onOpenArtifact;
  final VoidCallback? onRetry;
  final VoidCallback? onFork;
  final ValueChanged<String>? onEditUserMessage;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      duration: ClaudeMotion.fast,
      offsetY: 4,
      child: message.role == MessageRole.user
          ? _ClaudeUserMessage(
              message,
              onEdit: onEditUserMessage,
            )
          : _ClaudeAssistantTurn(
              message: message,
              activeArtifactId: activeArtifactId,
              onOpenArtifact: onOpenArtifact,
              onRetry: onRetry,
              onFork: onFork,
            ),
    );
  }
}

/// Authentic Claude Desktop user message:
/// Soft `#F0EEE6` (`dark: #2F2E2A`) rounded card with the user's circular monogram avatar
/// tucked inside the top-left of the pill, styled `@file` / `/skill` tokens,
/// inline Edit & Re-run, and hover Copy icon.
class _ClaudeUserMessage extends StatefulWidget {
  const _ClaudeUserMessage(this.message, {this.onEdit});

  final ChatMessage message;
  final ValueChanged<String>? onEdit;

  @override
  State<_ClaudeUserMessage> createState() => _ClaudeUserMessageState();
}

class _ClaudeUserMessageState extends State<_ClaudeUserMessage> {
  static final _tokenPattern = RegExp(r'(^|[\s(])(@[\w./\-]+|/[a-z][a-z0-9\-_]*)');

  bool _hovered = false;
  bool _editing = false;
  late final TextEditingController _editController = TextEditingController(text: widget.message.text);
  late final FocusNode _editFocus = FocusNode(onKeyEvent: _handleEditKey);

  @override
  void didUpdateWidget(_ClaudeUserMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.text != widget.message.text && !_editing) {
      _editController.text = widget.message.text;
    }
  }

  @override
  void dispose() {
    _editController.dispose();
    _editFocus.dispose();
    super.dispose();
  }

  KeyEventResult _handleEditKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _cancelEdit();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter && !HardwareKeyboard.instance.isShiftPressed) {
      _commitEdit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _startEdit() {
    _editController.text = widget.message.text;
    _editController.selection = TextSelection.collapsed(offset: _editController.text.length);
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _editFocus.requestFocus();
    });
  }

  void _cancelEdit() {
    setState(() => _editing = false);
  }

  void _commitEdit() {
    final trimmed = _editController.text.trim();
    if (trimmed.isEmpty) return;
    setState(() => _editing = false);
    widget.onEdit?.call(trimmed);
  }

  TextSpan _buildRichPrompt(String text, ApsaraTokens t) {
    final baseStyle = AppTheme.sansStyle(size: 15, wght: 425, color: t.ink, height: 1.5);
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _tokenPattern.allMatches(text)) {
      final prefix = match.group(1) ?? '';
      final token = match.group(2) ?? '';
      final tokenStart = match.start + prefix.length;
      if (tokenStart > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, tokenStart), style: baseStyle));
      }
      final isSlash = token.startsWith('/');
      spans.add(
        TextSpan(
          text: token,
          style: AppTheme.monoStyle(
            size: 13.4,
            wght: 560,
            color: isSlash ? t.accent : t.thinkingAccent,
            height: 1.5,
          ).copyWith(
            backgroundColor: (isSlash ? t.accent : t.thinkingAccent).withValues(alpha: 0.11),
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
    }
    return TextSpan(children: spans, style: baseStyle);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (initials, avatarColor) = context.select<PreferencesViewModel, (String, Color)>(
      (p) => (p.initials, p.avatarColor),
    );

    if (_editing) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: t.bg000,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: t.borderFocus, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _editController,
                focusNode: _editFocus,
                minLines: 1,
                maxLines: 6,
                style: AppTheme.sansStyle(size: 15, wght: 425, color: t.ink, height: 1.5),
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Esc cancel · ↵ send',
                    style: AppTheme.sansStyle(size: 11, wght: 430, color: t.inkFaint),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _cancelEdit,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      minimumSize: Size.zero,
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _commitEdit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      minimumSize: Size.zero,
                    ),
                    child: const Text('Save & Send'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              decoration: BoxDecoration(
                color: t.userBubble,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: UserAvatarBadge(
                      initials: initials,
                      backgroundColor: avatarColor,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2.5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.message.attachments.isNotEmpty) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final att in widget.message.attachments) ...[
                                  if (att.isImage && File(att.path).existsSync())
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        File(att.path),
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                      decoration: BoxDecoration(
                                        color: t.card.withValues(alpha: 0.75),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: t.border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            att.isImage ? Icons.image_outlined : Icons.description_outlined,
                                            size: 13.5,
                                            color: t.accent,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            att.name,
                                            style: AppTheme.sansStyle(size: 12, wght: 510, color: t.ink),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 7),
                          ],
                          SelectableText.rich(_buildRichPrompt(widget.message.text, t)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: _hovered ? 1.0 : 0.0,
              duration: ClaudeMotion.fast,
              child: IgnorePointer(
                ignoring: !_hovered,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, top: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CopyIconButton(textToCopy: widget.message.text, size: 13.5),
                      if (widget.onEdit != null) ...[
                        const SizedBox(width: 2),
                        ChromeIconButton(
                          icon: Icons.edit_outlined,
                          size: 14,
                          tooltip: 'Edit prompt',
                          onPressed: _startEdit,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Authentic Claude Desktop assistant turn:
/// 1. Collapsible Extended Thinking disclosure (`Thought for 2s`)
/// 2. Collapsible MCP / Workspace Tools disclosure (`Used 2 tools`)
/// 3. Variable editorial serif prose (`Source Serif 4`) + fenced code copy blocks
/// 4. Inline clickable Claude Artifact Cards that open the right-hand split-pane
/// 5. Hover action bar (`Copy`, `Good` / `Bad` feedback toggles, `Retry`, status)
class _ClaudeAssistantTurn extends StatefulWidget {
  const _ClaudeAssistantTurn({
    required this.message,
    required this.activeArtifactId,
    required this.onOpenArtifact,
    this.onRetry,
    this.onFork,
  });

  final ChatMessage message;
  final String? activeArtifactId;
  final ValueChanged<ArtifactItem> onOpenArtifact;
  final VoidCallback? onRetry;
  final VoidCallback? onFork;

  @override
  State<_ClaudeAssistantTurn> createState() => _ClaudeAssistantTurnState();
}

class _ClaudeAssistantTurnState extends State<_ClaudeAssistantTurn> {
  bool _hovered = false;
  int _feedback = 0; // 0 = none, 1 = up, -1 = down

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    final useSerif = context.select<PreferencesViewModel, bool>((p) => p.chatFontSerif);
    final bodyText = useSerif
        ? AppTheme.serifStyle(size: 16.4, wght: 405, opsz: 17, color: t.ink, height: 1.68)
        : AppTheme.sansStyle(size: 15.2, wght: 420, color: t.ink, height: 1.62);
    final boldText = useSerif
        ? AppTheme.serifStyle(size: 16.4, wght: 610, opsz: 17, color: t.ink, height: 1.68)
        : AppTheme.sansStyle(size: 15.2, wght: 610, color: t.ink, height: 1.62);
    final message = widget.message;
    final artifacts = message.text.isEmpty
        ? const <ArtifactItem>[]
        : ArtifactItem.extractFromMarkdown(message.id, message.text);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.thinking.isNotEmpty) ...[
              _ExtendedThinkingCard(
                thinking: message.thinking,
                seconds: message.thinkingSeconds,
                activelyThinking: message.isThinkingActively,
              ),
              const SizedBox(height: 10),
            ],
            if (message.tools.isNotEmpty) ...[
              _CollapsibleToolsCard(tools: message.tools),
              const SizedBox(height: 14),
            ],
            if (message.isStreaming &&
                message.thinking.isEmpty &&
                message.text.isEmpty &&
                message.tools.isEmpty)
              _ThinkingRow(phase: message.phase ?? RunPhase.planning),
            if (message.text.isNotEmpty)
              MarkdownBody(
                data: message.text,
                selectable: true,
                builders: {'pre': _ClaudeCodeBlockBuilder()},
                styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                  p: bodyText,
                  strong: boldText,
                  em: bodyText.copyWith(fontStyle: FontStyle.italic),
                  h1: AppTheme.serifStyle(size: 24, wght: 570, opsz: 28, color: t.ink, height: 1.3),
                  h2: AppTheme.serifStyle(size: 20, wght: 560, opsz: 22, color: t.ink, height: 1.35),
                  h3: AppTheme.serifStyle(size: 17.5, wght: 570, opsz: 18, color: t.ink, height: 1.4),
                  listBullet: AppTheme.serifStyle(size: 16, wght: 450, color: t.inkMuted),
                  blockSpacing: 15,
                  code: AppTheme.monoStyle(size: 13, wght: 450, color: t.ink).copyWith(
                    backgroundColor: t.subtle.withValues(alpha: 0.7),
                  ),
                  codeblockPadding: EdgeInsets.zero,
                  codeblockDecoration: const BoxDecoration(),
                  blockquotePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  blockquoteDecoration: BoxDecoration(
                    border: Border(left: BorderSide(color: t.borderStrong, width: 2.5)),
                  ),
                ),
              ),
            if (message.isStreaming && message.text.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: _StreamingCursorBar(),
              ),
            if (artifacts.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final art in artifacts)
                _InlineArtifactCard(
                  artifact: art,
                  selected: art.id == widget.activeArtifactId,
                  onTap: () => widget.onOpenArtifact(art),
                ),
            ],
            if (message.isStreaming && (message.text.isNotEmpty || message.tools.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _ThinkingRow(phase: message.phase ?? RunPhase.executing),
              ),
            if (message.error != null) _ErrorNotice(message: message.error!),
            if (message.outcome != null) ...[
              const SizedBox(height: 8),
              _TurnActionBar(
                outcome: message.outcome!,
                textToCopy: message.text,
                elapsedLabel: message.elapsedLabel,
                toolCount: message.tools.length,
                visible: _hovered || _feedback != 0,
                feedback: _feedback,
                onFeedback: (v) => setState(() => _feedback = _feedback == v ? 0 : v),
                onRetry: widget.onRetry,
                onFork: widget.onFork,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Claude Desktop's signature collapsible Extended Thinking block (`Thought for 2s`).
class _ExtendedThinkingCard extends StatefulWidget {
  const _ExtendedThinkingCard({
    required this.thinking,
    required this.seconds,
    required this.activelyThinking,
  });

  final String thinking;
  final int? seconds;
  final bool activelyThinking;

  @override
  State<_ExtendedThinkingCard> createState() => _ExtendedThinkingCardState();
}

class _ExtendedThinkingCardState extends State<_ExtendedThinkingCard> {
  bool _expanded = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final showBody = _expanded || widget.activelyThinking;
    final label = widget.activelyThinking
        ? 'Thinking…'
        : widget.seconds != null
            ? 'Thought for ${widget.seconds}s'
            : 'Thought process';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.activelyThinking) ...[
                    const ApsaraMascot(
                      state: ApsaraMascotState.thinking,
                      height: 22,
                      interactive: false,
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: AppTheme.sansStyle(
                      size: 13,
                      wght: 470,
                      color: _hovered ? t.ink : t.inkMuted,
                    ),
                  ),
                  const SizedBox(width: 3),
                  AnimatedRotation(
                    turns: showBody ? 0.25 : 0.0,
                    duration: ClaudeMotion.fast,
                    curve: ClaudeMotion.springOut,
                    child: Icon(Icons.chevron_right_rounded, size: 16, color: t.inkFaint),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: ClaudeMotion.medium,
          curve: ClaudeMotion.springOut,
          alignment: Alignment.topLeft,
          child: showBody
              ? Container(
                  margin: const EdgeInsets.only(left: 5, top: 4, bottom: 4),
                  padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: t.borderStrong, width: 1.5)),
                  ),
                  child: SelectableText(
                    widget.thinking.trim(),
                    style: AppTheme.serifStyle(
                      size: 14.5,
                      wght: 390,
                      color: t.inkMuted,
                      fontStyle: FontStyle.italic,
                      height: 1.55,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Clickable inline Claude Artifact Card (`[ </> ]  lib/engine_bridge.dart · Code · Dart  [v1]`).
class _InlineArtifactCard extends StatefulWidget {
  const _InlineArtifactCard({
    required this.artifact,
    required this.selected,
    required this.onTap,
  });

  final ArtifactItem artifact;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_InlineArtifactCard> createState() => _InlineArtifactCardState();
}

class _InlineArtifactCardState extends State<_InlineArtifactCard> {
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
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          curve: ClaudeMotion.smooth,
          constraints: const BoxConstraints(maxWidth: 400),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.subtle.withValues(alpha: 0.72)
                : (_hovered ? t.card : t.card.withValues(alpha: 0.85)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.selected
                  ? t.accent.withValues(alpha: 0.75)
                  : (_hovered ? t.borderFocus : t.border),
            ),
            boxShadow: [
              if (_hovered || widget.selected)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: t.subtle,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.artifact.kind == ArtifactKind.diff
                      ? Icons.difference_outlined
                      : Icons.code_rounded,
                  size: 18,
                  color: t.inkSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.artifact.title,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.sansStyle(size: 13.5, wght: 540, color: t.ink, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.artifact.subtitle} · Click to open artifact',
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.sansStyle(size: 11.5, wght: 420, color: t.inkFaint, height: 1.25),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: t.subtle,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'v${widget.artifact.version}',
                  style: AppTheme.sansStyle(size: 11, wght: 520, color: t.inkMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom Markdown builder for fenced `<pre><code class="language-xyz">` blocks:
/// renders Claude Desktop's code card with a top language bar and animated Copy button.
class _ClaudeCodeBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    var language = '';
    if (element.children != null && element.children!.isNotEmpty) {
      final first = element.children!.first;
      if (first is md.Element && first.tag == 'code') {
        final cls = first.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          language = cls.substring('language-'.length).trim();
        }
      }
    }
    final rawCode = element.textContent.trimRight();
    return SyntaxCodeBlock(code: rawCode, language: language);
  }
}

class _ThinkingRow extends StatelessWidget {
  const _ThinkingRow({required this.phase});

  final RunPhase phase;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (mascotState, label) = switch (phase) {
      RunPhase.planning => (ApsaraMascotState.thinking, 'Thinking…'),
      RunPhase.executing => (ApsaraMascotState.tools, 'Working…'),
      RunPhase.verifying => (ApsaraMascotState.verifying, 'Verifying changes…'),
      RunPhase.unknown => (ApsaraMascotState.tools, 'Working…'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: t.card.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border.withValues(alpha: 0.85)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ApsaraMascot(state: mascotState, height: 32, interactive: false),
          const SizedBox(width: 9),
          AnimatedSwitcher(
            duration: ClaudeMotion.fast,
            child: Text(
              label,
              key: ValueKey(label),
              style: AppTheme.serifStyle(
                size: 14.5,
                wght: 420,
                color: t.inkSecondary,
                fontStyle: FontStyle.italic,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const PixelActivityWave(),
        ],
      ),
    );
  }
}

/// Smoothly expanding/collapsing disclosure modeled after Claude Desktop's tool-use block.
class _CollapsibleToolsCard extends StatefulWidget {
  const _CollapsibleToolsCard({required this.tools});

  final List<ToolActivity> tools;

  @override
  State<_CollapsibleToolsCard> createState() => _CollapsibleToolsCardState();
}

class _CollapsibleToolsCardState extends State<_CollapsibleToolsCard> {
  bool _expanded = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final running = widget.tools.where((tool) => tool.status == ToolStatus.running).toList();
    final count = widget.tools.length;
    final headerText = running.isNotEmpty
        ? 'Running ${running.last.name}…'
        : count == 1
            ? 'Used ${widget.tools.single.name}'
            : 'Used $count tools';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: ClaudeMotion.fast,
        decoration: BoxDecoration(
          color: _hovered ? t.sidebar : t.sidebar.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _hovered ? t.borderStrong : t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    if (running.isNotEmpty)
                      const ApsaraMascot(
                        state: ApsaraMascotState.tools,
                        height: 22,
                        interactive: false,
                      )
                    else
                      Icon(Icons.handyman_outlined, size: 14, color: t.inkMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        headerText,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.sansStyle(size: 12.5, wght: 480, color: t.inkMuted),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: ClaudeMotion.medium,
                      curve: ClaudeMotion.springOut,
                      child: Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: t.inkFaint),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: ClaudeMotion.medium,
              curve: ClaudeMotion.springOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Column(
                      children: [
                        Divider(color: t.border, height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                          child: Column(
                            children: [
                              for (final tool in widget.tools) _ToolStepRow(tool: tool),
                            ],
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolStepRow extends StatelessWidget {
  const _ToolStepRow({required this.tool});

  final ToolActivity tool;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, color) = switch (tool.status) {
      ToolStatus.running => (Icons.more_horiz_rounded, t.inkMuted),
      ToolStatus.succeeded => (Icons.check_circle_outline_rounded, t.success),
      ToolStatus.failed => (Icons.error_outline_rounded, t.danger),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(tool.name, style: AppTheme.monoStyle(size: 12, wght: 480, color: t.ink)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tool.result ?? tool.summary,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.sansStyle(size: 12, wght: 420, color: t.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.danger.withValues(alpha: 0.3)),
      ),
      child: SelectableText(
        message,
        style: AppTheme.sansStyle(size: 13.5, wght: 440, color: t.danger),
      ),
    );
  }
}

class _TurnActionBar extends StatelessWidget {
  const _TurnActionBar({
    required this.outcome,
    required this.textToCopy,
    required this.visible,
    required this.feedback,
    required this.onFeedback,
    this.elapsedLabel,
    this.toolCount = 0,
    this.onRetry,
    this.onFork,
  });

  final TurnOutcome outcome;
  final String textToCopy;
  final String? elapsedLabel;
  final int toolCount;
  final bool visible;
  final int feedback;
  final ValueChanged<int> onFeedback;
  final VoidCallback? onRetry;
  final VoidCallback? onFork;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (note, color) = switch (outcome) {
      TurnOutcome.completedVerified => ('Verified', t.success),
      TurnOutcome.completedUnverified => ('Changes applied', t.inkFaint),
      TurnOutcome.completed => ('', t.inkFaint),
      TurnOutcome.blocked => ('Action declined', t.inkMuted),
      TurnOutcome.failed => ('Turn failed', t.danger),
      TurnOutcome.cancelled => ('Stopped', t.inkFaint),
    };

    final metaParts = <String>[
      ?elapsedLabel,
      if (toolCount > 0) '$toolCount ${toolCount == 1 ? 'tool' : 'tools'}',
    ];
    final metaLabel = metaParts.join(' · ');

    final leading = switch (outcome) {
      TurnOutcome.completedVerified => const ApsaraMascot(
          state: ApsaraMascotState.success,
          height: 22,
        ),
      TurnOutcome.failed => const ApsaraMascot(
          state: ApsaraMascotState.error,
          height: 22,
        ),
      TurnOutcome.blocked => const ApsaraMascot(
          state: ApsaraMascotState.approval,
          height: 22,
        ),
      _ => const ApsaraBrandIcon(size: 16, interactive: true),
    };

    return SizedBox(
      height: 30,
      child: Row(
        children: [
          leading,
          if (note.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(note, style: AppTheme.sansStyle(size: 12, wght: 450, color: color)),
          ],
          if (metaLabel.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              metaLabel,
              style: AppTheme.monoStyle(size: 10.8, wght: 440, color: t.inkFaint),
            ),
          ],
          const SizedBox(width: 6),
          AnimatedOpacity(
            opacity: visible ? 1.0 : 0.0,
            duration: ClaudeMotion.fast,
            child: IgnorePointer(
              ignoring: !visible,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (textToCopy.isNotEmpty) CopyIconButton(textToCopy: textToCopy, size: 14.5),
                  if (onFork != null)
                    ChromeIconButton(
                      icon: Icons.call_split_rounded,
                      size: 14.5,
                      tooltip: 'Branch from here',
                      onPressed: onFork,
                    ),
                  ChromeIconButton(
                    icon: feedback == 1 ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined,
                    size: 14.5,
                    active: feedback == 1,
                    tooltip: 'Good response',
                    onPressed: () => onFeedback(1),
                  ),
                  ChromeIconButton(
                    icon: feedback == -1 ? Icons.thumb_down_alt_rounded : Icons.thumb_down_alt_outlined,
                    size: 14.5,
                    active: feedback == -1,
                    tooltip: 'Issue with response',
                    onPressed: () => onFeedback(-1),
                  ),
                  if (onRetry != null)
                    ChromeIconButton(
                      icon: Icons.refresh_rounded,
                      size: 15.5,
                      tooltip: 'Retry response',
                      onPressed: onRetry,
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

/// Smooth pulsing Temple Gold caret shown beneath actively streaming assistant prose.
class _StreamingCursorBar extends StatefulWidget {
  const _StreamingCursorBar();

  @override
  State<_StreamingCursorBar> createState() => _StreamingCursorBarState();
}

class _StreamingCursorBarState extends State<_StreamingCursorBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context) ||
        Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!disabled && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _pulse.drive(
          Tween(begin: 0.25, end: 1.0).chain(CurveTween(curve: Curves.easeInOutSine)),
        ),
        child: Container(
          width: 8,
          height: 15,
          decoration: BoxDecoration(
            color: t.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
