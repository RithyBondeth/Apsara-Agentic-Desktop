import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../domain/models/artifact_item.dart';
import '../../../../domain/models/platform_models.dart';
import '../../../core/code/code_theme.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../browser/view_models/browser_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../settings/view_models/preferences_view_model.dart';

/// Claude Desktop right-hand split-pane Artifacts viewer with live Code Theme selector.
class ArtifactPanel extends StatefulWidget {
  const ArtifactPanel({
    super.key,
    required this.artifact,
    required this.allArtifacts,
    required this.onSelectArtifact,
    required this.onClose,
  });

  final ArtifactItem artifact;
  final List<ArtifactItem> allArtifacts;
  final ValueChanged<ArtifactItem> onSelectArtifact;
  final VoidCallback onClose;

  @override
  State<ArtifactPanel> createState() => _ArtifactPanelState();
}

class _ArtifactPanelState extends State<ArtifactPanel> {
  bool _previewMode = false;

  Future<void> _saveArtifactToDisk(ArtifactItem art) async {
    final suggested = art.title.contains('.')
        ? p.basename(art.title)
        : '${art.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}.${art.language.isEmpty ? 'txt' : art.language}';
    final location = await getSaveLocation(suggestedName: suggested);
    if (location == null || !mounted) return;
    await File(location.path).writeAsString(art.content);
    if (!mounted) return;
    ApsaraToast.show(
      context,
      'Saved ${p.basename(location.path)}',
      icon: Icons.download_done_rounded,
    );
  }

