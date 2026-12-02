import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RuknNoteFile {
  final File file;
  final String title;
  final String content;
  final DateTime modifiedAt;
  final bool isPinned;
  final bool isChecklist;
  final String category;

  const RuknNoteFile({
    required this.file,
    required this.title,
    required this.content,
    required this.modifiedAt,
    this.isPinned = false,
    this.isChecklist = false,
    this.category = '',
  });

  String get fileName => p.basename(file.path);
  String get filePath => file.path;
  DateTime get lastModified => modifiedAt;
  bool get isLocked => false;

  RuknNoteFile copyWith({
    File? file,
    String? title,
    String? content,
    DateTime? modifiedAt,
    bool? isPinned,
    bool? isChecklist,
    String? category,
  }) {
    return RuknNoteFile(
      file: file ?? this.file,
      title: title ?? this.title,
      content: content ?? this.content,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      isPinned: isPinned ?? this.isPinned,
      isChecklist: isChecklist ?? this.isChecklist,
      category: category ?? this.category,
    );
  }
}

class SafeBackupEntry {
  final File file;
  final String originalNoteTitle;
  final DateTime createdAt;
  final int sizeBytes;

  const SafeBackupEntry({
    required this.file,
    required this.originalNoteTitle,
    required this.createdAt,
    required this.sizeBytes,
  });

  DateTime get timestamp => createdAt;

  String get formattedDate =>
      DateFormat('yyyy-MM-dd • HH:mm:ss', 'en').format(createdAt);
}

class StorageVaultController extends ChangeNotifier {
  static const MethodChannel _nativeChannel =
      MethodChannel('com.rukn.app/native');

  static const String notesFolderName = 'Rukn_Notes';
  static const String safeVaultFolderName = 'خزنة_النسخ_الآمنة';

  late Directory _notesDir;
  late Directory _safeVaultDir;

  List<RuknNoteFile> _notes = [];
  Set<String> _pinnedTitles = {};
  Set<String> _checklistTitles = {};
  String? _customFolderPath;
  String? _linkedFolderName;
  bool _folderPromptDismissed = false;
  bool _folderSetupDone = false;
  String? _lastPickerError;
  final Map<String, String> _treeDocUris = {};
  Map<String, String> _categoryMap = {};
  bool _isLoading = true;

  List<RuknNoteFile> get notes => List.unmodifiable(_notes);
  bool get isLoading => _isLoading;
  Directory get notesDirectory => _notesDir;
  Directory get safeVaultDirectory => _safeVaultDir;
  String? get customFolderPath => _customFolderPath;
  bool get hasLinkedCustomFolder =>
      _customFolderPath != null && _customFolderPath!.trim().isNotEmpty;
  String get linkedFolderDisplayName {
    if (!hasLinkedCustomFolder) return 'المجلد الداخلي الافتراضي (Rukn_Notes)';
    if (_linkedFolderName != null && _linkedFolderName!.trim().isNotEmpty) {
      return _linkedFolderName!;
    }
    if (_customFolderPath!.startsWith('content://')) {
      return 'مجلد ملفات نصية مرتبط';
    }
    return p.basename(_customFolderPath!);
  }
  bool get shouldShowInitialFolderPrompt => false;
  bool get needsInitialFolderSetup => !_folderSetupDone && !hasLinkedCustomFolder;
  String? get lastPickerError => _lastPickerError;

  Future<void> initializeVault() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    _customFolderPath = prefs.getString('rukn_custom_folder_path');
    _linkedFolderName = prefs.getString('rukn_custom_folder_name');
    _folderPromptDismissed = prefs.getBool('rukn_folder_prompt_dismissed') ?? false;
    final legacyWelcomed = prefs.getBool('rukn_welcome_created') ?? false;
    final setupFlag = prefs.getBool('rukn_folder_setup_done_v2') ?? false;

    final appDocDir = await getApplicationDocumentsDirectory();
    if (_customFolderPath != null &&
        !_customFolderPath!.startsWith('content://') &&
        await Directory(_customFolderPath!).exists()) {
      _notesDir = Directory(_customFolderPath!);
    } else {
      _notesDir = Directory(p.join(appDocDir.path, notesFolderName));
    }
    if (!await _notesDir.exists()) {
      await _notesDir.create(recursive: true);
    }

    _safeVaultDir = Directory(p.join(_notesDir.path, safeVaultFolderName));
    if (!await _safeVaultDir.exists()) {
      await _safeVaultDir.create(recursive: true);
    }

