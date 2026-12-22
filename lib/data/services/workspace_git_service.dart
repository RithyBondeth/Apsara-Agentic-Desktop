import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/models/workspace_changes.dart';

/// What the Changes pane shows. [isDemo] marks showcase data that is not on disk.
typedef GitSnapshot = ({String? branch, List<WorkspaceFileChange> changes, bool isDemo});

/// Reads and changes the working tree of real repositories. Showcase changes are
/// returned only when no folder exists to inspect. All paths are relative to
/// the workspace folder, which may sit below the repository root.
abstract final class WorkspaceGitService {
  static const _maxListedChanges = 40;

  static Future<GitSnapshot> inspectWorkspace(
    String? workspacePath, {
    bool allowDemoFallback = true,
  }) async {
    if (workspacePath != null && workspacePath.isNotEmpty && Directory(workspacePath).existsSync()) {
      final real = await _inspectRealGit(workspacePath);
      return (branch: real?.$1, changes: real?.$2 ?? const <WorkspaceFileChange>[], isDemo: false);
    }
    return allowDemoFallback
        ? (branch: 'feat/stdio-rpc-server', changes: _demoChanges(), isDemo: true)
        : (branch: null, changes: const <WorkspaceFileChange>[], isDemo: false);
  }

  /// File names are data: `[id].tsx` must not act as a glob.
  static Future<ProcessResult> _git(String root, List<String> args) =>
      Process.run('git', ['--literal-pathspecs', ...args], workingDirectory: root);

  static String _failure(ProcessResult result) {
    final err = (result.stderr as String).trim();
    final out = (result.stdout as String).trim();
    return err.isNotEmpty ? err : (out.isNotEmpty ? out : 'Git failed (exit code ${result.exitCode}).');
  }

  static Future<(String?, List<WorkspaceFileChange>)?> _inspectRealGit(String root) async {
    try {
      final prefixRes = await _git(root, ['rev-parse', '--show-prefix']);
      if (prefixRes.exitCode != 0) return null;
      final prefix = (prefixRes.stdout as String).trimRight();
      final branchRes = await _git(root, ['symbolic-ref', '--short', '-q', 'HEAD']);
      final branch = branchRes.exitCode == 0 ? (branchRes.stdout as String).trim() : 'HEAD';

      final statusRes = await _git(root, ['status', '--porcelain=v1', '-z', '--', '.']);
      if (statusRes.exitCode != 0) return (branch, const <WorkspaceFileChange>[]);

      String local(String path) => path.startsWith(prefix) ? path.substring(prefix.length) : path;

      final fields = (statusRes.stdout as String).split('\u0000');
      final changes = <WorkspaceFileChange>[];
      for (var i = 0; i < fields.length && changes.length < _maxListedChanges; i++) {
        final entry = fields[i];
        if (entry.length < 4) continue;
        final xy = entry.substring(0, 2);
        final relPath = local(entry.substring(3));
        String? previousPath;
        if (xy.contains('R') || xy.contains('C')) {
          // The next field is the source path.
          i++;
          if (xy.contains('R') && i < fields.length) previousPath = local(fields[i]);
        }
        final conflicted = xy.contains('U') || xy == 'AA' || xy == 'DD';
        final kind = xy.contains('?')
            ? GitChangeKind.untracked
            : xy.contains('D')
                ? GitChangeKind.deleted
                : xy.contains('A') || xy.contains('C')
                    ? GitChangeKind.added
                    : GitChangeKind.modified;

        var diffText = '';
        var adds = 0;
        var dels = 0;
        if (kind == GitChangeKind.untracked) {
          final f = File(p.join(root, relPath));
          if (f.existsSync() && f.lengthSync() < 32000) {
            try {
              final contentLines = (await f.readAsString()).split('\n');
              adds = contentLines.length;
              diffText = [
                '@@ -0,0 +1,${contentLines.length} @@',
                for (final cl in contentLines) '+$cl',
              ].join('\n');
            } on FileSystemException {
              // Binary file: listed without a preview.
            }
          }
        } else {
          final diffRes = await _git(root, ['diff', 'HEAD', '--', ?previousPath, relPath]);
          diffText = (diffRes.stdout as String).trimRight();
          for (final dl in diffText.split('\n')) {
            if (dl.startsWith('+') && !dl.startsWith('+++')) adds++;
            if (dl.startsWith('-') && !dl.startsWith('---')) dels++;
          }
        }

        changes.add(WorkspaceFileChange(
          path: relPath,
          previousPath: previousPath,
          conflicted: conflicted,
          kind: kind,
          additions: adds,
          deletions: dels,
          diff: diffText.isEmpty ? '// Binary or empty change on $relPath' : diffText,
        ));
      }
      return (branch, changes);
    } on ProcessException {
      return null;
    }
  }

