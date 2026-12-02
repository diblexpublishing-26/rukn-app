import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kRuknAppVersion = '2.5.1';

class GulfThemeData {
  final int id;
  final String name;
  final String subtitle;
  final Color primary;
  final Color primaryDark;
  final Color accent;
  final Color bgLight;
  final Color cardLight;
  final Color paperLight;
  final Color textMainLight;
  final Color textSubLight;
  final Color borderLight;

  const GulfThemeData({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.primary,
    required this.primaryDark,
    required this.accent,
    required this.bgLight,
    required this.cardLight,
    required this.paperLight,
    required this.textMainLight,
    required this.textSubLight,
    required this.borderLight,
  });

  // ألوان الوضع الليلي: لمسة لونية هادئة 6-7% من هوية كل ثيم فوق الفحمي العميق لحفظ الهوية وراحة العين
  Color bg(bool isDark) => isDark
      ? Color.lerp(const Color(0xFF13161B), primary, 0.06)!
      : bgLight;
  Color card(bool isDark) => isDark
      ? Color.lerp(const Color(0xFF1B1F27), primary, 0.07)!
      : cardLight;
  Color paper(bool isDark) => isDark
      ? Color.lerp(const Color(0xFF171B22), primary, 0.06)!
      : paperLight;
  Color textMain(bool isDark) => isDark ? const Color(0xFFE2DDD2) : textMainLight;
  Color textSub(bool isDark) => isDark ? const Color(0xFFACA699) : textSubLight;

  // يفتّح اللون ضمن نفس الدرجة اللونية حتى يبلغ تبايناً كافياً على بطاقة الوضع الليلي دون تشبّع مزعج للعين.
  Color _liftOnDark(Color c, double minRatio, {double maxSat = 0.65}) {
    final backL = card(true).computeLuminance();
    double ratio(Color x) => (x.computeLuminance() + 0.05) / (backL + 0.05);
    final hsl0 = HSLColor.fromColor(c);
    final hsl = hsl0.saturation > maxSat ? hsl0.withSaturation(maxSat) : hsl0;
    var light = hsl.lightness;
    var out = hsl.toColor();
    while (ratio(out) < minRatio && light < 0.90) {
      light += 0.01;
      out = hsl.withLightness(light).toColor();
    }
    return out;
  }

  // لون التمييز المقروء للنصوص والأيقونات على الخلفيات الفاتحة والداكنة
  Color accentInk(bool isDark, {double minRatio = 3.5}) {
    if (isDark) return _liftOnDark(accent, 6.2, maxSat: 0.72);
    final backL = bgLight.computeLuminance();
    double ratio(Color c) {
      final l = c.computeLuminance();
      final hi = l > backL ? l : backL;
      final lo = l > backL ? backL : l;
      return (hi + 0.05) / (lo + 0.05);
    }
    final hsl = HSLColor.fromColor(accent);
    var light = hsl.lightness;
    var out = accent;
    while (ratio(out) < minRatio && light > 0.05) {
      light -= 0.01;
      out = hsl.withLightness(light).toColor();
    }
    return out;
  }

  // لون الحبر الأساسي: يحفظ هوية اللون الرئيسي في الوضع الليلي (أخضر/أزرق/عنابي/نحاسي...) بدل تحويله لرمادي باهت
  Color primaryInk(bool isDark, {double minRatio = 5.0}) {
    if (!isDark) return primary;
    final hsl = HSLColor.fromColor(primary);
    if (hsl.saturation < 0.12) {
      // للثيمات الكربونية المحايدة (مثل الإماراتي) نبرز البلاتيني اللؤلؤي
      return _liftOnDark(accent, 6.2, maxSat: 0.25);
    }
    return _liftOnDark(primary, minRatio, maxSat: 0.58);
  }

  Color border(bool isDark) =>
      isDark ? accent.withOpacity(0.26) : borderLight;
}

class RuknFontOption {
  final String id;
  final String name;
  final String family;
  final String category;
  final List<String> fontFamilyFallback;

  const RuknFontOption({
    required this.id,
    required this.name,
    required this.family,
    required this.category,
    this.fontFamilyFallback = const [],
  });
}

class RuknSelectionModeOption {
  final String id;
  final String name;
  final String subtitle;