  @override
  void didUpdateWidget(ArtifactPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artifact.id != widget.artifact.id) {
      _previewMode = widget.artifact.kind == ArtifactKind.markdown;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final codeTheme = context.select<PreferencesViewModel, CodeThemeId>((p) => p.codeTheme);
    final prefs = context.read<PreferencesViewModel>();
    final palette = CodeThemePalette.resolve(codeTheme, Theme.of(context).brightness);
    final art = widget.artifact;
    final supportsPreview = art.kind == ArtifactKind.markdown;

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 10, 10, 10),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.borderStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(-2, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header bar
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: t.sidebar.withValues(alpha: 0.6),
              border: Border(bottom: BorderSide(color: t.border)),
            ),
            child: Row(
              children: [
                if (supportsPreview) ...[
                  _ViewTogglePill(
                    preview: _previewMode,
                    onChanged: (v) => setState(() => _previewMode = v),
                  ),
                  const SizedBox(width: 12),
                ] else ...[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: t.subtle,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      art.kind == ArtifactKind.diff ? Icons.difference_outlined : Icons.code_rounded,
                      size: 15,
                      color: t.inkMuted,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        art.title,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.sansStyle(size: 13, wght: 560, color: t.ink, height: 1.2),
                      ),
                      Text(
                        art.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.sansStyle(size: 11, wght: 420, color: t.inkFaint, height: 1.2),
                      ),
                    ],
                  ),
                ),
                if (art.kind == ArtifactKind.html) ...[
                  Tooltip(
                    message: 'Render live in Built-in Browser',
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        minimumSize: Size.zero,
                      ),
                      onPressed: () {
                        final browser = context.read<BrowserViewModel>();
                        browser.openHtmlTab(title: art.title, html: art.content);
                        widget.onClose();
                        browser.toggleSplitPane(open: true);
                        context.read<PlatformViewModel>().setSection(NavSection.chat);
                      },
                      icon: const Icon(Icons.public_rounded, size: 13.5),
                      label: const Text('Run in Browser'),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                // Quick Code Theme selector right in the Artifact header
                PopupMenuButton<CodeThemeId>(
                  tooltip: 'Code theme (${prefs.codeTheme.label})',
                  position: PopupMenuPosition.under,
                  onSelected: (theme) {
                    prefs.setCodeTheme(theme);
                    ApsaraToast.show(
                      context,
                      'Code theme: ${theme.label}',
                      icon: Icons.palette_outlined,
                    );
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem<CodeThemeId>(
                      enabled: false,
                      height: 28,
                      child: Text(
                        'Code syntax theme',
                        style: AppTheme.sansStyle(size: 11.5, wght: 560, color: t.inkFaint),
                      ),
                    ),
                    for (final theme in CodeThemeId.values)
                      PopupMenuItem<CodeThemeId>(
                        value: theme,
                        height: 36,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                theme.label,
                                style: AppTheme.sansStyle(size: 13, wght: 450, color: t.ink),
                              ),
                            ),
                            if (theme == prefs.codeTheme)
                              Icon(Icons.check_rounded, size: 16, color: t.accent),
                          ],
                        ),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: Icon(Icons.palette_outlined, size: 16, color: t.inkMuted),
                  ),
                ),
                CopyIconButton(textToCopy: art.content, label: 'Copy', size: 14),
                const SizedBox(width: 2),
                ChromeIconButton(
                  icon: Icons.download_outlined,
                  tooltip: 'Save artifact to file…',
                  size: 16,
                  onPressed: () => _saveArtifactToDisk(art),
                ),
                const SizedBox(width: 2),
                ChromeIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Close artifact',
                  size: 17,
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          // Content viewport
          Expanded(
            child: supportsPreview && _previewMode
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: MarkdownBody(
                      data: art.content,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                        p: AppTheme.serifStyle(size: 15.5, wght: 410, color: t.ink, height: 1.65),
                      ),
                    ),
                  )
                : ColoredBox(
                    color: palette.background,
                    child: SingleChildScrollView(
                      child: SyntaxCodeBlock(
                        code: art.content,
                        language: art.kind == ArtifactKind.diff ? 'diff' : art.language,
                        showHeader: false,
                        borderless: true,
                      ),
                    ),
                  ),
          ),
          // Footer bar
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: t.sidebar.withValues(alpha: 0.45),
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: t.subtle,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'v${art.version} · Latest',
                    style: AppTheme.sansStyle(size: 11, wght: 520, color: t.inkMuted),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${art.lineCount} lines · ${prefs.codeTheme.label}',
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sansStyle(size: 11.5, wght: 420, color: t.inkFaint),
                  ),
                ),
                if (widget.allArtifacts.length > 1)
                  _ArtifactSwitcher(
                    current: art,
                    all: widget.allArtifacts,
                    onSelect: widget.onSelectArtifact,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewTogglePill extends StatelessWidget {
  const _ViewTogglePill({required this.preview, required this.onChanged});

  final bool preview;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget tab(String label, bool active, VoidCallback onTap) {
      return GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: active ? t.card : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            boxShadow: active
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4)]
                : null,
          ),
          child: Text(
            label,
            style: AppTheme.sansStyle(
              size: 11.5,
              wght: active ? 540 : 440,
              color: active ? t.ink : t.inkMuted,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: t.subtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab('Preview', preview, () => onChanged(true)),
          tab('Code', !preview, () => onChanged(false)),
        ],
      ),
    );
  }
}

class _ArtifactSwitcher extends StatelessWidget {
  const _ArtifactSwitcher({
    required this.current,
    required this.all,
    required this.onSelect,
  });

  final ArtifactItem current;
  final List<ArtifactItem> all;
  final ValueChanged<ArtifactItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final idx = all.indexWhere((a) => a.id == current.id);
    final pos = idx < 0 ? 1 : idx + 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChromeIconButton(
          icon: Icons.chevron_left_rounded,
          size: 16,
          onPressed: idx > 0 ? () => onSelect(all[idx - 1]) : null,
        ),
        Text(
          '$pos / ${all.length}',
          style: AppTheme.sansStyle(size: 11.5, wght: 480, color: t.inkMuted),
        ),
        ChromeIconButton(
          icon: Icons.chevron_right_rounded,
          size: 16,
          onPressed: idx >= 0 && idx < all.length - 1 ? () => onSelect(all[idx + 1]) : null,
        ),
      ],
    );
  }
}
