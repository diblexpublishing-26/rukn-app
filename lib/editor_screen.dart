import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'gulf_themes.dart';
import 'luxury_ui.dart';
import 'smart_arabic_engine.dart';
import 'storage_vault.dart';
import 'share_card_studio.dart';
import 'settings_screen.dart';


/// متحكم نص مرن يدعم ٨ أوضاع فلاتر معزولة + مزامنة وضعي أندرويد الأصيلين.
class RuknRtlTextController extends TextEditingController {
  RuknRtlTextController({super.text});

  String modeId = 'native_hybrid';
  GlobalKey? editorFieldKey;

  Offset? _pendingTapPos;
  DateTime? _pendingTapTime;
  bool _isPointerDragged = false;

  // قفل مؤقت لمنع الكيبورد من إرجاع المؤشر أثناء نافذة الصدى الفوري (٢ أوضاع فقط)
  DateTime? _imeLockUntil;
  int? _imeLockFromOffset;
  int? _imeLockTargetOffset;
  TextAffinity? _imeLockAffinity;

  void markPointerDown(Offset globalPosition) {
    _pendingTapPos = globalPosition;
    _pendingTapTime = DateTime.now();
    _isPointerDragged = false;
  }

  void markPointerMove(Offset globalPosition) {
    final start = _pendingTapPos;
    if (start != null && (globalPosition - start).distance >= 18.0) {
      _isPointerDragged = true;
    }
  }

  void markPointerUp(Offset globalPosition) {
    if (!_isPointerDragged) {
      _pendingTapPos = globalPosition;
      _pendingTapTime = DateTime.now();
    }
  }

  void clearPointer() {
    _pendingTapPos = null;
    _pendingTapTime = null;
    _isPointerDragged = false;
  }

  void _armImeLock({
    required int fromOffset,
    required int targetOffset,
    required TextAffinity affinity,
    int durationMs = 160,
  }) {
    _imeLockFromOffset = fromOffset;
    _imeLockTargetOffset = targetOffset;
    _imeLockAffinity = affinity;
    _imeLockUntil = DateTime.now().add(Duration(milliseconds: durationMs));
  }

  bool _isWrapSpace(int cu) =>
      cu == 0x20 || cu == 0x09 || cu == 0xA0 || cu == 0x200F || cu == 0x200E;

  RenderEditable? _findRenderEditable() {
    final ctx = editorFieldKey?.currentContext;
    if (ctx == null) return null;
    RenderEditable? found;
    void visit(RenderObject obj) {
      if (found != null) return;
      if (obj is RenderEditable) {
        found = obj;
        return;
      }
      obj.visitChildren(visit);
    }

    final ro = ctx.findRenderObject();
    if (ro != null) visit(ro);
    return found;
  }

  @override
  set value(TextEditingValue newValue) {
    if (modeId == 'native_hybrid' || modeId == 'native_tlhc' || modeId == 'flutter_postframe_maxheight') {
      super.value = newValue;
      return;
    }

    final lockUntil = _imeLockUntil;
    if (lockUntil != null &&
        (modeId == 'flutter_pre_space' || modeId == 'flutter_tail_overhang')) {
      if (DateTime.now().isBefore(lockUntil) &&
          newValue.text == super.value.text &&
          newValue.selection.isValid &&
          newValue.selection.isCollapsed &&
          newValue.selection.baseOffset == _imeLockFromOffset &&
          (newValue.selection.baseOffset != _imeLockTargetOffset ||
              newValue.selection.affinity != _imeLockAffinity)) {
        super.value = newValue.copyWith(
          selection: TextSelection.collapsed(
            offset: _imeLockTargetOffset!,
            affinity: _imeLockAffinity!,
          ),
        );
        return;
      } else if (DateTime.now().isAfter(lockUntil)) {
        _imeLockUntil = null;
      }
    }

    final fixed = _applyIsolatedModeFix(newValue);
    super.value = fixed;
  }

  TextEditingValue _applyIsolatedModeFix(TextEditingValue newValue) {
    final tapPos = _pendingTapPos;
    final tapTime = _pendingTapTime;
    if (tapPos == null || tapTime == null || _isPointerDragged) {
      return newValue;
    }

    if (DateTime.now().difference(tapTime).inMilliseconds > 550) {
      clearPointer();
      return newValue;
    }

    if (newValue.text != super.value.text) return newValue;

    final sel = newValue.selection;
    if (!sel.isValid || !sel.isCollapsed) return newValue;

    final text = newValue.text;
    final o = sel.baseOffset;
    if (o <= 0 || o >= text.length) return newValue;
    if (text.codeUnitAt(o - 1) == 0x0A) return newValue;

    final re = _findRenderEditable();
    if (re == null || !re.attached) return newValue;

    try {
      final localTap = re.globalToLocal(tapPos);

      // الوضعان 4 و 10: تصحيح هندسي مباشر بمقارنة ارتفاع السطر الحقيقي بنقطة النقر
      if (modeId == 'flutter_dy_geometry' ||
          modeId == 'flutter_precision_assist') {
        final caretRect = re.getLocalRectForCaret(sel.base);
        if (caretRect.top > localTap.dy + 2.0) {
          int? best;
          final minK = math.max(0, o - 48);
          for (int k = o; k >= minK; k--) {
            final rUp = re.getLocalRectForCaret(
              TextPosition(offset: k, affinity: TextAffinity.upstream),
            );
            if (rUp.top <= localTap.dy + 2.0 &&
                rUp.bottom >= localTap.dy - 6.0) {
              best = k;
              break;
            }
            if (k < o) {
              final rDown = re.getLocalRectForCaret(
                TextPosition(offset: k, affinity: TextAffinity.downstream),
              );
              if (rDown.top <= localTap.dy + 2.0 &&
                  rDown.bottom >= localTap.dy - 6.0) {
                best = k;
                break;
              }
            }
          }
          if (best != null) {
            var t = best;
            while (t > 0 && _isWrapSpace(text.codeUnitAt(t - 1))) {
              t--;
            }
            final target = (t > 0) ? t : best;
            clearPointer();
            return newValue.copyWith(
              selection: TextSelection.collapsed(
                offset: target,
                affinity: TextAffinity.downstream,
              ),
            );
          }
        }
      }

      // فحص حد الالتفاف المشترك لباقي أوضاع فلاتر المعزولة
      final down = re.getLocalRectForCaret(
        TextPosition(offset: o, affinity: TextAffinity.downstream),
      );
      final up = re.getLocalRectForCaret(
        TextPosition(offset: o, affinity: TextAffinity.upstream),
      );
      if ((down.top - up.top).abs() < 1.0) return newValue;

      final midY = (down.center.dy + up.center.dy) / 2.0;
      if (localTap.dy >= midY) return newValue;

      clearPointer();

      // الوضع 3: الرجوع قبل مسافة الالتفاف + قفل 160ms ضد ارتداد الكيبورد
      if (modeId == 'flutter_pre_space') {
        var t = o;
        while (t > 0 && _isWrapSpace(text.codeUnitAt(t - 1))) {
          t--;
        }
        final target = (t > 0 && t != o) ? t : o;
        final aff = (target != o)
            ? TextAffinity.downstream
            : TextAffinity.upstream;
        _armImeLock(
          fromOffset: o,
          targetOffset: target,
          affinity: aff,
          durationMs: 160,
        );
        return newValue.copyWith(
          selection: TextSelection.collapsed(offset: target, affinity: aff),
        );
      }

      // الوضعان 5 و 6: الرجوع قبل مسافة الالتفاف بدون قفل IME
      if (modeId == 'flutter_no_composing' ||
          modeId == 'flutter_raw_editable') {
        var t = o;
        while (t > 0 && _isWrapSpace(text.codeUnitAt(t - 1))) {
          t--;
        }
        if (t > 0 && t != o) {
          return newValue.copyWith(
            selection: TextSelection.collapsed(offset: t),
          );
        }
        return newValue.copyWith(
          selection: TextSelection.collapsed(
            offset: o,
            affinity: TextAffinity.upstream,
          ),
        );
      }

      // الوضع 8: التثبيت على upstream + قفل 180ms
      if (modeId == 'flutter_tail_overhang') {
        _armImeLock(
          fromOffset: o,
          targetOffset: o,
          affinity: TextAffinity.upstream,
          durationMs: 180,
        );
        return newValue.copyWith(
          selection: TextSelection.collapsed(
            offset: o,
            affinity: TextAffinity.upstream,
          ),
        );
      }

      // الوضعان 7 و 9: تثبيت TextAffinity.upstream
      return newValue.copyWith(
        selection: TextSelection.collapsed(
          offset: o,
          affinity: TextAffinity.upstream,
        ),
      );
    } catch (_) {
      return newValue;
    }
  }
}

class EditorScreen extends StatefulWidget {
  final AppSettingsController settings;
  final StorageVaultController vault;
  final RuknNoteFile note;
  final bool initialEditMode;
  final String? initialSearchQuery;