  const RuknSelectionModeOption({
    required this.id,
    required this.name,
    required this.subtitle,
  });
}

class EditorToolDefinition {
  final String id;
  final String label;
  final IconData icon;
  final bool defaultVisible;

  const EditorToolDefinition({
    required this.id,
    required this.label,
    required this.icon,
    this.defaultVisible = true,
  });
}

class GulfThemes {
  // نسخة الاختبار الخفيفة: ثيم واحد فقط (الليلي الماسي) لتقليل حجم البناء
  static const List<GulfThemeData> allThemes = [
    // 0: الليلي الماسي
    GulfThemeData(
      id: 0,
      name: 'الليلي الماسي',
      subtitle: 'نيلي ملكي عميق مع بريق الألماس والذهب',
      primary: Color(0xFF172B4D),
      primaryDark: Color(0xFF0A162B),
      accent: Color(0xFFE5BE5C),
      bgLight: Color(0xFFE7ECF3),
      cardLight: Color(0xFFF6F8FB),
      paperLight: Color(0xFFFAFBFE),
      textMainLight: Color(0xFF141F33),
      textSubLight: Color(0xFF455269),
      borderLight: Color(0xFFCCD5E3),
    ),
  ];

  // نسخة الاختبار الخفيفة: 5 خطوط فقط (تجوال الافتراضي + 4 خطوط تجريبية)
  static const List<RuknFontOption> allFonts = [
    RuknFontOption(
      id: 'Tajawal',
      name: 'خط تجوال (الافتراضي)',
      family: 'Tajawal',
      category: 'افتراضي',
    ),
    RuknFontOption(
      id: 'SegoeUI',
      name: 'Segoe UI (تجريبي)',
      family: 'SegoeUICompat',
      category: 'تجريبي',
      fontFamilyFallback: ['Segoe UI', 'sans-serif'],
    ),
    RuknFontOption(
      id: 'Arial',
      name: 'Arial (تجريبي)',
      family: 'ArialCompat',
      category: 'تجريبي',
      fontFamilyFallback: ['Arial', 'sans-serif'],
    ),
    RuknFontOption(
      id: 'DroidArabicNaskh',
      name: 'Droid Arabic Naskh (تجريبي)',
      family: 'DroidArabicNaskh',
      category: 'تجريبي',
    ),
    RuknFontOption(
      id: 'DroidArabicKufi',
      name: 'Droid Arabic Kufi (تجريبي)',
      family: 'DroidArabicKufi',
      category: 'تجريبي',
    ),
  ];

  // ١١ وضعاً منفصلاً لاختبار حل مشكلة التحديد وقفز المؤشر العربي
  static const List<RuknSelectionModeOption> allSelectionModes = [
    RuknSelectionModeOption(
      id: 'native_hybrid',
      name: '١. أندرويد الأصيل (مثل TextPad)',
      subtitle: 'حقل EditText الأصيل بتركيب هجين + مقابض وشريط نظام أندرويد',
    ),
    RuknSelectionModeOption(
      id: 'native_tlhc',
      name: '٢. أندرويد الأصيل الخفيف',
      subtitle: 'EditText سريع + إزالة حشوة الخط والتفاف بسيط',
    ),
    RuknSelectionModeOption(
      id: 'flutter_pre_space',
      name: '٣. فلاتر: التثبيت قبل المسافة',
      subtitle: 'يسحب المؤشر قبل مسافة السطر مع قفل ١٦٠ms ضد رجوع الكيبورد',
    ),
    RuknSelectionModeOption(
      id: 'flutter_dy_geometry',
      name: '٤. فلاتر: حساب السطر الهندسي',
      subtitle: 'يقيس موضع النقر dy ويرجع المؤشر لنهاية السطر المنقور فعلياً',
    ),
    RuknSelectionModeOption(
      id: 'flutter_no_composing',
      name: '٥. فلاتر: تعطيل توقعات الكيبورد',
      subtitle: 'يلغي التصحيح والتوقعات وComposing مع محاذاة TextAlign.start',
    ),
    RuknSelectionModeOption(
      id: 'flutter_raw_editable',
      name: '٦. فلاتر: محرك EditableText المباشر',
      subtitle: 'يتجاوز TextField وInputDecorator وحشوة expands نهائياً',
    ),
    RuknSelectionModeOption(
      id: 'flutter_max_strut',
      name: '٧. فلاتر: التظليل الكامل + Strut',
      subtitle: 'BoxWidthStyle.max + forceStrutHeight لمنع قص ذيل الحرف',
    ),
    RuknSelectionModeOption(
      id: 'flutter_tail_overhang',
      name: '٨. فلاتر: مدّ ذيل التظليل + upstream',
      subtitle: 'امتداد بصري 0.14em لذيل الحروف مع حماية upstream من الكيبورد',
    ),
    RuknSelectionModeOption(
      id: 'flutter_selection_area',
      name: '٩. فلاتر: طبقة SelectionArea + مكبّر النظام',
      subtitle: 'محرك SelectionArea للقراءة ومقبض ومكبّر النظام في التحرير',
    ),
    RuknSelectionModeOption(
      id: 'flutter_precision_assist',
      name: '١٠. فلاتر: التحديد المرن + أزرار المؤشر',
      subtitle: 'تصحيح هندسي مع شريط تحريك دقيق للحرف والكلمة ونهاية السطر',
    ),
    RuknSelectionModeOption(
      id: 'flutter_postframe_maxheight',
      name: '١١. فلاتر: تصحيح بعد الإطار + MaxHeight',
      subtitle: 'AddPostFrameCallback بعتبة kTouchSlop + BoxHeightStyle.max وTight + قراءة بلا تعارض',
    ),
  ];