    final noMediaFile = File(p.join(_safeVaultDir.path, '.nomedia'));
    if (!await noMediaFile.exists()) {
      await noMediaFile.writeAsString('', flush: true);
    }

    await _loadMetadata();
    await _recoverEmergencyDraftIfAny();
    await refreshNotes();

    // إذا كان المستخدم قديماً ويُحدّث التطبيق: نتجاوز شاشة الإعداد الأولي ولا نضيف الملفات الترحيبية مجدداً
    final bool isExistingUserUpgrade =
        legacyWelcomed || _folderPromptDismissed || hasLinkedCustomFolder || _notes.isNotEmpty;
    if (isExistingUserUpgrade) {
      _folderSetupDone = true;
      if (!setupFlag) {
        await prefs.setBool('rukn_folder_setup_done_v2', true);
      }
      if (!(prefs.getBool('rukn_starter_v2_seeded') ?? false)) {
        await prefs.setBool('rukn_starter_v2_seeded', true);
      }
    } else {
      _folderSetupDone = setupFlag;
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    _pinnedTitles = (prefs.getStringList('rukn_pinned_files') ?? []).toSet();
    _checklistTitles = (prefs.getStringList('rukn_checklist_files') ?? []).toSet();
    _customFolderPath = prefs.getString('rukn_custom_folder_path');

    final catJson = prefs.getString('rukn_file_categories') ?? '{}';
    try {
      final decoded = jsonDecode(catJson) as Map<String, dynamic>;
      _categoryMap = decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      _categoryMap = {};
    }
  }

