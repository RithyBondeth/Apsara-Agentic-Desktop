import 'dart:io';

import 'package:apsara_desktop/data/repositories/engine_repository.dart';
import 'package:apsara_desktop/data/services/mock_engine_transport.dart';
import 'package:apsara_desktop/data/services/workspace_git_service.dart';
import 'package:apsara_desktop/domain/models/workspace_changes.dart';
import 'package:apsara_desktop/ui/features/changes/view_models/workspace_changes_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory repo;

  Future<String> git(List<String> args) async {
    final res = await Process.run('git', args, workingDirectory: repo.path);
    expect(res.exitCode, 0, reason: '${res.stderr}');
    return (res.stdout as String).trim();
  }

  File file(String path) => File('${repo.path}/$path');
  void write(String path, String text) => file(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  Future<List<String>> lastCommit() async =>
      (await git(['show', '--name-only', '--no-renames', '--format=', 'HEAD'])).split('\n');
  Future<List<WorkspaceFileChange>> changes([String sub = '']) async =>
      (await WorkspaceGitService.inspectWorkspace('${repo.path}$sub')).changes;

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('apsara_git_test');
    await git(['init', '-q']);
    await git(['config', 'user.name', 'Test']);
    await git(['config', 'user.email', 'test@example.invalid']);
    await git(['config', 'commit.gpgsign', 'false']);
    write('pkg/a.txt', 'one\n');
    write('b.txt', 'a longer file so that git detects the rename\n');
    write('[id].txt', 'one\n');
    await git(['add', '.']);
    await git(['commit', '-qm', 'init']);
  });
  tearDown(() => repo.delete(recursive: true));

  test('a clean repository never shows showcase changes', () async {
    final snapshot = await WorkspaceGitService.inspectWorkspace(repo.path);
    expect(snapshot.changes, isEmpty);
    expect(snapshot.isDemo, isFalse);
  });

  test('commit from a subfolder really commits', () async {
    write('pkg/a.txt', 'two\n');
    final listed = await changes('/pkg');
    expect(listed.single.path, 'a.txt');
    expect(listed.single.diff, contains('+two'));

    final (ok, _) = await WorkspaceGitService.commit(
        workspacePath: '${repo.path}/pkg', message: 'change a', changes: listed);
    expect(ok, isTrue);
    expect(await lastCommit(), ['pkg/a.txt']);
  });

  test('commit takes only the chosen files and leaves other staged work staged', () async {
    write('pkg/a.txt', 'two\n');
    write('b.txt', 'staged separately\n');
    await git(['add', 'b.txt']);
    final chosen = (await changes()).where((c) => c.path == 'pkg/a.txt').toList();

    final (ok, _) =
        await WorkspaceGitService.commit(workspacePath: repo.path, message: 'only a', changes: chosen);
    expect(ok, isTrue);
    expect(await lastCommit(), ['pkg/a.txt']);
    expect(await git(['diff', '--cached', '--name-only']), 'b.txt');
  });

  test('commits renames, deletions, new files and unusual names', () async {
    await git(['mv', 'b.txt', 'c.txt']);
    file('pkg/a.txt').deleteSync();
    write('my file.txt', 'x\n');
    write('[id].txt', 'two\n');
    final listed = await changes();
    expect(listed.map((c) => c.path).toSet(), {'c.txt', 'pkg/a.txt', 'my file.txt', '[id].txt'});

    final (ok, message) =
        await WorkspaceGitService.commit(workspacePath: repo.path, message: 'all', changes: listed);
    expect(ok, isTrue, reason: message);
    expect(await git(['status', '--porcelain']), isEmpty);
  });

  test('a folder that is not a repository reports failure', () async {
    final plain = await Directory.systemTemp.createTemp('apsara_plain');
    addTearDown(() => plain.delete(recursive: true));
    final (ok, _) = await WorkspaceGitService.commit(
      workspacePath: plain.path,
      message: 'x',
      changes: const [
        WorkspaceFileChange(path: 'a', kind: GitChangeKind.modified, additions: 1, deletions: 0, diff: ''),
      ],
    );
    expect(ok, isFalse);
  });

  test('discard restores the chosen file on disk and nothing else', () async {
    write('pkg/a.txt', 'two\n');
    write('[id].txt', 'two\n');
    write('i.txt', 'must survive\n'); // `[id].txt` would match this as a glob.
    write('new.txt', 'new\n');
    await git(['mv', 'b.txt', 'c.txt']);
    final vm = WorkspaceChangesViewModel();
    await vm.refresh(repo.path);
    expect(vm.isDemo, isFalse);

    for (final path in ['pkg/a.txt', '[id].txt', 'new.txt', 'c.txt']) {
      final (ok, message) = await vm.discardFileChange(path);
      expect(ok, isTrue, reason: message);
    }
    expect(file('pkg/a.txt').readAsStringSync(), 'one\n');
    expect(file('[id].txt').readAsStringSync(), 'one\n');
    expect(file('new.txt').existsSync(), isFalse);
    expect(file('c.txt').existsSync(), isFalse);
    expect(file('b.txt').existsSync(), isTrue);
    expect(vm.changes.single.path, 'i.txt');
  });

  test('real projects list engine checkpoints and report a failed undo', () async {
    final engine = EngineRepository(
      transportFactory: (ws) async => _CheckpointEngine(workspace: ws),
    );
    await engine.connect(repo.path);
    addTearDown(engine.dispose);
    final vm = WorkspaceChangesViewModel(engine: engine);
    await vm.refresh(repo.path);

    expect(vm.checkpoints.map((c) => c.turnId), ['run1']);
    final (ok, message) = await vm.undoTurnCheckpoint('run1');
    expect(ok, isFalse);
    expect(message, contains('no turns to undo'));
    expect(vm.checkpoints.single.reverted, isFalse);
  });
}

class _CheckpointEngine extends MockEngineTransport {
  _CheckpointEngine({super.workspace});

  @override
  Stream<String> get incoming => super.incoming.map(
        (line) => line.replaceFirst(
          '"checkpoints":[]',
          '"checkpoints":[{"turnId":"run1","title":"Edit a","createdAt":"","files":["pkg/a.txt"],"reverted":false}]',
        ),
      );
}