  static const List<EditorToolDefinition> allEditorTools = [
    EditorToolDefinition(id: 'undo', label: 'تراجع', icon: Icons.undo_rounded),
    EditorToolDefinition(id: 'redo', label: 'إعادة', icon: Icons.redo_rounded),
    EditorToolDefinition(id: 'copy', label: 'نسخ', icon: Icons.copy_rounded),
    EditorToolDefinition(id: 'paste', label: 'لصق', icon: Icons.content_paste_rounded),
    EditorToolDefinition(id: 'select_all', label: 'تحديد الكل', icon: Icons.select_all_rounded),
    EditorToolDefinition(id: 'smart_calc', label: 'جمع الأرقام', icon: Icons.functions_rounded),
    EditorToolDefinition(id: 'auto_format', label: 'تنسيق تلقائي', icon: Icons.auto_fix_high_rounded),
    EditorToolDefinition(id: 'signature', label: 'التوقيع', icon: Icons.draw_rounded),
    EditorToolDefinition(id: 'num_convert', label: 'أرقام عربية / إنجليزية', icon: Icons.pin_rounded),
    EditorToolDefinition(id: 'checklist', label: 'مربع مهمة', icon: Icons.check_box_outlined),
    EditorToolDefinition(id: 'cut', label: 'قص', icon: Icons.content_cut_rounded),
    EditorToolDefinition(id: 'select_up', label: 'تحديد للأعلى', icon: Icons.vertical_align_top_rounded),
    EditorToolDefinition(id: 'select_down', label: 'تحديد للأسفل', icon: Icons.vertical_align_bottom_rounded),
    EditorToolDefinition(id: 'datetime', label: 'التاريخ والوقت', icon: Icons.calendar_month_rounded),
    EditorToolDefinition(id: 'find_replace', label: 'بحث واستبدال', icon: Icons.find_replace_rounded),
    EditorToolDefinition(id: 'tts_listen', label: 'استمع إلى النص', icon: Icons.volume_up_rounded),
    EditorToolDefinition(id: 'numbered_list', label: 'تعداد رقمي', icon: Icons.format_list_numbered_rtl_rounded),
    EditorToolDefinition(id: 'bullet_list', label: 'تعداد نقطي', icon: Icons.format_list_bulleted_rounded),
    EditorToolDefinition(id: 'divider', label: 'فاصل سطري', icon: Icons.horizontal_rule_rounded),
    EditorToolDefinition(id: 'search', label: 'بحث داخل الملف', icon: Icons.search_rounded),
    EditorToolDefinition(id: 'share_card', label: 'بطاقة اقتباس', icon: Icons.auto_awesome_outlined),
    EditorToolDefinition(id: 'clear_all', label: 'تفريغ النص', icon: Icons.delete_sweep_outlined),
  ];