  const EditorScreen({
    super.key,
    required this.settings,
    required this.vault,
    required this.note,
    this.initialEditMode = false,
    this.initialSearchQuery,
  });

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with WidgetsBindingObserver {
  late RuknRtlTextController _textController;
  final GlobalKey _editorFieldKey = GlobalKey();
  final ScrollController _readScrollController = ScrollController();
  final ScrollController _editScrollController = ScrollController();
  final FocusNode _editorFocusNode = FocusNode();

  late bool _isEditMode;
  late bool _isChecklistMode;
  bool _editChecklistAsText = false;
  final TextEditingController _checklistInputCtrl = TextEditingController();
  final FocusNode _checklistFocusNode = FocusNode();
  bool _isToolbarExpanded = true;
  bool _wasCompactLandscapeEditing = false;
  double _zoomFactor = 1.0;

  // البحث الذكي داخل المذكرة
  bool _showInNoteSearch = false;
  final TextEditingController _inNoteSearchCtrl = TextEditingController();
  String _inNoteQuery = '';
  List<SmartMatchRange> _matches = [];
  int _currentMatchIndex = 0;

  // التراجع والإعادة (Undo / Redo)
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  bool _isApplyingUndoRedo = false;

  // الحفظ التلقائي ومؤشرات الحالة الخفيفة (بدون إعادة بناء TextField أثناء الكتابة)
  Timer? _autoSaveTimer;
  Timer? _safetySaveTimer;
  bool _hasUnsavedChanges = false;
  late String _lastRecordedText;
  late final ValueNotifier<DocumentStats> _statsNotifier;
  final ValueNotifier<bool> _isSavingNotifier = ValueNotifier<bool>(false);

  // زر القفز السريع (أول / آخر المستند)
  bool _showJumpButton = false;
  bool _jumpToTop = false;

  AppSettingsController get s => widget.settings;
  StorageVaultController get v => widget.vault;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _isChecklistMode = widget.note.isChecklist;
    _isEditMode = widget.initialEditMode;
    _textController = RuknRtlTextController(text: widget.note.content)
      ..editorFieldKey = _editorFieldKey
      ..modeId = s.selectionFixMode;
    _lastRecordedText = widget.note.content;
    _statsNotifier = ValueNotifier<DocumentStats>(
      SmartArabicEngine.computeStats(widget.note.content),
    );
    _undoStack.add(widget.note.content);
    _safetySaveTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_hasUnsavedChanges) {
        _flushSaveNow();
      }
    });

    if (widget.initialSearchQuery != null &&
        widget.initialSearchQuery!.trim().isNotEmpty) {
      _showInNoteSearch = true;
      _inNoteSearchCtrl.text = widget.initialSearchQuery!.trim();
      _inNoteQuery = _inNoteSearchCtrl.text;
      _recomputeMatches();
    }

    _textController.addListener(_onTextChanged);
    _inNoteSearchCtrl.addListener(_onSearchQueryChanged);

    _readScrollController.addListener(_onScrollUpdated);
    _editScrollController.addListener(_onScrollUpdated);
    _ttsBridge.invokeMethod('setKeepScreenOn', s.keepScreenOn).catchError((_) => null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    _safetySaveTimer?.cancel();
    _ttsBridge.invokeMethod<String>('ttsStop').catchError((_) => null);
    if (_hasUnsavedChanges) {
      v.saveEmergencyDraft(widget.note.file.path, _textController.text);
      v.saveNoteContent(widget.note, _textController.text);
    }
    _statsNotifier.dispose();
    _isSavingNotifier.dispose();
    _textController.dispose();
    _readScrollController.dispose();
    _editScrollController.dispose();
    _editorFocusNode.dispose();
    _inNoteSearchCtrl.dispose();
    _checklistInputCtrl.dispose();
    _checklistFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (_hasUnsavedChanges) {
        v.saveEmergencyDraft(widget.note.file.path, _textController.text);
      }
      _flushSaveNow();
    }
  }

  void _onScrollUpdated() {
    final activeCtrl =
        _isEditMode ? _editScrollController : _readScrollController;
    if (!activeCtrl.hasClients) return;

    final maxScroll = activeCtrl.position.maxScrollExtent;
    final offset = activeCtrl.offset;

    final shouldShow = maxScroll > 260;
    final shouldJumpTop = offset > (maxScroll * 0.45);

    if (shouldShow != _showJumpButton || shouldJumpTop != _jumpToTop) {
      setState(() {
        _showJumpButton = shouldShow;
        _jumpToTop = shouldJumpTop;
      });
    }
  }

  void _onTextChanged() {
    if (_isApplyingUndoRedo) return;

    String current = _textController.text;
    // تجاهل إشعارات المؤشر والتكوين الوسيط للوحة المفاتيح العربية حتى لا يتشوه التشكيل أو الوصل
    if (current == _lastRecordedText) return;

    // استمرار القوائم تلقائياً عند الضغط على Enter أو الخروج منها بالضغط مرتين
    final sel = _textController.selection;
    if (sel.isCollapsed && sel.baseOffset > 0) {
      final smart = SmartArabicEngine.handleSmartListOnEnter(
        prevText: _lastRecordedText,
        currText: current,
        cursorOffset: sel.baseOffset,
      );
      if (smart != null) {
        final nextText = smart['text'] as String;
        final nextCursor = smart['cursor'] as int;
        _isApplyingUndoRedo = true;
        _lastRecordedText = nextText;
        _textController.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextCursor),
        );
        _isApplyingUndoRedo = false;
        current = nextText;
      }
    }
    _lastRecordedText = current;

    if (_undoStack.isEmpty || _undoStack.last != current) {
      _undoStack.add(current);
      if (_undoStack.length > 60) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }

    _hasUnsavedChanges = true;
    v.saveEmergencyDraft(widget.note.file.path, current);
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 250), _flushSaveNow);

    _statsNotifier.value = SmartArabicEngine.computeStats(current);
    if (_showInNoteSearch && _inNoteQuery.isNotEmpty) {
      setState(() {
        _recomputeMatches();
      });
    }
  }

  Future<void> _flushSaveNow() async {
    if (!_hasUnsavedChanges) return;
    _autoSaveTimer?.cancel();
    _isSavingNotifier.value = true;
    final snapshot = _textController.text;
    await v.saveNoteContent(widget.note, snapshot);
    if (_textController.text == snapshot) {
      _hasUnsavedChanges = false;
    }
    _isSavingNotifier.value = false;
    if (mounted && v.takeExternalWriteFailure(widget.note)) {
      _showExternalReadOnlyDialog();
    }
  }

  // الملف الأصلي لا يقبل الكتابة: لا نُظهر أنه حُفظ، ونعرض خيار حفظ نسخة صراحة.
  Future<void> _showExternalReadOnlyDialog() async {
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تعذر الحفظ في الملف الأصلي',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: s.textMainColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'الملف مفتوح للقراءة فقط، أو سحب النظام إذن الكتابة عنه. تعديلاتك لم تُحفظ في الملف الأصلي. تستطيع حفظ نسخة في مفكرات رُكن، والأصل يبقى كما هو.',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 13.5,
                height: 1.6,
                color: s.textSubColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'إغلاق بدون نسخة',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        color: s.textSubColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: s.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      await v.saveExternalAsCopy(
                          widget.note, _textController.text);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) {
                        showRuknToast(context, s, 'حُفظت نسخة في مفكرات رُكن');
                      }
                    },
                    child: Text(
                      'حفظ نسخة في رُكن',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _onSearchQueryChanged() {
    final q = _inNoteSearchCtrl.text.trim();
    if (q == _inNoteQuery) return;
    setState(() {
      _inNoteQuery = q;
      _recomputeMatches();
    });
  }

  void _recomputeMatches() {
    if (_inNoteQuery.isEmpty) {
      _matches = [];
      _currentMatchIndex = 0;
      return;
    }
    _matches = SmartArabicEngine.findSmartMatchRanges(
      _textController.text,
      _inNoteQuery,
    );
    if (_matches.isEmpty) {
      _currentMatchIndex = 0;
    } else if (_currentMatchIndex >= _matches.length) {
      _currentMatchIndex = 0;
    }
  }

  void _jumpToMatch(int delta) {
    if (_matches.isEmpty) return;
    RuknHaptics.selection();
    setState(() {
      _currentMatchIndex =
          (_currentMatchIndex + delta + _matches.length) % _matches.length;
    });

    final match = _matches[_currentMatchIndex];
    final textLen = _textController.text.length;
    if (textLen == 0) return;

    final fraction = (match.start / textLen).clamp(0.0, 1.0);
    final activeCtrl =
        _isEditMode ? _editScrollController : _readScrollController;
    if (activeCtrl.hasClients) {
      final target = activeCtrl.position.maxScrollExtent * fraction;
      activeCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }

    if (_isEditMode) {
      _textController.selection = TextSelection(
        baseOffset: match.start,
        extentOffset: match.end,
      );
    }
  }

  // التبديل السلس بين وضع القراءة ووضع التحرير مع حفظ نسبة التمرير
  void _toggleReadEditMode() {
    RuknHaptics.light();
    double scrollFraction = 0.0;
    final oldCtrl =
        _isEditMode ? _editScrollController : _readScrollController;
    if (oldCtrl.hasClients && oldCtrl.position.maxScrollExtent > 0) {
      scrollFraction =
          (oldCtrl.offset / oldCtrl.position.maxScrollExtent).clamp(0.0, 1.0);
    }

    if (_isEditMode) {
      _flushSaveNow();
      _editorFocusNode.unfocus();
    }

    setState(() {
      _isEditMode = !_isEditMode;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final newCtrl =
          _isEditMode ? _editScrollController : _readScrollController;
      if (newCtrl.hasClients && newCtrl.position.maxScrollExtent > 0) {
        newCtrl.jumpTo(newCtrl.position.maxScrollExtent * scrollFraction);
      }
      _onScrollUpdated();
    });
  }

  // إيقاف الاندفاع اللحظي وتنفيذ القفز لأول/آخر المستند
  void _performQuickJump() {
    RuknHaptics.light();
    final activeCtrl =
        _isEditMode ? _editScrollController : _readScrollController;
    if (!activeCtrl.hasClients) return;

    final target = _jumpToTop ? 0.0 : activeCtrl.position.maxScrollExtent;
    activeCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  // ===========================================================================
  // تنفيذ أدوات شريط التحرير الذكي
  // ===========================================================================
  static const MethodChannel _ttsBridge = MethodChannel('com.rukn.app/native');

  // استمع إلى النص: محرك النص إلى كلام في النظام (أندرويد). الضغط مرة أخرى يوقف القراءة.
  Future<void> _toggleListenToText() async {
    try {
      final status = await _ttsBridge.invokeMethod<String>('ttsStatus');
      if (status == 'speaking') {
        await _ttsBridge.invokeMethod<String>('ttsStop');
        if (mounted) showRuknToast(context, s, 'تم إيقاف القراءة');
        return;
      }
      final sel = _textController.selection;
      final text = (sel.isValid && !sel.isCollapsed)
          ? _textController.text.substring(sel.start, sel.end)
          : _textController.text;
      if (text.trim().isEmpty) {
        if (mounted) showRuknToast(context, s, 'لا يوجد نص للقراءة');
        return;
      }
      final res = await _ttsBridge.invokeMethod<String>('ttsSpeak', {'text': text});
      String outcome = res ?? 'error';
      if (outcome == 'starting') {
        await Future.delayed(const Duration(milliseconds: 1500));
        outcome = (await _ttsBridge.invokeMethod<String>('ttsStatus')) ?? 'error';
        if (outcome == 'ok' || outcome == 'speaking') outcome = 'ok';
      }
      if (!mounted) return;
      if (outcome == 'ok') {
        showRuknToast(context, s, 'جارٍ القراءة بصوت عالٍ، اضغط الأداة مرة أخرى للإيقاف');
      } else if (outcome == 'no_arabic') {
        showRuknToast(context, s, 'لا يوجد صوت عربي في محرك النص إلى كلام بالجهاز، ثبّته من إعدادات الجهاز');
      } else {
        showRuknToast(context, s, 'تعذر تشغيل القراءة الصوتية على هذا الجهاز');
      }
    } catch (_) {
      if (mounted) showRuknToast(context, s, 'تعذر تشغيل القراءة الصوتية على هذا الجهاز');
    }
  }

  Future<void> _executeEditorTool(String toolId) async {
    RuknHaptics.light();
    // توحيد أسماء الأدوات: أسماء القائمة (gulf_themes.dart) مقابل أسماء التنفيذ
    const aliases = {
      'copy': 'copy_all',
      'smart_calc': 'calc_sum',
      'num_convert': 'convert_numbers',
      'datetime': 'date_stamp',
      'checklist': 'checklist',
    };
    toolId = aliases[toolId] ?? toolId;
    switch (toolId) {
      case 'undo':
        if (_undoStack.length > 1) {
          _isApplyingUndoRedo = true;
          final current = _undoStack.removeLast();
          _redoStack.add(current);
          final prev = _undoStack.last;
          _textController.value = TextEditingValue(
            text: prev,
            selection: TextSelection.collapsed(offset: prev.length),
          );
          _isApplyingUndoRedo = false;
          _hasUnsavedChanges = true;
          _flushSaveNow();
          setState(() {});
        } else {
          showRuknToast(context, s, 'لا توجد خطوات سابقة للتراجع');
        }
        break;

      case 'redo':
        if (_redoStack.isNotEmpty) {
          _isApplyingUndoRedo = true;
          final next = _redoStack.removeLast();
          _undoStack.add(next);
          _textController.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          _isApplyingUndoRedo = false;
          _hasUnsavedChanges = true;
          _flushSaveNow();
          setState(() {});
        } else {
          showRuknToast(context, s, 'لا توجد خطوات للإعادة');
        }
        break;

      case 'copy_all':
        {
          final sel = _textController.selection;
          final hasSel = sel.isValid && !sel.isCollapsed;
          final textToCopy = hasSel
              ? _textController.text.substring(sel.start, sel.end)
              : _textController.text;
          if (textToCopy.isEmpty) {
            showRuknToast(context, s, 'لا يوجد نص للنسخ', isError: true);
            break;
          }
          await Clipboard.setData(ClipboardData(text: textToCopy));
          if (mounted) {
            showRuknToast(
              context,
              s,
              hasSel ? 'تم نسخ النص المحدد' : 'تم نسخ كامل النص',
            );
          }
        }
        break;

      case 'cut':
        {
          final sel = _textController.selection;
          if (!sel.isValid || sel.isCollapsed) {
            showRuknToast(context, s, 'حدد النص أولاً ثم اضغط قص', isError: true);
            break;
          }
          await Clipboard.setData(
            ClipboardData(text: _textController.text.substring(sel.start, sel.end)),
          );
          _insertAtCursor('');
          if (mounted) showRuknToast(context, s, 'تم قص النص المحدد');
        }
        break;

      case 'select_all':
        _editorFocusNode.requestFocus();
        _textController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _textController.text.length,
        );
        break;

      case 'select_up':
        _editorFocusNode.requestFocus();
        _textController.selection = TextSelection(
          baseOffset: _textController.selection.isValid
              ? _textController.selection.end
              : _textController.text.length,
          extentOffset: 0,
        );
        break;

      case 'select_down':
        _editorFocusNode.requestFocus();
        _textController.selection = TextSelection(
          baseOffset: _textController.selection.isValid
              ? _textController.selection.start
              : 0,
          extentOffset: _textController.text.length,
        );
        break;

      case 'checklist':
        final cursor = _textController.selection.isValid
            ? _textController.selection.start
            : _textController.text.length;
        final updated = SmartArabicEngine.toggleChecklistAtCursor(_textController.text, cursor);
        _replaceFullText(updated);
        break;

      case 'numbered_list':
        {
          final selNum = _textController.selection;
          final st = selNum.isValid ? selNum.start : _textController.text.length;
          final en = selNum.isValid ? selNum.end : _textController.text.length;
          final resNum = SmartArabicEngine.applyListFormattingToSelection(
            _textController.text,
            st,
            en,
            numbered: true,
          );
          _editorFocusNode.requestFocus();
          _textController.value = TextEditingValue(
            text: resNum['text'] as String,
            selection: TextSelection(
              baseOffset: resNum['selStart'] as int,
              extentOffset: resNum['selEnd'] as int,
            ),
          );
        }
        break;

      case 'signature':
        {
          final sig = s.signatureText.trim();
          if (sig.isEmpty) {
            showRuknToast(context, s, 'أضف التوقيع أولاً من الإعدادات', isError: true);
          } else {
            _insertAtCursor('\n$sig\n');
          }
        }
        break;

      case 'find_replace':
        await _showFindReplaceDialog();
        break;

      case 'paste':
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final clip = data?.text ?? '';
        if (clip.isNotEmpty) {
          _insertAtCursor(clip);
        }
        break;

      case 'search':
        setState(() {
          _showInNoteSearch = !_showInNoteSearch;
          if (!_showInNoteSearch) {
            _inNoteSearchCtrl.clear();
          }
        });
        break;

      case 'tts_listen':
        await _toggleListenToText();
        break;

      case 'auto_format':
        final formatted =
            SmartArabicEngine.autoFormatArabicText(_textController.text);
        _replaceFullText(formatted);
        showRuknToast(context, s, 'تم تنسيق النص وترتيب المسافات وعلامات الترقيم');
        break;

      case 'calc_sum':
        final sel = _textController.selection;
        final targetText = (sel.isValid && !sel.isCollapsed)
            ? _textController.text.substring(sel.start, sel.end)
            : _textController.text;
        final res = SmartArabicEngine.calculateNumbersInText(targetText);
        if (res == null) {
          showRuknToast(
            context,
            s,
            'لم يتم العثور على أرقام في النص لحسابها',
            isError: true,
          );
        } else {
          await _showSumReportModal(res.count, res.sum, res.formattedReport);
        }
        break;

      case 'convert_numbers':
        {
          final currentlyArabic = SmartArabicEngine.usesArabicIndicDigits(_textController.text);
          final converted = currentlyArabic
              ? SmartArabicEngine.toWesternDigits(_textController.text)
              : SmartArabicEngine.toArabicIndicDigits(_textController.text);
          _replaceFullText(converted);
          showRuknToast(
            context,
            s,
            currentlyArabic ? 'تم التحويل إلى أرقام إنجليزية (0123)' : 'تم التحويل إلى أرقام عربية (٠١٢٣)',
          );
        }
        break;

      case 'date_stamp':
        final stamp = SmartArabicEngine.getFormattedHijriAndGregorianNow();
        _insertAtCursor('\n$stamp\n');
        break;

      case 'bullet_list':
        {
          final selBul = _textController.selection;
          final st = selBul.isValid ? selBul.start : _textController.text.length;
          final en = selBul.isValid ? selBul.end : _textController.text.length;
          final resBul = SmartArabicEngine.applyListFormattingToSelection(
            _textController.text,
            st,
            en,
            numbered: false,
          );
          _editorFocusNode.requestFocus();
          _textController.value = TextEditingValue(
            text: resBul['text'] as String,
            selection: TextSelection(
              baseOffset: resBul['selStart'] as int,
              extentOffset: resBul['selEnd'] as int,
            ),
          );
        }
        break;

      case 'divider':
        _insertAtCursor('\n────────────────────\n');
        break;

      case 'share_card':
        await _flushSaveNow();
        if (mounted) {
          await showRuknShareCardStudio(
            context: context,
            settings: s,
            noteTitle: widget.note.title,
            noteContent: _textController.text,
          );
        }
        break;

      case 'clear_all':
        if (_textController.text.trim().isEmpty) return;
        await _confirmClearAllText();
        break;

      default:
        showRuknToast(context, s, 'هذه الأداة غير متاحة', isError: true);
        break;
    }
  }

  Future<void> _showFindReplaceDialog() async {
    final findCtrl = TextEditingController();
    final replaceCtrl = TextEditingController();
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'بحث واستبدال',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: s.textMainColor,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: findCtrl,
              style: TextStyle(fontFamily: s.fontFamily, color: s.textMainColor),
              decoration: InputDecoration(
                labelText: 'النص المراد البحث عنه',
                labelStyle: TextStyle(fontFamily: s.fontFamily, color: s.textSubColor),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: replaceCtrl,
              style: TextStyle(fontFamily: s.fontFamily, color: s.textMainColor),
              decoration: InputDecoration(
                labelText: 'استبدال بـ',
                labelStyle: TextStyle(fontFamily: s.fontFamily, color: s.textSubColor),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text('إلغاء',
                        style: TextStyle(
                            fontFamily: s.fontFamily,
                            color: s.textSubColor,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: s.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final f = findCtrl.text;
                      if (f.isEmpty) return;
                      final text = _textController.text;
                      final ranges = SmartArabicEngine.findSmartMatchRanges(text, f);
                      Navigator.of(ctx).pop();
                      if (ranges.isEmpty) {
                        showRuknToast(context, s, 'لم يتم العثور على النص', isError: true);
                        return;
                      }
                      _replaceFullText(SmartArabicEngine.smartReplaceAll(text, f, replaceCtrl.text));
                      showRuknToast(context, s, 'تم استبدال ${ranges.length} موضع');
                    },
                    child: Text('استبدال الكل',
                        style: TextStyle(
                            fontFamily: s.fontFamily, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    findCtrl.dispose();
    replaceCtrl.dispose();
  }

  void _insertAtCursor(String insertion) {
    final text = _textController.text;
    final sel = _textController.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;

    final newText = text.replaceRange(start, end, insertion);
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + insertion.length),
    );
  }

  void _replaceFullText(String newText) {
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }

  Future<void> _showSumReportModal(
    int count,
    double sum,
    String report,
  ) async {
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.calculate_outlined, color: s.accentInkColor, size: 24),
                const SizedBox(width: 10),
                Flexible(child: Text(
                  'الحاسبة الذكية للأرقام',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: s.textMainColor,
                  ),
                )),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: s.bgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: s.borderColor),
              ),
              child: Text(
                report,
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.6,
                  color: s.textMainColor,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'إغلاق',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        color: s.textSubColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: s.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.add_task_rounded, size: 18),
                    label: Text(
                      'إدراج المجموع في الملف',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _insertAtCursor('\n$report\n');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearAllText() async {
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'مسح كامل النص؟',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFDC2626),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'سيتم تفريغ محتوى الملف بالكامل (يمكنك التراجع عبر زر التراجع فوراً).',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 13.5,
                color: s.textMainColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'إلغاء',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        color: s.textSubColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _replaceFullText('');
                    },
                    child: Text(
                      'مسح النص',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // نافذة تخصيص أدوات التحرير موجودة الآن في settings_screen.dart (مشتركة مع الإعدادات)
  Future<void> _showCustomizeToolbarDialog() async {
    await showRuknToolbarCustomizer(context, s);
    if (mounted) setState(() {});
  }

  // نص المفكرة له حجمه المستقل؛ لا يتأثر بتكبير واجهة التطبيق (منعاً للتكبير المزدوج)
  Widget _noUiScale(Widget child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    _textController.modeId = s.selectionFixMode;
    final effectiveFontSize =
        (s.baseFontSize * _zoomFactor * s.fontOpticalScale).clamp(12.0, 50.0);
    final mq = MediaQuery.of(context);
    final isLandscape = mq.orientation == Orientation.landscape;
    final isCompactLandscape = isLandscape && mq.size.height < 540;
    final isKeyboardOpen = mq.viewInsets.bottom > 80;
    final isCompactLandscapeEditing = isCompactLandscape && isKeyboardOpen && _isEditMode;

    if (isCompactLandscapeEditing != _wasCompactLandscapeEditing) {
      _wasCompactLandscapeEditing = isCompactLandscapeEditing;
      if (isCompactLandscapeEditing && _isToolbarExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isToolbarExpanded) {
            setState(() => _isToolbarExpanded = false);
          }
        });
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _flushSaveNow();
        if (mounted) Navigator.of(context).pop();
      },
      child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: s.paperColor,
        body: Column(
          children: [
            // 1. الشريط العلوي المدمج (ارتفاع موحّد لجميع الأزرار)
            _buildTopAppBar(compactLandscape: isCompactLandscape),

            // 2. شريط البحث داخل الملف (إن كان مفعلاً)
            if (_showInNoteSearch) _buildInNoteSearchBar(),

            // 3. شريط أدوات التحرير الذكي (في وضع التحرير النصي)
            if ((!_isChecklistMode || _editChecklistAsText) && _isEditMode)
              _buildCollapsibleSmartToolbar(compactLandscape: isCompactLandscape),

            // 4. مساحة القراءة / التحرير / قائمة المهام مع شريط التمرير غير المتعارض مع التحديد
            Expanded(
              child: Stack(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: RawScrollbar(
                      controller: _isEditMode
                          ? _editScrollController
                          : _readScrollController,
                      thumbVisibility: true,
                      interactive: false,
                      thickness: 5,
                      radius: const Radius.circular(8),
                      thumbColor: s.accentColor.withOpacity(0.50),
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: (_isChecklistMode && !_editChecklistAsText)
                            ? _noUiScale(_buildChecklistView(effectiveFontSize))
                            : (_isEditMode
                                ? _noUiScale(_buildEditorView(effectiveFontSize, compactLandscape: isCompactLandscape))
                                : _noUiScale(_buildReaderView(effectiveFontSize))),
                      ),
                    ),
                  ),

                  // الزر العائم الذكي في أسفل اليسار (أول المستند / آخر المستند) مصغر بدرجتين
                  if (_showJumpButton && !isCompactLandscapeEditing)
                    Positioned(
                      left: 14,
                      bottom: 10,
                      child: RuknSpringButton(
                        onTap: _performQuickJump,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: s.primaryColor.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: s.accentColor.withOpacity(0.65),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.18),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _jumpToTop
                                    ? Icons.vertical_align_top_rounded
                                    : Icons.vertical_align_bottom_rounded,
                                color: s.accentColor,
                                size: 13.5,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _jumpToTop ? 'أول المستند' : 'آخر المستند',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 5. الشريط السفلي للإحصائيات وحالة الحفظ (يُخفى تلقائياً في الوضع الأفقي أثناء التحرير لتوسيع مساحة الكتابة)
            if (!(isCompactLandscape && (isKeyboardOpen || _isEditMode)))
              _buildBottomStatsBar(),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildTopAppBar({bool compactLandscape = false}) {
    final zoomPct = (_zoomFactor * 100).round();
    final double ctrlH = compactLandscape ? 26 : 30;
    final double iconSize = compactLandscape ? 14 : 15;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [s.primaryColor, s.primaryDarkColor],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: [
          BoxShadow(
            color: s.primaryDarkColor.withOpacity(0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: compactLandscape ? 4 : 7,
          ),
          child: Row(
            children: [
              // زر رجوع بنفس ارتفاع أزرار الشريط العلوي تماماً
              RuknSpringButton(
                onTap: () async {
                  await _flushSaveNow();
                  if (mounted) Navigator.of(context).pop();
                },
                child: Container(
                  width: ctrlH,
                  height: ctrlH,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: iconSize + 1,
                  ),
                ),
              ),
              const SizedBox(width: 7),

              // عنوان الملف (بمساحة واسعة وواضحة)
              Expanded(
                child: Text(
                  widget.note.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: compactLandscape ? 14 : 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 5),

              // زر البحث داخل الملف (رمز فقط في الوضع الاحترافي)
              if (!s.isSimpleUi) ...[
                RuknSpringButton(
                  onTap: () {
                    RuknHaptics.selection();
                    setState(() => _showInNoteSearch = !_showInNoteSearch);
                  },
                  child: Container(
                    width: ctrlH,
                    height: ctrlH,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _showInNoteSearch
                          ? s.accentColor
                          : Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: s.accentColor.withOpacity(0.50)),
                    ),
                    child: Icon(
                      Icons.search_rounded,
                      size: iconSize,
                      color: _showInNoteSearch ? const Color(0xFF111827) : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // كبسولة التكبير والتصغير بنفس الارتفاع الموحد [ + | 100% | - ]
              Container(
                height: ctrlH,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: s.accentColor.withOpacity(0.42),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(7),
                      ),
                      onTap: () {
                        RuknHaptics.selection();
                        setState(() {
                          _zoomFactor = (_zoomFactor + 0.1).clamp(0.7, 2.0);
                        });
                      },
                      child: SizedBox(
                        width: 22,
                        height: ctrlH,
                        child: const Icon(
                          Icons.add_rounded,
                          size: 13.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        RuknHaptics.light();
                        setState(() => _zoomFactor = 1.0);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        child: Text(
                          '$zoomPct%',
                          style: TextStyle(
                            fontFamily: s.fontFamily,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: s.accentColor,
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(7),
                      ),
                      onTap: () {
                        RuknHaptics.selection();
                        setState(() {
                          _zoomFactor = (_zoomFactor - 0.1).clamp(0.7, 2.0);
                        });
                      },
                      child: SizedBox(
                        width: 22,
                        height: ctrlH,
                        child: const Icon(
                          Icons.remove_rounded,
                          size: 13.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // زر التحويل لقائمة مهام (رمز فقط في الوضع الاحترافي)
              if (!s.isSimpleUi) ...[
                const SizedBox(width: 4),
                RuknSpringButton(
                  onTap: () async {
                    RuknHaptics.selection();
                    await v.toggleChecklistMode(widget.note);
                    if (mounted) {
                      setState(() {
                        _isChecklistMode = !_isChecklistMode;
                        _editChecklistAsText = false;
                        if (_isChecklistMode) {
                          _editorFocusNode.unfocus();
                        }
                      });
                      showRuknToast(
                        context,
                        s,
                        _isChecklistMode
                            ? 'تم التبديل إلى وضع قائمة المهام والمشتريات'
                            : 'تم التبديل إلى وضع الملف النصي',
                      );
                    }
                  },
                  child: Container(
                    width: ctrlH,
                    height: ctrlH,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _isChecklistMode
                          ? s.accentColor
                          : Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: s.accentColor.withOpacity(0.55)),
                    ),
                    child: Icon(
                      Icons.checklist_rtl_rounded,
                      size: iconSize,
                      color: _isChecklistMode ? const Color(0xFF111827) : Colors.white,
                    ),
                  ),
                ),
              ],

              const SizedBox(width: 4),
              // زر التبديل بين القراءة والتحرير أو القائمة (بنفس ارتفاع الشريط العلوي)
              RuknSpringButton(
                onTap: () {
                  if (_isChecklistMode) {
                    RuknHaptics.selection();
                    setState(() {
                      _editChecklistAsText = !_editChecklistAsText;
                      if (_editChecklistAsText) {
                        _isEditMode = true;
                      } else {
                        _editorFocusNode.unfocus();
                      }
                    });
                  } else {
                    _toggleReadEditMode();
                  }
                },
                child: Builder(
                  builder: (_) {
                    final bool highlightEditCta = _isChecklistMode
                        ? !_editChecklistAsText
                        : !_isEditMode;
                    return Container(
                      height: ctrlH,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: highlightEditCta
                            ? s.accentColor
                            : Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: s.accentColor.withOpacity(highlightEditCta ? 0.9 : 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isChecklistMode
                                ? (_editChecklistAsText
                                    ? Icons.checklist_rtl_rounded
                                    : Icons.edit_note_rounded)
                                : (_isEditMode
                                    ? Icons.visibility_outlined
                                    : Icons.edit_note_rounded),
                            size: iconSize - 1,
                            color: highlightEditCta
                                ? const Color(0xFF111827)
                                : Colors.white,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            _isChecklistMode
                                ? (_editChecklistAsText ? 'القائمة' : 'تحرير')
                                : (_isEditMode ? 'قراءة' : 'تحرير'),
                            style: TextStyle(
                              fontFamily: s.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: highlightEditCta
                                  ? const Color(0xFF111827)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInNoteSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: s.cardColor,
        border: Border(bottom: BorderSide(color: s.borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: s.bgColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s.borderColor),
              ),
              child: TextField(
                controller: _inNoteSearchCtrl,
                autofocus: true,
                maxLines: 1,
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 13.5,
                  height: 1.2,
                  color: s.textMainColor,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'ابحث داخل هذا الملف...',
                  hintStyle: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 12.5,
                    color: s.textSubColor,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: s.accentInkColor,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 36,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _matches.isEmpty
                ? '0/0'
                : '${_currentMatchIndex + 1}/${_matches.length}',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: s.accentInkTextColor,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.keyboard_arrow_up_rounded,
              color: s.textMainColor,
            ),
            onPressed: () => _jumpToMatch(-1),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: s.textMainColor,
            ),
            onPressed: () => _jumpToMatch(1),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: s.textSubColor,
            ),
            onPressed: () {
              setState(() {
                _showInNoteSearch = false;
                _inNoteSearchCtrl.clear();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsibleSmartToolbar({bool compactLandscape = false}) {
    final visibleTools = s.visibleEditorTools;
    final iconsOnly = s.toolbarShowIconsOnly;
    final isArabicDigits = SmartArabicEngine.usesArabicIndicDigits(_textController.text);

    return Container(
      decoration: BoxDecoration(
        color: s.cardColor,
        border: Border(bottom: BorderSide(color: s.borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isToolbarExpanded)
            SizedBox(
              height: (compactLandscape ? 34 : 38) * s.uiTextScale,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: compactLandscape ? 4 : 5,
                ),
                itemCount: visibleTools.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 5),
                itemBuilder: (_, idx) {
                  if (idx == visibleTools.length) {
                    return GestureDetector(
                      onTap: _showCustomizeToolbarDialog,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: s.bgColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: s.accentColor.withOpacity(0.55),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 14.5,
                              color: s.accentInkColor,
                            ),
                            if (!iconsOnly) ...[
                              const SizedBox(width: 4),
                              Text(
                                'تخصيص',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: s.accentInkColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }

                  final tool = visibleTools[idx];
                  final displayLabel = tool.id == 'num_convert'
                      ? (isArabicDigits ? 'أرقام إنجليزية' : 'أرقام عربية')
                      : tool.label;
                  return Tooltip(
                    message: displayLabel,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _executeEditorTool(tool.id),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: iconsOnly ? 8 : 9,
                        ),
                        decoration: BoxDecoration(
                          color: s.bgColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: s.borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tool.icon,
                              size: 15,
                              color: s.accentInkColor,
                            ),
                            if (!iconsOnly) ...[
                              const SizedBox(width: 4),
                              Text(
                                displayLabel,
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: s.textMainColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // شريط طي / إظهار الأدوات المدمج
          GestureDetector(
            onTap: () {
              RuknHaptics.selection();
              setState(() => _isToolbarExpanded = !_isToolbarExpanded);
            },
            child: Container(
              width: double.infinity,
              height: compactLandscape ? 15 : 17,
              alignment: Alignment.center,
              color: s.bgColor.withOpacity(0.45),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isToolbarExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: compactLandscape ? 11 : 12,
                    color: s.textSubColor,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    _isToolbarExpanded ? 'إخفاء الأدوات' : 'إظهار الأدوات',
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: compactLandscape ? 8.0 : 8.5,
                      fontWeight: FontWeight.w600,
                      color: s.textSubColor,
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

  void _applyChecklistItems(List<RuknChecklistItem> items) {
    final serialized = SmartArabicEngine.serializeChecklistItems(items);
    _lastRecordedText = serialized;
    _isApplyingUndoRedo = true;
    _textController.value = TextEditingValue(
      text: serialized,
      selection: TextSelection.collapsed(offset: serialized.length),
    );
    _isApplyingUndoRedo = false;
    _hasUnsavedChanges = true;
    v.saveEmergencyDraft(widget.note.file.path, serialized);
    _statsNotifier.value = SmartArabicEngine.computeStats(serialized);
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 180), _flushSaveNow);
    setState(() {});
  }

  void _addChecklistItem(String rawText) {
    final clean = rawText.trim();
    if (clean.isEmpty) return;
    final items = SmartArabicEngine.parseChecklistItems(_textController.text);
    items.add(RuknChecklistItem(text: clean, done: false));
    _checklistInputCtrl.clear();
    _applyChecklistItems(items);
    _checklistFocusNode.requestFocus();
  }

  Future<void> _editChecklistItemDialog(
    List<RuknChecklistItem> items,
    int index,
  ) async {
    final editCtrl = TextEditingController(text: items[index].text);
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'تعديل المهمة',
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: s.textMainColor,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: editCtrl,
              autofocus: true,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: s.fontFamily, color: s.textMainColor),
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text('إلغاء', style: TextStyle(fontFamily: s.fontFamily, color: s.textSubColor)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: s.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      final updated = editCtrl.text.trim();
                      Navigator.of(ctx).pop();
                      if (updated.isNotEmpty) {
                        items[index] = RuknChecklistItem(text: updated, done: items[index].done);
                        _applyChecklistItems(items);
                      }
                    },
                    child: Text('حفظ', style: TextStyle(fontFamily: s.fontFamily, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    editCtrl.dispose();
  }

  Widget _buildChecklistView(double fontSize) {
    final items = SmartArabicEngine.parseChecklistItems(_textController.text);
    final doneCount = items.where((e) => e.done).length;
    final total = items.length;
    final progress = total == 0 ? 0.0 : doneCount / total;

    return ListView(
      controller: _readScrollController,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 84),
      children: [
        // بطاقة التقدم اليومي للمهام والمشتريات
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: s.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: s.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.checklist_rtl_rounded, color: s.accentInkColor, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      total == 0
                          ? 'قائمة مهام ومشتريات جاهزة'
                          : 'المُنجز: $doneCount من $total (${(progress * 100).round()}%)',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: s.textMainColor,
                      ),
                    ),
                  ),
                  if (doneCount > 0)
                    TextButton(
                      onPressed: () {
                        RuknHaptics.light();
                        _applyChecklistItems(items.where((e) => !e.done).toList());
                      },
                      child: Text(
                        'مسح المنجز',
                        style: TextStyle(
                          fontFamily: s.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                ],
              ),
              if (total > 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: s.bgColor,
                    valueColor: AlwaysStoppedAnimation<Color>(s.primaryColor),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // حقل إضافة غرض أو مهمة جديدة
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: s.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: s.accentColor.withOpacity(0.45)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _checklistInputCtrl,
                  focusNode: _checklistFocusNode,
                  textDirection: TextDirection.rtl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _addChecklistItem,
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 14.5,
                    color: s.textMainColor,
                  ),
                  decoration: InputDecoration(
                    hintText: 'أضف غرضاً أو مهمة جديدة...',
                    hintStyle: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 13.5,
                      color: s.textSubColor,
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RuknSpringButton(
                onTap: () => _addChecklistItem(_checklistInputCtrl.text),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: s.primaryColor,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (items.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: s.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: s.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ابدأ بقالب جاهز بضغطة واحدة:',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: s.textSubColor,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      label: Text('مقاضي البيت', style: TextStyle(fontFamily: s.fontFamily, fontWeight: FontWeight.w700)),
                      onPressed: () => _applyChecklistItems([
                        RuknChecklistItem(text: 'خبز وطازجات الصباح', done: false),
                        RuknChecklistItem(text: 'حليب وقهوة عربية وهيل', done: false),
                        RuknChecklistItem(text: 'خضار وفواكه الموسم', done: false),
                        RuknChecklistItem(text: 'مياه شرب', done: false),
                      ]),
                    ),
                    ActionChip(
                      label: Text('المهام اليومية', style: TextStyle(fontFamily: s.fontFamily, fontWeight: FontWeight.w700)),
                      onPressed: () => _applyChecklistItems([
                        RuknChecklistItem(text: 'مراجعة جدول اليوم والأولويات', done: false),
                        RuknChecklistItem(text: 'إنجاز المهمة الرئيسية قبل الظهر', done: false),
                        RuknChecklistItem(text: 'التواصل والمتابعة المسائية', done: false),
                      ]),
                    ),
                    ActionChip(
                      label: Text('حقيبة السفر', style: TextStyle(fontFamily: s.fontFamily, fontWeight: FontWeight.w700)),
                      onPressed: () => _applyChecklistItems([
                        RuknChecklistItem(text: 'جواز السفر والبطاقات', done: false),
                        RuknChecklistItem(text: 'شاحن الهاتف والباوربانك', done: false),
                        RuknChecklistItem(text: 'الثوب والملابس الأساسية', done: false),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ] else
          ...List.generate(items.length, (idx) {
            final item = items[idx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: item.done ? s.bgColor : s.cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: item.done
                        ? s.borderColor.withOpacity(0.6)
                        : s.accentColor.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: item.done,
                      activeColor: s.primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      onChanged: (val) {
                        RuknHaptics.selection();
                        items[idx] = RuknChecklistItem(
                          text: item.text,
                          done: val ?? !item.done,
                        );
                        _applyChecklistItems(items);
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _editChecklistItemDialog(items, idx),
                        child: Text(
                          item.text,
                          style: TextStyle(
                            fontFamily: s.fontFamily,
                            fontSize: fontSize.clamp(14.0, 22.0),
                            height: 1.55,
                            fontWeight: item.done ? FontWeight.w500 : FontWeight.w700,
                            color: item.done ? s.textSubColor : s.textMainColor,
                            decoration: item.done
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, size: 18, color: s.textSubColor),
                      onPressed: () {
                        RuknHaptics.light();
                        items.removeAt(idx);
                        _applyChecklistItems(items);
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildReaderView(double fontSize) {
    final content = _textController.text;
    final isSelectionAreaMode = s.selectionFixMode == 'flutter_selection_area';

    Widget buildReaderBody() {
      if (content.trim().isEmpty) {
        return Padding(
          padding: const EdgeInsets.only(top: 60),
          child: Center(
            child: Text(
              'الملف فارغ — اضغط على زر "تحرير" في الأعلى أو انقر مرتين للكتابة',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 14,
                color: s.textSubColor,
              ),
            ),
          ),
        );
      }

      if (isSelectionAreaMode) {
        return SelectionArea(
          child: (_showInNoteSearch && _inNoteQuery.isNotEmpty)
              ? Text.rich(
                  SmartArabicEngine.buildHighlightedTextSpan(
                    text: content,
                    query: _inNoteQuery,
                    baseStyle: TextStyle(
                      fontFamily: s.fontFamily,
                      fontFamilyFallback: s.font.fontFamilyFallback,
                      fontSize: fontSize,
                      height: 1.72,
                      color: s.textMainColor,
                    ),
                  ),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: true,
                    applyHeightToLastDescent: true,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                )
              : Text(
                  content,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: true,
                    applyHeightToLastDescent: true,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontFamilyFallback: s.font.fontFamilyFallback,
                    fontSize: fontSize,
                    height: 1.72,
                    color: s.textMainColor,
                  ),
                ),
        );
      }

      return (_showInNoteSearch && _inNoteQuery.isNotEmpty)
          ? SelectableText.rich(
              SmartArabicEngine.buildHighlightedTextSpan(
                text: content,
                query: _inNoteQuery,
                baseStyle: TextStyle(
                  fontFamily: s.fontFamily,
                  fontFamilyFallback: s.font.fontFamilyFallback,
                  fontSize: fontSize,
                  height: 1.72,
                  color: s.textMainColor,
                ),
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: true,
                applyHeightToLastDescent: true,
                leadingDistribution: TextLeadingDistribution.even,
              ),
              magnifierConfiguration: TextMagnifierConfiguration.disabled,
              selectionHeightStyle: s.selectionFixMode == 'flutter_postframe_maxheight'
                  ? ui.BoxHeightStyle.max
                  : ui.BoxHeightStyle.includeLineSpacingMiddle,
              selectionWidthStyle: ui.BoxWidthStyle.tight,
            )
          : SelectableText(
              content,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: true,
                applyHeightToLastDescent: true,
                leadingDistribution: TextLeadingDistribution.even,
              ),
              magnifierConfiguration: TextMagnifierConfiguration.disabled,
              selectionHeightStyle: s.selectionFixMode == 'flutter_postframe_maxheight'
                  ? ui.BoxHeightStyle.max
                  : ui.BoxHeightStyle.includeLineSpacingMiddle,
              selectionWidthStyle: ui.BoxWidthStyle.tight,
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontFamilyFallback: s.font.fontFamilyFallback,
                fontSize: fontSize,
                height: 1.72,
                color: s.textMainColor,
              ),
            );
    }

    final isP11Mode = s.selectionFixMode == 'flutter_postframe_maxheight';
    final scrollChild = SingleChildScrollView(
      controller: _readScrollController,
      padding: const EdgeInsets.fromLTRB(32, 18, 22, 64),
      child: SizedBox(
        width: double.infinity,
        child: buildReaderBody(),
      ),
    );
    if (isP11Mode) {
      return scrollChild;
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: _toggleReadEditMode,
      child: scrollChild,
    );
  }

  int? _p11Pointer;
  Offset? _p11PointerDown;
  bool _p11PointerMoved = false;

  void _p11Down(int pointer, Offset position) {
    _p11Pointer = pointer;
    _p11PointerDown = position;
    _p11PointerMoved = false;
  }

  void _p11Move(int pointer, Offset position) {
    if (_p11Pointer != pointer || _p11PointerDown == null) return;
    if ((position - _p11PointerDown!).distance > kTouchSlop) {
      _p11PointerMoved = true;
    }
  }

  void _p11Reset() {
    _p11Pointer = null;
    _p11PointerDown = null;
    _p11PointerMoved = false;
  }

  void _p11Up(int pointer, Offset position) {
    final down = _p11PointerDown;
    final isTap = _p11Pointer == pointer &&
        down != null &&
        !_p11PointerMoved &&
        (position - down).distance <= kTouchSlop;
    _p11Reset();
    if (!isTap) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _correctP11SoftWrapTap(position);
    });
  }

  void _p11Cancel(int pointer) {
    if (_p11Pointer == pointer) _p11Reset();
  }

  RenderEditable? _findRenderEditableInTree(RenderObject? object) {
    if (object is RenderEditable) return object;
    RenderEditable? result;
    object?.visitChildren((child) {
      result ??= _findRenderEditableInTree(child);
    });
    return result;
  }

  bool _isHardLineBreakAt(String text, int index) {
    if (index < 0 || index >= text.length) return false;
    final cu = text.codeUnitAt(index);
    return cu == 0x0A || cu == 0x0D;
  }

  void _correctP11SoftWrapTap(Offset globalPosition) {
    if (s.selectionFixMode != 'flutter_postframe_maxheight') return;
    final value = _textController.value;
    final selection = value.selection;
    if (!selection.isValid || !selection.isCollapsed) return;

    final offset = selection.extentOffset;
    if (offset < 0 || offset > value.text.length) return;
    if (_isHardLineBreakAt(value.text, offset - 1) ||
        _isHardLineBreakAt(value.text, offset)) {
      return;
    }

    final editable = _findRenderEditableInTree(
      _editorFieldKey.currentContext?.findRenderObject(),
    );
    if (editable == null || !editable.attached) return;

    try {
      final upstreamRect = editable.getLocalRectForCaret(
        ui.TextPosition(offset: offset, affinity: ui.TextAffinity.upstream),
      );
      final downstreamRect = editable.getLocalRectForCaret(
        ui.TextPosition(offset: offset, affinity: ui.TextAffinity.downstream),
      );
      if ((upstreamRect.center.dy - downstreamRect.center.dy).abs() < 1.0) {
        return;
      }

      final tapY = editable.globalToLocal(globalPosition).dy;
      final upstreamDistance = (tapY - upstreamRect.center.dy).abs();
      final downstreamDistance = (tapY - downstreamRect.center.dy).abs();

      if (upstreamDistance < downstreamDistance) {
        _textController.value = value.copyWith(
          selection: TextSelection.collapsed(
            offset: offset,
            affinity: ui.TextAffinity.upstream,
          ),
        );
      }
    } catch (_) {}
  }

  final GlobalKey _tailPaintKey = GlobalKey();

  void _nudgeCursor(int delta) {
    final text = _textController.text;
    final sel = _textController.selection;
    final cur = sel.isValid ? sel.extentOffset : text.length;
    final next = (cur + delta).clamp(0, text.length);
    _textController.selection = TextSelection.collapsed(offset: next);
    _editorFocusNode.requestFocus();
  }

  void _selectCurrentWord() {
    final text = _textController.text;
    if (text.isEmpty) return;
    final sel = _textController.selection;
    int pos = sel.isValid ? sel.baseOffset.clamp(0, text.length) : 0;
    if (pos == text.length && pos > 0) pos--;
    bool isSep(int cu) =>
        cu == 0x20 ||
        cu == 0x0A ||
        cu == 0x0D ||
        cu == 0x09 ||
        cu == 0x060C ||
        cu == 0x061B ||
        cu == 0x061F ||
        cu == 0x2E ||
        cu == 0x2C ||
        cu == 0x3A ||
        cu == 0x3B ||
        cu == 0x21;
    if (pos > 0 && isSep(text.codeUnitAt(pos)) && !isSep(text.codeUnitAt(pos - 1))) {
      pos--;
    }
    if (isSep(text.codeUnitAt(pos))) return;
    int start = pos;
    int end = pos + 1;
    while (start > 0 && !isSep(text.codeUnitAt(start - 1))) {
      start--;
    }
    while (end < text.length && !isSep(text.codeUnitAt(end))) {
      end++;
    }
    _textController.selection = TextSelection(baseOffset: start, extentOffset: end);
    _editorFocusNode.requestFocus();
  }

  void _jumpLineEdge({required bool toEnd}) {
    final text = _textController.text;
    if (text.isEmpty) return;
    final sel = _textController.selection;
    int pos = sel.isValid ? sel.baseOffset.clamp(0, text.length) : 0;
    if (toEnd) {
      int end = pos;
      while (end < text.length && text.codeUnitAt(end) != 0x0A) {
        end++;
      }
      _textController.selection = TextSelection.collapsed(offset: end);
    } else {
      int start = pos;
      while (start > 0 && text.codeUnitAt(start - 1) != 0x0A) {
        start--;
      }
      _textController.selection = TextSelection.collapsed(offset: start);
    }
    _editorFocusNode.requestFocus();
  }

  Widget _buildPrecisionAssistBar() {
    Widget chip(String label, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Material(
          color: s.cardColor,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              RuknHaptics.selection();
              onTap();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s.borderColor),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: s.textMainColor,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      decoration: BoxDecoration(
        color: s.bgColor,
        border: Border(top: BorderSide(color: s.borderColor.withOpacity(0.7))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip('→ حرف', () => _nudgeCursor(-1)),
            chip('حرف ←', () => _nudgeCursor(1)),
            chip('تحديد الكلمة', _selectCurrentWord),
            chip('أول السطر', () => _jumpLineEdge(toEnd: false)),
            chip('نهاية السطر', () => _jumpLineEdge(toEnd: true)),
          ],
        ),
      ),
    );
  }

  Widget _buildStandardFlutterField({
    required double fontSize,
    required bool compactLandscape,
    ui.BoxWidthStyle widthStyle = ui.BoxWidthStyle.tight,
    ui.BoxHeightStyle heightStyle = ui.BoxHeightStyle.includeLineSpacingMiddle,
    StrutStyle? strutStyle,
    TextAlign textAlign = TextAlign.right,
    bool autocorrect = true,
    bool enableSuggestions = true,
    TextMagnifierConfiguration? magnifierConfiguration,
    TextSelectionControls? selectionControls,
  }) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _textController.markPointerDown(e.position),
      onPointerMove: (e) => _textController.markPointerMove(e.position),
      onPointerUp: (e) => _textController.markPointerUp(e.position),
      onPointerCancel: (_) => _textController.clearPointer(),
      child: DefaultTextHeightBehavior(
        textHeightBehavior: const TextHeightBehavior(
          applyHeightToFirstAscent: true,
          applyHeightToLastDescent: true,
          leadingDistribution: TextLeadingDistribution.even,
        ),
        child: TextField(
          key: _editorFieldKey,
          controller: _textController,
          focusNode: _editorFocusNode,
          scrollController: _editScrollController,
          expands: true,
          maxLines: null,
          minLines: null,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          textDirection: TextDirection.rtl,
          textAlign: textAlign,
          autocorrect: autocorrect,
          enableSuggestions: enableSuggestions,
          smartDashesType: autocorrect ? SmartDashesType.enabled : SmartDashesType.disabled,
          smartQuotesType: autocorrect ? SmartQuotesType.enabled : SmartQuotesType.disabled,
          enableInteractiveSelection: true,
          selectionControls: selectionControls,
          magnifierConfiguration:
              magnifierConfiguration ?? TextMagnifierConfiguration.disabled,
          selectionHeightStyle: heightStyle,
          selectionWidthStyle: widthStyle,
          strutStyle: strutStyle,
          cursorWidth: 2.0,
          cursorRadius: const Radius.circular(1.5),
          scrollPadding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            compactLandscape ? 28 : 80,
          ),
          style: TextStyle(
            fontFamily: s.fontFamily,
            fontFamilyFallback: s.font.fontFamilyFallback,
            fontSize: fontSize,
            height: 1.70,
            leadingDistribution: TextLeadingDistribution.even,
            color: s.textMainColor,
          ),
          decoration: InputDecoration(
            contentPadding: EdgeInsets.only(
              top: compactLandscape ? 2 : 6,
              bottom: compactLandscape ? 24 : 88,
              left: 14,
              right: 6,
            ),
            isCollapsed: false,
            hintText: 'ابدأ الكتابة في رُكنك الخاص...',
            hintTextDirection: TextDirection.rtl,
            hintStyle: TextStyle(
              fontFamily: s.fontFamily,
              fontFamilyFallback: s.font.fontFamilyFallback,
              fontSize: fontSize,
              color: s.textSubColor.withOpacity(0.55),
            ),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _buildRawEditableMode(double fontSize, {required bool compactLandscape}) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _textController.markPointerDown(e.position),
      onPointerMove: (e) => _textController.markPointerMove(e.position),
      onPointerUp: (e) => _textController.markPointerUp(e.position),
      onPointerCancel: (_) => _textController.clearPointer(),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          return SingleChildScrollView(
            controller: _editScrollController,
            padding: EdgeInsets.only(
              top: compactLandscape ? 2 : 6,
              bottom: compactLandscape ? 24 : 88,
              left: 14,
              right: 6,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => _editorFocusNode.requestFocus(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(120, constraints.maxHeight - 80),
                  minWidth: constraints.maxWidth,
                ),
                child: EditableText(
                  key: _editorFieldKey,
                  controller: _textController,
                  focusNode: _editorFocusNode,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableInteractiveSelection: true,
                  selectionControls: materialTextSelectionControls,
                  selectionColor: s.primaryColor.withOpacity(0.28),
                  selectionHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle,
                  selectionWidthStyle: ui.BoxWidthStyle.tight,
                  cursorColor: s.primaryInkColor,
                  backgroundCursorColor: s.textSubColor.withOpacity(0.3),
                  cursorWidth: 2.0,
                  cursorRadius: const Radius.circular(1.5),
                  magnifierConfiguration: TextMagnifierConfiguration.disabled,
                  textHeightBehavior: const TextHeightBehavior(
                    applyHeightToFirstAscent: true,
                    applyHeightToLastDescent: true,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontFamilyFallback: s.font.fontFamilyFallback,
                    fontSize: fontSize,
                    height: 1.70,
                    leadingDistribution: TextLeadingDistribution.even,
                    color: s.textMainColor,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEditorView(double fontSize, {bool compactLandscape = false}) {
    final mode = s.selectionFixMode;
    _textController.modeId = mode;

    // الوضعان ١ و ٢: حقل أندرويد الأصيل (EditText) معزولان تماماً
    if (mode == 'native_hybrid' || mode == 'native_tlhc') {
      return _RuknNativeAndroidEditor(
        key: ValueKey('native_editor_${mode}_${widget.note.file.path}'),
        controller: _textController,
        variant: mode == 'native_tlhc' ? 'tlhc' : 'hybrid',
        fontFamily: s.fontFamily,
        fontSize: fontSize,
        textColor: s.textMainColor,
        hintColor: s.textSubColor.withOpacity(0.55),
        selectionColor: s.primaryColor.withOpacity(0.32),
        hintText: 'ابدأ الكتابة في رُكنك الخاص...',
      );
    }

    final pad = EdgeInsets.fromLTRB(
      compactLandscape ? 16 : 22,
      compactLandscape ? 4 : 10,
      compactLandscape ? 14 : 18,
      compactLandscape ? 4 : 12,
    );

    switch (mode) {
      case 'flutter_pre_space':
        return Padding(
          padding: pad,
          child: _buildStandardFlutterField(
            fontSize: fontSize,
            compactLandscape: compactLandscape,
          ),
        );

      case 'flutter_dy_geometry':
        return Padding(
          padding: pad,
          child: _buildStandardFlutterField(
            fontSize: fontSize,
            compactLandscape: compactLandscape,
          ),
        );

      case 'flutter_no_composing':
        return Padding(
          padding: pad,
          child: _buildStandardFlutterField(
            fontSize: fontSize,
            compactLandscape: compactLandscape,
            textAlign: TextAlign.start,
            autocorrect: false,
            enableSuggestions: false,
          ),
        );

      case 'flutter_raw_editable':
        return Padding(
          padding: pad,
          child: _buildRawEditableMode(
            fontSize,
            compactLandscape: compactLandscape,
          ),
        );

      case 'flutter_max_strut':
        return Padding(
          padding: pad,
          child: _buildStandardFlutterField(
            fontSize: fontSize,
            compactLandscape: compactLandscape,
            widthStyle: ui.BoxWidthStyle.max,
            heightStyle: ui.BoxHeightStyle.max,
            strutStyle: StrutStyle(
              fontFamily: s.fontFamily,
              fontFamilyFallback: s.font.fontFamilyFallback,
              fontSize: fontSize,
              height: 1.70,
              forceStrutHeight: true,
            ),
          ),
        );

      case 'flutter_tail_overhang':
        return Padding(
          padding: pad,
          child: Stack(
            children: [
              _buildStandardFlutterField(
                fontSize: fontSize,
                compactLandscape: compactLandscape,
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: _tailPaintKey,
                    painter: _RuknTailOverhangPainter(
                      controller: _textController,
                      scrollController: _editScrollController,
                      editorFieldKey: _editorFieldKey,
                      paintKey: _tailPaintKey,
                      fontSize: fontSize,
                      lineHeightFactor: 1.70,
                      selectionColor: s.primaryColor.withOpacity(0.28),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

      case 'flutter_selection_area':
        return Padding(
          padding: pad,
          child: _buildStandardFlutterField(
            fontSize: fontSize,
            compactLandscape: compactLandscape,
            selectionControls: materialTextSelectionControls,
            magnifierConfiguration: TextMagnifier.adaptiveMagnifierConfiguration,
          ),
        );

      case 'flutter_postframe_maxheight':
        return Padding(
          padding: pad,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (e) => _p11Down(e.pointer, e.position),
            onPointerMove: (e) => _p11Move(e.pointer, e.position),
            onPointerUp: (e) => _p11Up(e.pointer, e.position),
            onPointerCancel: (e) => _p11Cancel(e.pointer),
            child: TextField(
              key: _editorFieldKey,
              controller: _textController,
              focusNode: _editorFocusNode,
              scrollController: _editScrollController,
              expands: true,
              maxLines: null,
              minLines: null,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              enableInteractiveSelection: true,
              magnifierConfiguration: TextMagnifierConfiguration.disabled,
              selectionHeightStyle: ui.BoxHeightStyle.max,
              selectionWidthStyle: ui.BoxWidthStyle.tight,
              cursorWidth: 2.0,
              cursorRadius: const Radius.circular(1.5),
              scrollPadding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                compactLandscape ? 28 : 80,
              ),
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontFamilyFallback: s.font.fontFamilyFallback,
                fontSize: fontSize,
                height: 1.70,
                color: s.textMainColor,
              ),
              decoration: InputDecoration(
                contentPadding: EdgeInsets.only(
                  top: compactLandscape ? 2 : 6,
                  bottom: compactLandscape ? 24 : 88,
                  left: 14,
                  right: 6,
                ),
                isCollapsed: false,
                hintText: 'ابدأ الكتابة في رُكنك الخاص...',
                hintTextDirection: TextDirection.rtl,
                hintStyle: TextStyle(
                  fontFamily: s.fontFamily,
                  fontFamilyFallback: s.font.fontFamilyFallback,
                  fontSize: fontSize,
                  color: s.textSubColor.withOpacity(0.55),
                ),
                border: InputBorder.none,
              ),
            ),
          ),
        );

      case 'flutter_precision_assist':
      default:
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: pad,
                child: _buildStandardFlutterField(
                  fontSize: fontSize,
                  compactLandscape: compactLandscape,
                  heightStyle: ui.BoxHeightStyle.strut,
                  strutStyle: StrutStyle(
                    fontFamily: s.fontFamily,
                    fontFamilyFallback: s.font.fontFamilyFallback,
                    fontSize: fontSize,
                    height: 1.70,
                    forceStrutHeight: true,
                  ),
                ),
              ),
            ),
            _buildPrecisionAssistBar(),
          ],
        );
    }
  }

  Widget _buildBottomStatsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4.5),
      decoration: BoxDecoration(
        color: s.cardColor,
        border: Border(top: BorderSide(color: s.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            ValueListenableBuilder<DocumentStats>(
              valueListenable: _statsNotifier,
              builder: (_, stats, __) => Text(
                '${stats.words} كلمة  •  ${stats.characters} حرف  •  ${stats.lines} سطر',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 10.8,
                  fontWeight: FontWeight.w600,
                  color: s.textMainColor.withOpacity(0.82),
                ),
              ),
            ),
            const Spacer(),
            ValueListenableBuilder<bool>(
              valueListenable: _isSavingNotifier,
              builder: (_, isSaving, __) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSaving
                        ? Icons.sync_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 12.5,
                    color: isSaving
                        ? s.accentInkColor
                        : (s.isDarkMode
                            ? const Color(0xFF4ADE80)
                            : const Color(0xFF15803D)),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isSaving ? 'جارٍ الحفظ...' : 'محفوظ تلقائياً',
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 10.8,
                      fontWeight: FontWeight.w600,
                      color: s.textMainColor.withOpacity(0.82),
                    ),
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

class _RuknTailOverhangPainter extends CustomPainter {
  final RuknRtlTextController controller;
  final ScrollController scrollController;
  final GlobalKey editorFieldKey;
  final GlobalKey paintKey;
  final double fontSize;
  final double lineHeightFactor;
  final Color selectionColor;

  _RuknTailOverhangPainter({
    required this.controller,
    required this.scrollController,
    required this.editorFieldKey,
    required this.paintKey,
    required this.fontSize,
    required this.lineHeightFactor,
    required this.selectionColor,
  }) : super(repaint: Listenable.merge([controller, scrollController]));

  RenderEditable? _findRenderEditable() {
    final ctx = editorFieldKey.currentContext;
    if (ctx == null) return null;
    RenderEditable? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderEditable) {
        found = o;
        return;
      }
      o.visitChildren(visit);
    }

    final ro = ctx.findRenderObject();
    if (ro != null) visit(ro);
    return found;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sel = controller.selection;
    if (!sel.isValid || sel.isCollapsed) return;

    final re = _findRenderEditable();
    final me = paintKey.currentContext?.findRenderObject();
    if (re == null || !re.attached || me is! RenderBox || !me.attached) return;

    try {
      final pts = re.getEndpointsForSelection(sel);
      if (pts.length < 2) return;
      final endPt = pts.last;

      final lineH = fontSize * lineHeightFactor;
      final caretH = re.preferredLineHeight;
      final overhang = fontSize * 0.14;
      final p = me.globalToLocal(re.localToGlobal(endPt.point));
      final centerY = p.dy - caretH / 2.0;
      final isRtl = endPt.direction == TextDirection.rtl;

      final rect = isRtl
          ? Rect.fromLTRB(p.dx - overhang, centerY - lineH / 2.0, p.dx, centerY + lineH / 2.0)
          : Rect.fromLTRB(p.dx, centerY - lineH / 2.0, p.dx + overhang, centerY + lineH / 2.0);

      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.drawRect(rect, Paint()..color = selectionColor);
      canvas.restore();
    } catch (_) {}
  }

  @override
  bool shouldRepaint(covariant _RuknTailOverhangPainter oldDelegate) {
    return oldDelegate.fontSize != fontSize ||
        oldDelegate.selectionColor != selectionColor;
  }
}

class _RuknNativeAndroidEditor extends StatefulWidget {
  final RuknRtlTextController controller;
  final String variant;
  final String fontFamily;
  final double fontSize;
  final Color textColor;
  final Color hintColor;
  final Color selectionColor;
  final String hintText;

  const _RuknNativeAndroidEditor({
    super.key,
    required this.controller,
    required this.variant,
    required this.fontFamily,
    required this.fontSize,
    required this.textColor,
    required this.hintColor,
    required this.selectionColor,
    required this.hintText,
  });

  @override
  State<_RuknNativeAndroidEditor> createState() =>
      _RuknNativeAndroidEditorState();
}

class _RuknNativeAndroidEditorState extends State<_RuknNativeAndroidEditor> {
  MethodChannel? _channel;
  bool _syncingFromNative = false;
  String _lastSentText = '';
  int _lastSentBase = -1;
  int _lastSentExtent = -1;

  @override
  void initState() {
    super.initState();
    _lastSentText = widget.controller.text;
    final sel = widget.controller.selection;
    _lastSentBase = sel.isValid ? sel.baseOffset : _lastSentText.length;
    _lastSentExtent = sel.isValid ? sel.extentOffset : _lastSentBase;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _RuknNativeAndroidEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fontFamily != widget.fontFamily ||
        oldWidget.fontSize != widget.fontSize ||
        oldWidget.textColor != widget.textColor ||
        oldWidget.hintColor != widget.hintColor ||
        oldWidget.selectionColor != widget.selectionColor ||
        oldWidget.variant != widget.variant) {
      _pushStyle();
    }
  }

  void _pushStyle() {
    _channel?.invokeMethod('setStyle', _styleMap()).catchError((_) => null);
  }

  Map<String, dynamic> _styleMap() => {
        'variant': widget.variant,
        'fontFamily': widget.fontFamily,
        'fontSize': widget.fontSize,
        'textColor': widget.textColor.value,
        'hintColor': widget.hintColor.value,
        'selectionColor': widget.selectionColor.value,
        'hintText': widget.hintText,
      };

  void _onControllerChanged() {
    if (_syncingFromNative || _channel == null) return;
    final val = widget.controller.value;
    final text = val.text;
    final base = val.selection.isValid ? val.selection.baseOffset : text.length;
    final extent =
        val.selection.isValid ? val.selection.extentOffset : base;
    if (text == _lastSentText &&
        base == _lastSentBase &&
        extent == _lastSentExtent) {
      return;
    }
    _lastSentText = text;
    _lastSentBase = base;
    _lastSentExtent = extent;
    _channel!.invokeMethod('setValue', {
      'text': text,
      'base': base,
      'extent': extent,
    }).catchError((_) => null);
  }

  void _onPlatformViewCreated(int id) {
    final ch = MethodChannel('com.rukn.app/native_editor_$id');
    _channel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return;
      if (call.method == 'onChanged') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final text = (args['text'] as String?) ?? '';
        final base = ((args['base'] as int?) ?? text.length).clamp(0, text.length);
        final extent =
            ((args['extent'] as int?) ?? base).clamp(0, text.length);
        _lastSentText = text;
        _lastSentBase = base;
        _lastSentExtent = extent;
        _syncingFromNative = true;
        try {
          widget.controller.value = TextEditingValue(
            text: text,
            selection: TextSelection(baseOffset: base, extentOffset: extent),
          );
        } finally {
          _syncingFromNative = false;
        }
      } else if (call.method == 'onSelection') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final len = widget.controller.text.length;
        final base = ((args['base'] as int?) ?? len).clamp(0, len);
        final extent = ((args['extent'] as int?) ?? base).clamp(0, len);
        if (base == _lastSentBase && extent == _lastSentExtent) return;
        _lastSentBase = base;
        _lastSentExtent = extent;
        _syncingFromNative = true;
        try {
          widget.controller.selection =
              TextSelection(baseOffset: base, extentOffset: extent);
        } finally {
          _syncingFromNative = false;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.controller.selection;
    final creationParams = <String, dynamic>{
      ..._styleMap(),
      'text': widget.controller.text,
      'base': sel.isValid ? sel.baseOffset : widget.controller.text.length,
      'extent': sel.isValid ? sel.extentOffset : widget.controller.text.length,
    };

    const viewType = 'com.rukn.app/native_editor';
    final recognizers = <Factory<OneSequenceGestureRecognizer>>{
      Factory<EagerGestureRecognizer>(() => EagerGestureRecognizer()),
    };

    if (widget.variant == 'tlhc') {
      return AndroidView(
        viewType: viewType,
        layoutDirection: TextDirection.rtl,
        creationParams: creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _onPlatformViewCreated,
        gestureRecognizers: recognizers,
      );
    }

    return PlatformViewLink(
      viewType: viewType,
      surfaceFactory: (context, controller) {
        return AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: recognizers,
          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
        );
      },
      onCreatePlatformView: (params) {
        return PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: viewType,
          layoutDirection: TextDirection.rtl,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onFocus: () => params.onFocusChanged(true),
        )
          ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
          ..addOnPlatformViewCreatedListener(_onPlatformViewCreated)
          ..create();
      },
    );
  }
}
