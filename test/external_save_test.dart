import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_app/storage_vault.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _native = MethodChannel('com.rukn.app/native');
const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late StorageVaultController vault;
  final calls = <Map<String, dynamic>>[];
  var active = 0;
  var maxActive = 0;
  String Function(String content) respond = (_) => 'ok';
  Duration delay = Duration.zero;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('rukn_test');
    calls.clear();
    active = 0;
    maxActive = 0;
    respond = (_) => 'ok';
    delay = Duration.zero;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (call) async => root.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_native, (call) async {
      if (call.method != 'writeExternalFile') return null;
      final args = Map<String, dynamic>.from(call.arguments as Map);
      active++;
      if (active > maxActive) maxActive = active;
      await Future<void>.delayed(delay);
      calls.add(args);
      active--;
      final r = respond(args['content'] as String);
      if (r == 'throw') throw PlatformException(code: 'X');
      return r;
    });
    vault = StorageVaultController();
    await vault.initializeVault();
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<RuknNoteFile> openDoc(String content) async {
    final n = await vault.openExternalDocument(
        uri: 'content://x/doc1', title: 'doc1', content: content);
    return n!;
  }

  test('opening does not create a Rukn note and keeps original text', () async {
    final before = vault.notes.length;
    final n = await openDoc('نص أصلي');
    expect(n.content, 'نص أصلي');
    expect(vault.notes.length, before);
    expect(vault.isExternalDocument(n), true);
    expect(calls, isEmpty); // opening never writes to the original
  });

  test('rapid autosaves are serialized, latest wins, no stale truncation',
      () async {
    final n = await openDoc('a');
    delay = const Duration(milliseconds: 30);
    final f = <Future<void>>[
      vault.saveNoteContent(n, 'v1'),
      vault.saveNoteContent(n, 'v1 v2'),
      vault.saveNoteContent(n, 'v1 v2 v3'),
      vault.saveNoteContent(n, 'v1 v2 v3 v4'),
    ];
    await Future.wait(f);
    expect(maxActive, 1);
    expect(calls.last['content'], 'v1 v2 v3 v4');
    // never an older (shorter) text after a newer one
    var lastLen = 0;
    for (final c in calls) {
      final len = (c['content'] as String).length;
      expect(len >= lastLen, true);
      lastLen = len;
    }
    expect(calls.length <= 2, true); // intermediate texts were coalesced
    expect(vault.takeExternalWriteFailure(n), false);
  });

  test('read-only grant: failure surfaced once, buffer kept, no more writes',
      () async {
    final n = await openDoc('orig');
    respond = (_) => 'readonly';
    await vault.saveNoteContent(n, 'edit 1');
    expect(vault.takeExternalWriteFailure(n), true);
    expect(vault.takeExternalWriteFailure(n), false); // only once
    expect(vault.isExternalReadOnly(n), true);
    final callsAfterFail = calls.length;
    await vault.saveNoteContent(n, 'edit 2');
    expect(calls.length, callsAfterFail); // no repeated attempts
    // buffer is not lost: temp working copy holds the latest edit
    expect(await n.file.readAsString(), 'edit 2');
    // explicit copy only when asked; original untouched
    final copy = await vault.saveExternalAsCopy(n, 'edit 2');
    expect(copy!.content, 'edit 2');
    expect(vault.notes.any((x) => x.title == 'doc1'), true);
    expect(calls.every((c) => c['content'] != 'edit 2'), true);
  });

  test('native exception is reported as failure, not as saved', () async {
    final n = await openDoc('orig');
    respond = (_) => 'throw';
    await vault.saveNoteContent(n, 'edit');
    expect(vault.takeExternalWriteFailure(n), true);
    expect(await n.file.readAsString(), 'edit');
  });

  test('reopening the same URI resets state from the original content',
      () async {
    final n = await openDoc('orig');
    respond = (_) => 'readonly';
    await vault.saveNoteContent(n, 'x');
    respond = (_) => 'ok';
    final n2 = await openDoc('fresh original');
    expect(n2.content, 'fresh original');
    expect(vault.isExternalReadOnly(n2), false);
    await vault.saveNoteContent(n2, 'fresh original!');
    expect(calls.last['content'], 'fresh original!');
  });
}