  /// الأدوات الظاهرة افتراضياً في شريط التحرير؛ البقية تُضاف من التخصيص.
  static const Set<String> defaultVisibleToolIds = {
    'undo',
    'redo',
    'copy',
    'paste',
    'select_all',
    'smart_calc',
    'auto_format',
    'signature',
  };

  static Set<String> get defaultHiddenToolIds => allEditorTools
      .map((e) => e.id)
      .where((id) => !defaultVisibleToolIds.contains(id))
      .toSet();

  static const List<String> defaultUserCategories = [
    'عمل والتزامات',
    'شعر وخواطر',
    'مقاضي ومهام',
    'خاص',
  ];
}

class AppSettingsController extends ChangeNotifier {
  int _themeIndex = 0;
  bool _isDarkMode = false;
  String _fontFamily = 'Tajawal';
  String _selectionFixMode = 'native_hybrid';
  double _baseFontSize = 18.0;
  double _uiScale = 1.0;

  String _userName = '';
  String _headerSubtitle = 'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار';
  String _signatureText = '';

  bool _showHijriDateInHeader = true;
  bool _keepScreenOn = true;
  bool _toolbarShowIconsOnly = false;
  bool _isSimpleUi = true;


  List<String> _toolbarOrder =
      GulfThemes.allEditorTools.map((e) => e.id).toList();
  Set<String> _hiddenTools = GulfThemes.defaultHiddenToolIds;
  List<String> _customCategories = List<String>.from(GulfThemes.defaultUserCategories);

  int get themeIndex => _themeIndex;
  bool get isDarkMode => _isDarkMode;
  String get fontFamily => _fontFamily;
  String get selectionFixMode => _selectionFixMode;
  double get baseFontSize => _baseFontSize;
  double get uiScale => _uiScale;

  /// معايرة الحجم البصري: كل الخطوط المعتمدة الآن بحجم بصري متقارب، فلا حاجة لمعامل خاص.
  double get fontOpticalScale => 1.0;

  /// مجموع تكبير نصوص الواجهة (تكبير المستخدم × معايرة الخط).
  double get uiTextScale => _uiScale * fontOpticalScale;

  // Fixed prefix "رُكن" only as requested
  String get titlePrefix => 'رُكن';
  String get userName => _userName;
  String get headerSubtitle => _headerSubtitle;
  String get signatureText => _signatureText;

  bool get showHijriDateInHeader => _showHijriDateInHeader;
  bool get keepScreenOn => _keepScreenOn;
  bool get toolbarShowIconsOnly => _toolbarShowIconsOnly;
  bool get isSimpleUi => _isSimpleUi;


  List<String> get customCategories => List.unmodifiable(_customCategories);

  GulfThemeData get theme =>
      GulfThemes.allThemes[_themeIndex.clamp(0, GulfThemes.allThemes.length - 1)];

  RuknSelectionModeOption get selectionModeOption =>
      GulfThemes.allSelectionModes.firstWhere(
        (m) => m.id == _selectionFixMode,
        orElse: () => GulfThemes.allSelectionModes.first,
      );

  RuknFontOption get font => GulfThemes.allFonts.firstWhere(
        (f) => f.family == _fontFamily,
        orElse: () => GulfThemes.allFonts.first,
      );

  Color get bgColor => theme.bg(_isDarkMode);
  Color get cardColor => theme.card(_isDarkMode);
  Color get paperColor => theme.paper(_isDarkMode);
  Color get textMainColor => theme.textMain(_isDarkMode);
  Color get textSubColor => theme.textSub(_isDarkMode);
  Color get borderColor => theme.border(_isDarkMode);
  Color get primaryColor => theme.primary;
  Color get primaryInkColor => theme.primaryInk(_isDarkMode);
  Color get primaryDarkColor => theme.primaryDark;
  Color get accentColor => theme.accent;
  // أيقونات ذهبية على سطح فاتح (3.5:1) ونصوص ذهبية على سطح فاتح (4.5:1)
  Color get accentInkColor => theme.accentInk(_isDarkMode);
  Color get accentInkTextColor => theme.accentInk(_isDarkMode, minRatio: 4.5);

  String get fullHeaderTitle {
    final cleanName = _userName.trim();
    if (cleanName.isEmpty) {
      return 'رُكن خاص';
    }
    if (cleanName.startsWith('رُكن') || cleanName.startsWith('ركن')) {
      return cleanName;
    }
    return 'رُكن $cleanName';
  }