  Future<void> _saveMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('rukn_pinned_files', _pinnedTitles.toList());
    await prefs.setStringList('rukn_checklist_files', _checklistTitles.toList());
    await prefs.setString('rukn_file_categories', jsonEncode(_categoryMap));
  }

  String _sanitizeTitle(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .replaceAll('\n', ' ')
        .trim();
    return cleaned.isEmpty ? 'ملف بدون عنوان' : cleaned;
  }

  Future<void> dismissInitialFolderPrompt() async {
    await completeSetupWithInternalDefault();
  }

  Future<void> completeSetupWithInternalDefault() async {
    final prefs = await SharedPreferences.getInstance();
    _folderSetupDone = true;
    _folderPromptDismissed = true;
    await prefs.setBool('rukn_folder_setup_done_v2', true);
    await prefs.setBool('rukn_folder_prompt_dismissed', true);
    await _seedStarterFilesIfFreshInstall();
    notifyListeners();
  }

  Future<void> _seedStarterFilesIfFreshInstall() async {
    final prefs = await SharedPreferences.getInstance();
    final bool legacyWelcomed = prefs.getBool('rukn_welcome_created') ?? false;
    final bool alreadySeeded = prefs.getBool('rukn_starter_v2_seeded') ?? false;
    if (legacyWelcomed || alreadySeeded) return;

    await prefs.setBool('rukn_starter_v2_seeded', true);
    await prefs.setBool('rukn_welcome_created', true);

    const guideTitle = 'دليل استخدام رُكن';
    const guideBody =
        'بسم الله الرحمن الرحيم\n\n'
        'أهلاً بك في «رُكن» — مفكرتك العربية اليومية لحفظ الملاحظات وقوائم المهام والملفات النصية (.txt) بكل هدوء وأمان.\n\n'
        'أهم المزايا بين يديك:\n'
        '• الحفظ التلقائي الفوري: كل حرف تكتبه يُحفظ مباشرة في ملف .txt، ولو انطفأ الجهاز فجأة تُسترد آخر كتاباتك عند التشغيل.\n'
        '• وضع القراءة المريح والتحرير: عند فتح الملف يظهر للقراءة الهادئة؛ ولمس زر التعديل أو الضغط على النص ينقلك للكتابة.\n'
        '• قوائم المهام والمشتريات: أنشئ قائمة جديدة أو حوّل أي ملف إلى قائمة تفاعلية مع شطب المنجز بلمسة واحدة.\n'
        '• المتابعة التلقائية في القوائم: عند كتابة بند في تعداد نقطي أو رقمي أو مربع مهمة والضغط على Enter يظهر السطر التالي تلقائياً.\n'
        '• البحث الذكي: ابحث في العناوين والمحتوى بدون التقيّد بالهمزات أو التشكيل أو التاء المربوطة.\n'
        '• أدوات المحرر المفيدة: جمع الأرقام تلقائياً، التنسيق، التوقيع، إدراج التاريخ الهجري والميلادي، وتصدير بطاقة اقتباس أنيقة (PNG) في الواجهة الاحترافية؛ ويمكنك إظهار أدوات إضافية مثل التعداد الرقمي من الإعدادات.\n'
        '• واجهة بسيطة أو احترافية: بدّل بينهما متى شئت من أول قسم في الإعدادات (المظهر والخطوط).\n'
        '• مجلد الملفات والنسخ الآمنة: يمكنك تبديل مجلد .txt من آخر الإعدادات، واستعادة أي نسخة سابقة من خزنة النسخ الآمنة أو تصدير كل ملفاتك في ملف ZIP واحد.';

    const shoppingTitle = 'قائمة المشتريات الأسبوعية';
    const shoppingBody =
        '☐ أرز بسمتي (عيش)\n'
        '☐ قهوة عربية وهيل وزعفران\n'
        '☐ تمر خلاص أو سكري\n'
        '☐ حليب طازج ولبن\n'
        '☐ خبز بر وتوست\n'
        '☐ دجاج مبرد ولحم طازج\n'
        '☐ مياه شرب وخضار وفواكه طازجة';

    if (!_notes.any((n) => n.title.trim() == guideTitle)) {
      await createNewNote(
        title: guideTitle,
        initialContent: guideBody,
        category: 'خاص',
        isPinned: true,
      );
    }
    if (!_notes.any((n) => n.title.trim() == shoppingTitle)) {
      await createNewNote(
        title: shoppingTitle,
        initialContent: shoppingBody,
        category: 'مقاضي ومهام',
        isChecklist: true,
      );
    }
  }

  Future<void> refreshNotes() async {
    final loaded = <RuknNoteFile>[];
    _treeDocUris.clear();

    if (_customFolderPath != null && _customFolderPath!.startsWith('content://')) {
      try {
        final rawList = await _nativeChannel.invokeMethod<List<dynamic>>(
          'listFolderTxtFiles',
          {'uri': _customFolderPath},
        );
        final tempDir = await getTemporaryDirectory();
        final safCacheDir = Directory(p.join(tempDir.path, 'rukn_saf_folder_cache'));
        if (!await safCacheDir.exists()) {
          await safCacheDir.create(recursive: true);
        }
        if (rawList != null) {
          for (final item in rawList) {
            if (item is! Map) continue;
            final docUri = (item['docUri'] ?? '').toString();
            final title = (item['title'] ?? '').toString();
            final content = (item['content'] ?? '').toString();
            final modMs = (item['modifiedMs'] is num)
                ? (item['modifiedMs'] as num).toInt()
                : DateTime.now().millisecondsSinceEpoch;
            if (docUri.isEmpty || title.isEmpty) continue;
            final safeName = '${docUri.hashCode.abs()}_$title.txt';
            final mirrorFile = File(p.join(safCacheDir.path, safeName));
            _treeDocUris[mirrorFile.path] = docUri;
            loaded.add(
              RuknNoteFile(
                file: mirrorFile,
                title: title,
                content: content,
                modifiedAt: DateTime.fromMillisecondsSinceEpoch(modMs),
                isPinned: _pinnedTitles.contains(title),
                isChecklist: _checklistTitles.contains(title),
                category: _categoryMap[title] ?? '',
              ),
            );
          }
        }
      } catch (_) {}
    } else if (await _notesDir.exists()) {
      try {
        final entities = await _notesDir.list(followLinks: false).toList();
        for (final entity in entities) {
        if (entity is File && entity.path.toLowerCase().endsWith('.txt')) {
          try {
            final fileName = p.basenameWithoutExtension(entity.path);
            final stat = await entity.stat();
            final content = await entity.readAsString(encoding: utf8);
            loaded.add(
              RuknNoteFile(
                file: entity,
                title: fileName,
                content: content,
                modifiedAt: stat.modified,
                isPinned: _pinnedTitles.contains(fileName),
                isChecklist: _checklistTitles.contains(fileName),
                category: _categoryMap[fileName] ?? '',
              ),
            );
          } catch (_) {}
        }
      }
      } catch (e) {
        _lastPickerError = 'تعذر قراءة ملفات المجلد مباشرة ($e) — جرب اختيار المجلد عبر منتقي النظام (v2.5.0)';
      }
    }

    loaded.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.modifiedAt.compareTo(a.modifiedAt);
    });

    _notes = loaded;
    notifyListeners();
  }

  Future<RuknNoteFile?> createNewNote({
    required String title,
    String initialContent = '',
    String category = '',
    bool isPinned = false,
    bool isChecklist = false,
  }) async {
    String baseTitle = _sanitizeTitle(title);
    String finalTitle = baseTitle;
    int counter = 1;

    if (_customFolderPath != null && _customFolderPath!.startsWith('content://')) {
      final existingTitles = _notes.map((n) => n.title.toLowerCase()).toSet();
      while (existingTitles.contains(finalTitle.toLowerCase())) {
        counter++;
        finalTitle = '$baseTitle ($counter)';
      }
      try {
        await _nativeChannel.invokeMethod<Map<dynamic, dynamic>>(
          'createTreeTextFile',
          {
            'treeUri': _customFolderPath,
            'fileName': '$finalTitle.txt',
            'content': initialContent,
          },
        );
      } catch (_) {}
    } else {
      while (await File(p.join(_notesDir.path, '$finalTitle.txt')).exists()) {
        counter++;
        finalTitle = '$baseTitle ($counter)';
      }
      final file = File(p.join(_notesDir.path, '$finalTitle.txt'));
      await file.writeAsString(initialContent, encoding: utf8, flush: true);
    }

    bool metaChanged = false;
    if (category.isNotEmpty &&
        category != 'الكل' &&
        category != 'المثبتة' &&
        category != 'قوائم المهام') {
      _categoryMap[finalTitle] = category;
      metaChanged = true;
    }
    if (isPinned) {
      _pinnedTitles.add(finalTitle);
      metaChanged = true;
    }
    if (isChecklist) {
      _checklistTitles.add(finalTitle);
      metaChanged = true;
    }
    if (metaChanged) {
      await _saveMetadata();
    }

    await refreshNotes();
    try {
      return _notes.firstWhere((n) => n.title == finalTitle);
    } catch (_) {
      return _notes.isNotEmpty ? _notes.first : null;
    }
  }

  // ===========================================================================
  // تحرير ملف خارجي في مكانه ("فتح باستخدام رُكن")
  // يُحفظ كل تعديل في الملف الأصلي نفسه عبر الـ URI الذي سلّمه النظام.
  // نسخة العمل المؤقتة داخل ذاكرة التطبيق المؤقتة وليست ضمن مفكرات رُكن.
  // ===========================================================================
  final Map<String, String> _externalUris = {};
  final Set<String> _externalReadOnly = {};
  final Set<String> _externalFailureReported = {};

  bool isExternalDocument(RuknNoteFile note) =>
      _externalUris.containsKey(note.file.path);

  bool isExternalReadOnly(RuknNoteFile note) =>
      _externalReadOnly.contains(note.file.path);

  Future<RuknNoteFile?> openExternalDocument({
    required String uri,
    required String title,
    required String content,
  }) async {
    final tmpRoot = await getTemporaryDirectory();
    final dir = Directory(
      p.join(tmpRoot.path, 'rukn_external', uri.hashCode.toUnsigned(32).toString()),
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    final safeName = _sanitizeTitle(title);
    final file = File(p.join(dir.path, '$safeName.txt'));
    await file.writeAsString(content, encoding: utf8, flush: true);
    _externalUris[file.path] = uri;
    _externalReadOnly.remove(file.path);
    _externalFailureReported.remove(file.path);
    return RuknNoteFile(
      file: file,
      title: safeName,
      content: content,
      modifiedAt: DateTime.now(),
    );
  }

  /// يعيد true مرة واحدة فقط عندما يتعذر الحفظ في الملف الأصلي (للقراءة فقط).
  bool takeExternalWriteFailure(RuknNoteFile note) {
    final path = note.file.path;
    if (_externalReadOnly.contains(path) &&
        !_externalFailureReported.contains(path)) {
      _externalFailureReported.add(path);
      return true;
    }
    return false;
  }

  /// حفظ نسخة مستقلة في مفكرات رُكن (خيار صريح من المستخدم فقط).
  Future<RuknNoteFile?> saveExternalAsCopy(RuknNoteFile note, String content) {
    return createNewNote(title: note.title, initialContent: content);
  }

  // حفظ ملف خارجي: يُسجَّل أحدث نص فور الطلب (بترتيب الاستدعاء)، ثم حلقة واحدة لكل ملف
  // تكتب نسخة العمل المؤقتة ثم الملف الأصلي بالتسلسل، وتتخطى النصوص الوسيطة القديمة.
  // لا كتابتان متزامنتان ولا كتابة قديمة بعد حديثة، ونسخة العمل تُحفظ حتى لو رُفضت كتابة الأصل.
  final Map<String, String?> _externalPending = {};
  final Map<String, Future<void>> _externalLoops = {};

  Future<void> _saveExternal(RuknNoteFile note, String content) async {
    final path = note.file.path;
    _externalPending[path] = content;
    final running = _externalLoops[path];
    if (running != null) {
      await running;
      return;
    }
    final loop = _runExternalLoop(note);
    _externalLoops[path] = loop;
    await loop;
  }

  Future<void> _runExternalLoop(RuknNoteFile note) async {
    final path = note.file.path;
    final uri = _externalUris[path];
    try {
      while (_externalPending[path] != null) {
        final c = _externalPending[path]!;
        _externalPending[path] = null;
        await note.file.writeAsString(c, encoding: utf8, flush: true);
        if (uri == null || _externalReadOnly.contains(path)) continue;
        String status;
        try {
          status = (await _nativeChannel.invokeMethod<String>(
                'writeExternalFile',
                {'uri': uri, 'content': c},
              )) ??
              'error';
        } catch (_) {
          status = 'error';
        }
        if (status != 'ok') {
          _externalReadOnly.add(path);
        }
      }
    } finally {
      _externalLoops.remove(path);
    }
  }

  static const String _emergencyDraftPathKey = 'rukn_emergency_draft_path';
  static const String _emergencyDraftBodyKey = 'rukn_emergency_draft_body';

  Future<void> saveEmergencyDraft(String filePath, String content) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_emergencyDraftPathKey, filePath);
      await prefs.setString(_emergencyDraftBodyKey, content);
    } catch (_) {}
  }

  Future<void> clearEmergencyDraft(String filePath) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_emergencyDraftPathKey) == filePath) {
        await prefs.remove(_emergencyDraftPathKey);
        await prefs.remove(_emergencyDraftBodyKey);
      }
    } catch (_) {}
  }

  Future<void> _recoverEmergencyDraftIfAny() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final draftPath = prefs.getString(_emergencyDraftPathKey);
      final draftBody = prefs.getString(_emergencyDraftBodyKey);
      if (draftPath != null && draftBody != null) {
        final target = File(draftPath);
        if (await target.exists()) {
          await _writeAtomicTextFile(target, draftBody);
        }
        await prefs.remove(_emergencyDraftPathKey);
        await prefs.remove(_emergencyDraftBodyKey);
      }
    } catch (_) {}
  }

  Future<void> _writeAtomicTextFile(File target, String content) async {
    final tmpFile = File('${target.path}.tmp');
    await tmpFile.writeAsString(content, encoding: utf8, flush: true);
    if (await tmpFile.exists()) {
      await tmpFile.rename(target.path);
    } else {
      await target.writeAsString(content, encoding: utf8, flush: true);
    }
  }

  final Map<String, String?> _internalPending = {};
  final Map<String, Future<void>> _internalLoops = {};

  Future<void> _saveInternalSerialized(RuknNoteFile note, String newContent) async {
    final path = note.file.path;
    _internalPending[path] = newContent;
    final running = _internalLoops[path];
    if (running != null) {
      await running;
      return;
    }
    final loop = _runInternalLoop(note);
    _internalLoops[path] = loop;
    await loop;
  }

  Future<void> _runInternalLoop(RuknNoteFile note) async {
    final path = note.file.path;
    try {
      while (_internalPending[path] != null) {
        final contentToWrite = _internalPending[path]!;
        _internalPending[path] = null;
        final treeDocUri = _treeDocUris[path];
        if (treeDocUri != null) {
          await _nativeChannel.invokeMethod<String>(
            'writeTreeTextFile',
            {'docUri': treeDocUri, 'content': contentToWrite},
          );
          try {
            await _writeAtomicTextFile(note.file, contentToWrite);
          } catch (_) {}
        } else {
          await _writeAtomicTextFile(note.file, contentToWrite);
        }
        await clearEmergencyDraft(path);
        final idx = _notes.indexWhere((n) => n.title == note.title);
        if (idx != -1) {
          _notes[idx] = _notes[idx].copyWith(
            content: contentToWrite,
            modifiedAt: DateTime.now(),
          );
          _notes.sort((a, b) {
            if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
            return b.modifiedAt.compareTo(a.modifiedAt);
          });
          notifyListeners();
        } else {
          await refreshNotes();
        }
      }
    } finally {
      _internalLoops.remove(path);
    }
  }

  Future<void> saveNoteContent(RuknNoteFile note, String newContent) async {
    if (_externalUris.containsKey(note.file.path)) {
      await _saveExternal(note, newContent);
      await clearEmergencyDraft(note.file.path);
      return;
    }
    await _saveInternalSerialized(note, newContent);
  }

  Future<void> togglePinNote(RuknNoteFile note) async {
    if (_pinnedTitles.contains(note.title)) {
      _pinnedTitles.remove(note.title);
    } else {
      _pinnedTitles.add(note.title);
    }
    await _saveMetadata();
    await refreshNotes();
  }

  Future<void> toggleChecklistMode(RuknNoteFile note) async {
    if (_checklistTitles.contains(note.title)) {
      _checklistTitles.remove(note.title);
    } else {
      _checklistTitles.add(note.title);
    }
    await _saveMetadata();
    await refreshNotes();
  }

  Future<void> setCustomNotesFolder(String? folderPath, {String? displayName}) async {
    final prefs = await SharedPreferences.getInstance();
    final appDocDir = await getApplicationDocumentsDirectory();
    if (folderPath == null || folderPath.trim().isEmpty) {
      _customFolderPath = null;
      _linkedFolderName = null;
      await prefs.remove('rukn_custom_folder_path');
      await prefs.remove('rukn_custom_folder_name');
      _notesDir = Directory(p.join(appDocDir.path, notesFolderName));
    } else if (folderPath.trim().startsWith('content://')) {
      final uri = folderPath.trim();
      _customFolderPath = uri;
      String resolvedName = displayName ?? '';
      if (resolvedName.isEmpty) {
        try {
          resolvedName = (await _nativeChannel.invokeMethod<String>(
                'getFolderDisplayName',
                {'uri': uri},
              )) ??
              '';
        } catch (_) {}
      }
      _linkedFolderName = resolvedName.isNotEmpty ? resolvedName : 'مجلد مرتبط';
      await prefs.setString('rukn_custom_folder_path', uri);
      await prefs.setString('rukn_custom_folder_name', _linkedFolderName!);
      _notesDir = Directory(p.join(appDocDir.path, notesFolderName));
    } else {
      final dir = Directory(folderPath.trim());
      if (await dir.exists()) {
        _customFolderPath = dir.path;
        _linkedFolderName = p.basename(dir.path);
        await prefs.setString('rukn_custom_folder_path', dir.path);
        await prefs.setString('rukn_custom_folder_name', _linkedFolderName!);
        _notesDir = dir;
      }
    }
    if (!await _notesDir.exists()) {
      await _notesDir.create(recursive: true);
    }
    _safeVaultDir = Directory(p.join(_notesDir.path, safeVaultFolderName));
    if (!await _safeVaultDir.exists()) {
      await _safeVaultDir.create(recursive: true);
    }
    await refreshNotes();
  }

  Future<String?> pickAndLinkCustomFolder() async {
    _lastPickerError = null;
    String? picked;
    bool tryFallbackPicker = false;

    try {
      picked = await _nativeChannel.invokeMethod<String>('pickFolderPath');
    } on MissingPluginException {
      tryFallbackPicker = true;
    } on PlatformException catch (e) {
      tryFallbackPicker = true;
      _lastPickerError = e.message;
    } catch (e) {
      tryFallbackPicker = true;
      _lastPickerError = e.toString();
    }

    if (tryFallbackPicker && (picked == null || picked.trim().isEmpty)) {
      try {
        final fallbackPath = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'اختر مجلد الملفات النصية (.txt)',
        );
        if (fallbackPath != null && fallbackPath.trim().isNotEmpty) {
          picked = fallbackPath;
          _lastPickerError = null;
        } else if (_lastPickerError != null) {
          _lastPickerError = null;
        }
      } catch (e2) {
        _lastPickerError =
            'تعذر فتح منتقي المجلدات في هذا الجهاز (v2.5.0): ${_lastPickerError ?? e2}';
        return null;
      }
    }

    if (picked == null || picked.trim().isEmpty) {
      return null;
    }

    try {
      await setCustomNotesFolder(picked);
      final prefs = await SharedPreferences.getInstance();
      _folderSetupDone = true;
      _folderPromptDismissed = true;
      await prefs.setBool('rukn_folder_setup_done_v2', true);
      await prefs.setBool('rukn_folder_prompt_dismissed', true);
      await _seedStarterFilesIfFreshInstall();
      notifyListeners();
      return linkedFolderDisplayName;
    } catch (e) {
      _lastPickerError = 'تعذر ربط المجلد المختار (v2.5.0): $e';
      return null;
    }
  }

  Future<void> setNoteCategory(RuknNoteFile note, String category) async {
    if (category.isEmpty || category == 'الكل') {
      _categoryMap.remove(note.title);
    } else {
      _categoryMap[note.title] = category;
    }
    await _saveMetadata();
    await refreshNotes();
  }

  Future<void> renameCategoryAcrossNotes(
    String oldCategory,
    String newCategory,
  ) async {
    bool changed = false;
    final keys = _categoryMap.keys.toList();
    for (final k in keys) {
      if (_categoryMap[k] == oldCategory) {
        if (newCategory.isEmpty) {
          _categoryMap.remove(k);
        } else {
          _categoryMap[k] = newCategory;
        }
        changed = true;
      }
    }
    if (changed) {
      await _saveMetadata();
      await refreshNotes();
    }
  }

  Future<RuknNoteFile?> renameNote(
    RuknNoteFile note,
    String newRawTitle,
  ) async {
    final cleanNew = _sanitizeTitle(newRawTitle);
    if (cleanNew == note.title) return note;

    final treeDocUri = _treeDocUris[note.file.path];
    File renamedFile = note.file;
    if (treeDocUri != null) {
      if (_notes.any((n) => n.title.toLowerCase() == cleanNew.toLowerCase())) {
        throw Exception('يوجد ملف آخر بنفس الاسم');
      }
      final newDocUri = await _nativeChannel.invokeMethod<String>(
        'renameTreeTextFile',
        {'docUri': treeDocUri, 'newName': '$cleanNew.txt'},
      );
      if (newDocUri == null || newDocUri.isEmpty) {
        throw Exception('تعذر إعادة تسمية الملف في المجلد المرتبط');
      }
    } else {
      final targetPath = p.join(_notesDir.path, '$cleanNew.txt');
      if (await File(targetPath).exists()) {
        throw Exception('يوجد ملف آخر بنفس الاسم');
      }
      renamedFile = await note.file.rename(targetPath);
    }

    if (_pinnedTitles.remove(note.title)) {
      _pinnedTitles.add(cleanNew);
    }
    if (_checklistTitles.remove(note.title)) {
      _checklistTitles.add(cleanNew);
    }
    if (_categoryMap.containsKey(note.title)) {
      _categoryMap[cleanNew] = _categoryMap.remove(note.title)!;
    }
    await _saveMetadata();

    // Update associated safe backups prefix so they stay linked to the renamed file
    if (await _safeVaultDir.exists()) {
      final oldPrefix = '${note.title}__نسخة_آمنة_';
      final newPrefix = '${cleanNew}__نسخة_آمنة_';
      final entities = await _safeVaultDir.list().toList();
      for (final entity in entities) {
        if (entity is File) {
          final base = p.basename(entity.path);
          if (base.startsWith(oldPrefix)) {
            final suffix = base.substring(oldPrefix.length);
            final newBackupPath = p.join(_safeVaultDir.path, '$newPrefix$suffix');
            try {
              await entity.rename(newBackupPath);
            } catch (_) {}
          }
        }
      }
    }

    await refreshNotes();
    try {
      return _notes.firstWhere((n) => n.title == cleanNew);
    } catch (_) {
      return RenamedFallback.from(renamedFile, cleanNew, note);
    }
  }

  Future<RuknNoteFile?> duplicateNote(RuknNoteFile note) async {
    return createNewNote(
      title: '${note.title} - نسخة',
      initialContent: note.content,
      category: note.category,
    );
  }

  Future<SafeBackupEntry?> createSafeBackup(
    RuknNoteFile note, {
    String? overrideContent,
  }) async {
    if (!await _safeVaultDir.exists()) {
      await _safeVaultDir.create(recursive: true);
    }
    final stamp =
        DateFormat('yyyy-MM-dd_HH-mm-ss', 'en').format(DateTime.now());
    final fileName = '${note.title}__نسخة_آمنة_$stamp.txt';
    final backupFile = File(p.join(_safeVaultDir.path, fileName));
    final textToSave = overrideContent ?? note.content;
    await backupFile.writeAsString(textToSave, encoding: utf8, flush: true);
    final stat = await backupFile.stat();

    return SafeBackupEntry(
      file: backupFile,
      originalNoteTitle: note.title,
      createdAt: stat.modified,
      sizeBytes: stat.size,
    );
  }

  Future<List<SafeBackupEntry>> listSafeBackupsForNote(
    RuknNoteFile note,
  ) async {
    if (!await _safeVaultDir.exists()) return [];
    final prefix = '${note.title}__نسخة_آمنة_';
    final entities = await _safeVaultDir.list().toList();
    final result = <SafeBackupEntry>[];

    for (final entity in entities) {
      if (entity is File && entity.path.toLowerCase().endsWith('.txt')) {
        final base = p.basename(entity.path);
        if (base.startsWith(prefix)) {
          final stat = await entity.stat();
          result.add(
            SafeBackupEntry(
              file: entity,
              originalNoteTitle: note.title,
              createdAt: stat.modified,
              sizeBytes: stat.size,
            ),
          );
        }
      }
    }

    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<String> restoreSafeBackupSmartly(
    RuknNoteFile note,
    SafeBackupEntry backup,
  ) async {
    final backupContent = await backup.file.readAsString(encoding: utf8);
    if (note.content.trim().isNotEmpty && note.content != backupContent) {
      await createSafeBackup(note, overrideContent: note.content);
    }
    await saveNoteContent(note, backupContent);
    return backupContent;
  }

  Future<void> deleteSafeBackup(SafeBackupEntry backup) async {
    if (await backup.file.exists()) {
      await backup.file.delete();
    }
  }

  Future<void> deleteNoteWithSafetyBackup(RuknNoteFile note) async {
    try {
      await createSafeBackup(note);
    } catch (_) {}

    final treeDocUri = _treeDocUris[note.file.path];
    if (treeDocUri != null) {
      try {
        await _nativeChannel.invokeMethod<bool>(
          'deleteTreeTextFile',
          {'docUri': treeDocUri},
        );
      } catch (_) {}
    } else if (await note.file.exists()) {
      await note.file.delete();
    }
    _pinnedTitles.remove(note.title);
    _checklistTitles.remove(note.title);
    _categoryMap.remove(note.title);
    await _saveMetadata();
    await refreshNotes();
  }

  Future<String?> exportFullVaultZip({
    required bool saveToDevice,
    required bool shareExternally,
  }) async {
    final archive = Archive();

    for (final note in _notes) {
      final bytes = utf8.encode(note.content);
      archive.addFile(
        ArchiveFile('ملفاتي/${note.title}.txt', bytes.length, bytes),
      );
    }

    if (await _safeVaultDir.exists()) {
      final entities = await _safeVaultDir.list().toList();
      for (final entity in entities) {
        if (entity is File && entity.path.toLowerCase().endsWith('.txt')) {
          final bytes = await entity.readAsBytes();
          final name = p.basename(entity.path);
          archive.addFile(
            ArchiveFile('$safeVaultFolderName/$name', bytes.length, bytes),
          );
        }
      }
    }

    final zipEncoder = ZipEncoder();
    final zipBytes = zipEncoder.encode(archive);
    if (zipBytes == null) return null;

    final stamp = DateFormat('yyyy-MM-dd_HH-mm', 'en').format(DateTime.now());
    final zipFileName = 'Rukn_Backup_$stamp.zip';

    String? savedLocation;
    if (saveToDevice) {
      try {
        savedLocation = await _nativeChannel.invokeMethod<String>(
          'saveToDownloads',
          {
            'fileName': zipFileName,
            'bytes': Uint8List.fromList(zipBytes),
            'mimeType': 'application/zip',
          },
        );
      } catch (_) {}
    }

    if (shareExternally) {
      final tempDir = await getTemporaryDirectory();
      final tempZip = File(p.join(tempDir.path, zipFileName));
      await tempZip.writeAsBytes(zipBytes, flush: true);
      await Share.shareXFiles(
        [
          XFile(
            tempZip.path,
            name: zipFileName,
            mimeType: 'application/zip',
          ),
        ],
        text: 'نسخة احتياطية شاملة من تطبيق رُكن',
      );
    }

    return savedLocation ?? zipFileName;
  }
}

class RenamedFallback {
  static RuknNoteFile from(File file, String title, RuknNoteFile old) {
    return old.copyWith(file: file, title: title);
  }
}