  /// Commits exactly [changes]. Anything else the user staged stays staged.
  static Future<(bool ok, String message)> commit({
    required String workspacePath,
    required String message,
    required List<WorkspaceFileChange> changes,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return (false, 'Enter a commit message first.');
    if (changes.isEmpty) return (false, 'No changes to commit.');
    try {
      final untracked = [
        for (final c in changes)
          if (c.kind == GitChangeKind.untracked) c.path,
      ];
      if (untracked.isNotEmpty) {
        final addRes = await _git(workspacePath, ['add', '--', ...untracked]);
        if (addRes.exitCode != 0) return (false, _failure(addRes));
      }
      final commitRes = await _git(workspacePath, [
        'commit',
        '--only',
        '-m',
        trimmed,
        '--',
        for (final c in changes) ...[?c.previousPath, c.path],
      ]);
      if (commitRes.exitCode != 0) return (false, _failure(commitRes));
      final firstLine = (commitRes.stdout as String).trim().split('\n').first;
      return (true, firstLine.isEmpty ? 'Committed "$trimmed"' : firstLine);
    } on ProcessException catch (e) {
      return (false, 'Git failed: ${e.message}');
    }
  }

  /// Permanently returns [change] to its last committed state. New files are deleted.
  static Future<(bool ok, String message)> discard({
    required String workspacePath,
    required WorkspaceFileChange change,
  }) async {
    final name = p.basename(change.path);
    if (change.conflicted) return (false, 'Resolve the merge conflict in $name first.');
    final previous = change.previousPath;
    final steps = [
      if (previous != null) ...[
        ['restore', '--source=HEAD', '--staged', '--worktree', '--', previous],
        ['rm', '-f', '-r', '--', change.path],
      ] else if (change.kind == GitChangeKind.untracked)
        ['clean', '-f', '-d', '--', change.path]
      else if (change.kind == GitChangeKind.added)
        ['rm', '-f', '--', change.path]
      else
        ['restore', '--source=HEAD', '--staged', '--worktree', '--', change.path],
    ];
    try {
      for (final step in steps) {
        final res = await _git(workspacePath, step);
        if (res.exitCode != 0) return (false, _failure(res));
      }
      // `git clean` succeeds without deleting nested repositories.
      if (change.kind == GitChangeKind.untracked &&
          FileSystemEntity.typeSync(p.join(workspacePath, change.path), followLinks: false) !=
              FileSystemEntityType.notFound) {
        return (false, '$name could not be fully deleted.');
      }
      return (true, 'Discarded changes in $name');
    } on ProcessException catch (e) {
      return (false, 'Git failed: ${e.message}');
    }
  }

  static List<WorkspaceFileChange> _demoChanges() => const [
        WorkspaceFileChange(
          path: 'src/apsara_cli/cli/serve.py',
          kind: GitChangeKind.added,
          additions: 48,
          deletions: 0,
          diff: '''@@ -0,0 +1,24 @@
+import asyncio
+import json
+import sys
+
+class StdioJsonRpcServer:
+    """Bidirectional JSON-RPC 2.0 server over stdin/stdout."""
+
+    def __init__(self, workspace: str) -> None:
+        self.workspace = workspace
+        self._pending: dict[int, asyncio.Future] = {}
+
+    async def run_forever(self) -> None:
+        reader = asyncio.StreamReader()
+        protocol = asyncio.StreamReaderProtocol(reader)
+        await asyncio.get_running_loop().connect_read_pipe(lambda: protocol, sys.stdin)
+        while line := await reader.readline():
+            await self._dispatch(json.loads(line.decode("utf-8")))''',
        ),
        WorkspaceFileChange(
          path: 'src/apsara_cli/cli/parser.py',
          kind: GitChangeKind.modified,
          additions: 9,
          deletions: 2,
          diff: '''@@ -140,7 +140,14 @@ def build_parser() -> argparse.ArgumentParser:
-    # Subcommands registered for interactive CLI
-    mcp_parser = subparsers.add_parser("mcp", help="Check MCP servers")
+    # Subcommands for both interactive TUI and Desktop JSON-RPC bridge
+    mcp_parser = subparsers.add_parser("mcp", help="Verify configured MCP servers")
+    serve_parser = subparsers.add_parser("serve", help="Start JSON-RPC 2.0 stdio bridge")
+    serve_parser.add_argument("--stdio", action="store_true", required=True)
+    serve_parser.add_argument("--workspace", default=".", help="Workspace root path")
     return parser''',
        ),
        WorkspaceFileChange(
          path: 'src/apsara_cli/engine/executor.py',
          kind: GitChangeKind.modified,
          additions: 6,
          deletions: 3,
          diff: '''@@ -188,6 +188,9 @@ async def run_agent_stream(
         except (asyncio.CancelledError, GeneratorExit):
             cancellation.set()
             active_budget = _ACTIVE.get()
             if active_budget:
                 run.budget = active_budget.as_dict()
+            # Flush budget snapshot to disk prior to CANCELLED state transition
+            journal.flush_snapshot(run)
             if run.finished_at is None:
                 journal.transition(AgentRunState.CANCELLED, "Turn interrupted")''',
        ),
      ];

  static List<TurnCheckpointSnapshot> demoCheckpoints() => const [
        TurnCheckpointSnapshot(
          turnId: 'turn-19',
          title: 'Add `apsara serve --stdio` server & parser subcommand',
          timestampLabel: '12m ago',
          files: ['src/apsara_cli/cli/serve.py', 'src/apsara_cli/cli/parser.py'],
          diffPreview: '+57 / -2 lines across 2 files · Verified (14 passed)',
        ),
        TurnCheckpointSnapshot(
          turnId: 'turn-18',
          title: 'Flush TurnBudget snapshot before CANCELLED transition',
          timestampLabel: '2h ago',
          files: ['src/apsara_cli/engine/executor.py'],
          diffPreview: '+6 / -3 lines · Verified (18 passed)',
        ),
      ];
}