  List<EditorToolDefinition> get orderedAllTools {
    final map = {for (final t in GulfThemes.allEditorTools) t.id: t};
    final result = <EditorToolDefinition>[];
    for (final id in _toolbarOrder) {
      if (map.containsKey(id)) {
        result.add(map.remove(id)!);
      }
    }
    result.addAll(map.values);
    return result;
  }

  List<EditorToolDefinition> get visibleEditorTools {
    return orderedAllTools.where((t) => !_hiddenTools.contains(t.id)).toList();
  }

  bool isToolVisible(String id) => !_hiddenTools.contains(id);

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _themeIndex = (prefs.getInt('rukn_theme_index') ?? 0).clamp(0, GulfThemes.allThemes.length - 1);
    _isDarkMode = prefs.getBool('rukn_dark_mode') ?? false;
    _fontFamily = prefs.getString('rukn_font_family') ?? 'Tajawal';
    // خط لطيف (Lateef) أُزيل: من كان يختاره ينتقل إلى الخط البديل المعتمد دون فقد أي إعداد آخر.
    if (_fontFamily == 'Lateef') {
      _fontFamily = 'PlaypenSansArabic';
      await prefs.setString('rukn_font_family', _fontFamily);
    }
    if (!GulfThemes.allFonts.any((f) => f.family == _fontFamily)) {
      _fontFamily = 'Tajawal';
    }
    _selectionFixMode =
        prefs.getString('rukn_selection_fix_mode') ?? 'native_hybrid';
    if (!GulfThemes.allSelectionModes.any((m) => m.id == _selectionFixMode)) {
      _selectionFixMode = 'native_hybrid';
    }
    _baseFontSize = prefs.getDouble('rukn_base_font_size') ?? 18.0;
    _uiScale = (prefs.getDouble('rukn_ui_scale') ?? 1.0).clamp(0.85, 1.35);

    _userName = prefs.getString('rukn_user_name') ?? '';
    _headerSubtitle = prefs.getString('rukn_header_subtitle') ??
        'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار';
    _signatureText = prefs.getString('rukn_signature_text') ?? '';

    _showHijriDateInHeader = prefs.getBool('rukn_show_hijri') ?? true;
    _keepScreenOn = prefs.getBool('rukn_keep_screen_on') ?? true;
    _toolbarShowIconsOnly = prefs.getBool('rukn_toolbar_icons_only') ?? false;
    _isSimpleUi = prefs.getBool('rukn_simple_ui_mode') ?? true;


    final savedOrder = prefs.getStringList('rukn_toolbar_order');
    if (savedOrder != null && savedOrder.isNotEmpty) {
      _toolbarOrder = savedOrder;
    }

    final savedHidden = prefs.getStringList('rukn_hidden_tools');
    if (savedHidden != null) {
      _hiddenTools = savedHidden.toSet();
    }
    // أداة جديدة لم تكن موجودة وقت حفظ تخصيص المستخدم: تبقى مخفية حتى يضيفها بنفسه
    if (savedOrder != null && savedOrder.isNotEmpty) {
      for (final id in GulfThemes.defaultHiddenToolIds) {
        if (!savedOrder.contains(id)) _hiddenTools.add(id);
      }
    }

    final savedCatsJson = prefs.getString('rukn_custom_categories_v2');
    if (savedCatsJson != null && savedCatsJson.isNotEmpty) {
      try {
        final decoded = (jsonDecode(savedCatsJson) as List).cast<String>();
        if (decoded.isNotEmpty) {
          _customCategories = decoded;
        }
      } catch (_) {}
    }

    notifyListeners();
  }

  Future<void> setThemeIndex(int index) async {
    _themeIndex = index.clamp(0, GulfThemes.allThemes.length - 1);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('rukn_theme_index', _themeIndex);
  }

  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rukn_dark_mode', _isDarkMode);
  }

  Future<void> setSelectionFixMode(String modeId) async {
    _selectionFixMode = modeId;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_selection_fix_mode', _selectionFixMode);
  }

  Future<void> setFontFamily(String family) async {
    _fontFamily = family;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_font_family', _fontFamily);
  }

  Future<void> setBaseFontSize(double size) async {
    _baseFontSize = size.clamp(12.0, 34.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('rukn_base_font_size', _baseFontSize);
  }

  Future<void> setUiScale(double value) async {
    _uiScale = value.clamp(0.85, 1.35);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('rukn_ui_scale', _uiScale);
  }


  Future<void> setUserName(String value) async {
    _userName = value.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_user_name', _userName);
  }

  Future<void> setHeaderSubtitle(String value) async {
    _headerSubtitle = value.trim().isEmpty
        ? 'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار'
        : value.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_header_subtitle', _headerSubtitle);
  }

  Future<void> setSignatureText(String value) async {
    _signatureText = value.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_signature_text', _signatureText);
  }

  Future<void> updatePersonalIdentity({
    String? prefix,
    required String userName,
    required String subtitle,
    required String signature,
  }) async {
    _userName = userName.trim();
    _headerSubtitle = subtitle.trim().isEmpty
        ? 'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار'
        : subtitle.trim();
    _signatureText = signature.trim();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('rukn_user_name', _userName);
    await prefs.setString('rukn_header_subtitle', _headerSubtitle);
    await prefs.setString('rukn_signature_text', _signatureText);
  }

  Future<void> setShowHijriDateInHeader(bool value) async {
    _showHijriDateInHeader = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rukn_show_hijri', _showHijriDateInHeader);
  }

  Future<void> setKeepScreenOn(bool value) async {
    _keepScreenOn = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rukn_keep_screen_on', _keepScreenOn);
  }

  Future<void> setToolbarShowIconsOnly(bool value) async {
    _toolbarShowIconsOnly = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rukn_toolbar_icons_only', _toolbarShowIconsOnly);
  }

  Future<void> setSimpleUi(bool value) async {
    _isSimpleUi = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rukn_simple_ui_mode', _isSimpleUi);
  }


  Future<void> saveToolbarCustomization({
    required List<String> orderedIds,
    required Set<String> hiddenIds,
  }) async {
    _toolbarOrder = List<String>.from(orderedIds);
    _hiddenTools = Set<String>.from(hiddenIds);
    if (_hiddenTools.length >= GulfThemes.allEditorTools.length) {
      _hiddenTools.remove(_toolbarOrder.first);
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('rukn_toolbar_order', _toolbarOrder);
    await prefs.setStringList('rukn_hidden_tools', _hiddenTools.toList());
  }

  Future<void> resetToolbarToDefault() async {
    _toolbarOrder = GulfThemes.allEditorTools.map((e) => e.id).toList();
    _hiddenTools = GulfThemes.defaultHiddenToolIds;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('rukn_toolbar_order');
    await prefs.remove('rukn_hidden_tools');
  }

  Future<void> addCustomCategory(String name) async {
    final clean = name.trim();
    if (clean.isEmpty ||
        clean == 'الكل' ||
        clean == 'المثبتة' ||
        _customCategories.contains(clean)) {
      return;
    }
    _customCategories.add(clean);
    notifyListeners();
    await _persistCategories();
  }

  Future<void> renameCustomCategory(String oldName, String newName) async {
    final cleanNew = newName.trim();
    if (cleanNew.isEmpty || cleanNew == 'الكل' || cleanNew == 'المثبتة') return;
    final idx = _customCategories.indexOf(oldName);
    if (idx != -1 && !_customCategories.contains(cleanNew)) {
      _customCategories[idx] = cleanNew;
      notifyListeners();
      await _persistCategories();
    }
  }

  Future<void> reorderCustomCategory(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _customCategories.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    newIndex = newIndex.clamp(0, _customCategories.length - 1);
    if (newIndex == oldIndex) return;
    final item = _customCategories.removeAt(oldIndex);
    _customCategories.insert(newIndex, item);
    notifyListeners();
    await _persistCategories();
  }

  Future<void> deleteCustomCategory(String name) async {
    _customCategories.remove(name);
    notifyListeners();
    await _persistCategories();
  }

  Future<void> resetCategoriesToDefault() async {
    _customCategories = List<String>.from(GulfThemes.defaultUserCategories);
    notifyListeners();
    await _persistCategories();
  }

  Future<void> _persistCategories() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'rukn_custom_categories_v2',
      jsonEncode(_customCategories),
    );
  }
}
