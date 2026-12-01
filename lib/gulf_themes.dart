import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  // ألوان الوضع الليلي: رمادي فحمي دافئ (بدل الكحلي الحاد) ونص عاجي هادئ (بدل الأبيض)
  Color bg(bool isDark) => isDark ? const Color(0xFF15181E) : bgLight;
  Color card(bool isDark) => isDark ? const Color(0xFF1D2128) : cardLight;
  Color paper(bool isDark) => isDark ? const Color(0xFF191D24) : paperLight;
  Color textMain(bool isDark) => isDark ? const Color(0xFFDDD8CB) : textMainLight;
  Color textSub(bool isDark) => isDark ? const Color(0xFFA59F93) : textSubLight;

  // يفتّح اللون ضمن نفس الدرجة اللونية حتى يبلغ تبايناً كافياً على بطاقة الوضع الليلي.
  static Color _liftOnDark(Color c, double minRatio) {
    const backL = 0.0138; // لمعان البطاقة الداكنة 1D2128 تقريباً
    double ratio(Color x) => (x.computeLuminance() + 0.05) / (backL + 0.05);
    final hsl = HSLColor.fromColor(c);
    var light = hsl.lightness;
    var out = c;
    while (ratio(out) < minRatio && light < 0.9) {
      light += 0.01;
      out = hsl.withLightness(light).toColor();
    }
    return out;
  }
  // ذهبي "للحبر": يُستعمل فقط للأيقونات والنصوص الذهبية الموضوعة على أسطح فاتحة.
  // في الفاتح يُغمَّق تلقائياً حتى يبلغ تبايناً 3.5:1 مع الخلفية، وفي الليلي يبقى كما هو.
  // الذهبي الأصلي (accent) يبقى للترويسات المتدرجة والحدود والزخارف لحفظ الهوية.
  Color accentInk(bool isDark, {double minRatio = 3.5}) {
    if (isDark) return _liftOnDark(accent, 6.5);
    final back = bgLight;
    final backL = back.computeLuminance();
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
  // لون "الحبر" للأخضر/العنابي/الكحلي الأساسي حين يُستعمل نصاً أو أيقونة أو شريطاً:
  // في الفاتح يبقى كما هو، وفي الليلي يُفتَّح مع بقاء نفس الدرجة اللونية حتى يبلغ تبايناً كافياً.
  Color primaryInk(bool isDark, {double minRatio = 4.5}) {
    if (!isDark) return primary;
    // في الليلي: لون التمييز الخاص بالثيم نفسه (ذهبي/عنبري...) فهو الذي يتناغم مع المفاتيح والحدود.
    if (accent.computeLuminance() > 0.2) return _liftOnDark(accent, 6.5);
    final back = const Color(0xFF1D2128);
    final backL = back.computeLuminance();
    double ratio(Color c) {
      final l = c.computeLuminance();
      final hi = l > backL ? l : backL;
      final lo = l > backL ? backL : l;
      return (hi + 0.05) / (lo + 0.05);
    }
    final hsl = HSLColor.fromColor(primary);
    var light = hsl.lightness;
    var out = primary;
    while (ratio(out) < minRatio && light < 0.92) {
      light += 0.01;
      out = hsl.withLightness(light).toColor();
    }
    return out;
  }
  Color border(bool isDark) =>
      isDark ? accent.withOpacity(0.28) : borderLight;
}

class RuknFontOption {
  final String id;
  final String name;
  final String family;
  final String category;

  const RuknFontOption({
    required this.id,
    required this.name,
    required this.family,
    required this.category,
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
  static const List<GulfThemeData> allThemes = [
    // 0: السعودي الملكي (معتمد وممتاز)
    GulfThemeData(
      id: 0,
      name: 'السعودي الملكي',
      subtitle: 'أخضر سلمان الفاخر مع الذهب الملكي',
      primary: Color(0xFF0F5132),
      primaryDark: Color(0xFF072B1A),
      accent: Color(0xFFD4AF37),
      bgLight: Color(0xFFEEEBE0),
      cardLight: Color(0xFFF6F3EA),
      paperLight: Color(0xFFF8F5EC),
      textMainLight: Color(0xFF1E2A22),
      textSubLight: Color(0xFF56655A),
      borderLight: Color(0xFFD5D0BC),
    ),
    // 1: العنابي القطري (معتمد وممتاز)
    GulfThemeData(
      id: 1,
      name: 'العنابي القطري',
      subtitle: 'عنابي الأدعم الفخم مع اللمسة الذهبية',
      primary: Color(0xFF7A122E),
      primaryDark: Color(0xFF4A081A),
      accent: Color(0xFFD4AF37),
      bgLight: Color(0xFFEFE7E7),
      cardLight: Color(0xFFF7F1F1),
      paperLight: Color(0xFFF9F4F3),
      textMainLight: Color(0xFF2E1C21),
      textSubLight: Color(0xFF6A5057),
      borderLight: Color(0xFFDCCBCE),
    ),
    // 2: الإماراتي الفاخر (أسود كربوني وتيتانيوم وذهب إماراتي وأبيض لؤلؤي)
    GulfThemeData(
      id: 2,
      name: 'الإماراتي الفاخر',
      subtitle: 'كربون وتيتانيوم ملكي مع الذهب والأبيض اللؤلؤي',
      primary: Color(0xFF23272F),
      primaryDark: Color(0xFF111318),
      accent: Color(0xFFCDD2DA),
      bgLight: Color(0xFFE9EAEC),
      cardLight: Color(0xFFF2F3F5),
      paperLight: Color(0xFFF5F5F6),
      textMainLight: Color(0xFF1E2126),
      textSubLight: Color(0xFF565C66),
      borderLight: Color(0xFFD0D4DA),
    ),
    // 3: الأزرق الكويتي (أزرق خليجي حيوي ومشرق)
    GulfThemeData(
      id: 3,
      name: 'الأزرق الكويتي',
      subtitle: 'أزرق الخليج الحيوي المشرق مع لمسة ذهبية',
      primary: Color(0xFF24527A),
      primaryDark: Color(0xFF14304D),
      accent: Color(0xFFC3CCD8),
      bgLight: Color(0xFFE9EDF1),
      cardLight: Color(0xFFF1F5F9),
      paperLight: Color(0xFFF4F7FA),
      textMainLight: Color(0xFF1C2B3A),
      textSubLight: Color(0xFF4A6076),
      borderLight: Color(0xFFCBD8E5),
    ),
    // 4: العُماني السلطاني (أحمر وفضة بهوية راية السلطنة)
    GulfThemeData(
      id: 4,
      name: 'العُماني السلطاني',
      subtitle: 'أحمر راية السلطنة مع فضة هادئة',
      primary: Color(0xFFB3262E),
      primaryDark: Color(0xFF7A1519),
      accent: Color(0xFFC8CCD3),
      bgLight: Color(0xFFF3F1EF),
      cardLight: Color(0xFFFBFAF9),
      paperLight: Color(0xFFFDFCFB),
      textMainLight: Color(0xFF2A1517),
      textSubLight: Color(0xFF664E50),
      borderLight: Color(0xFFE0D6D4),
    ),
    // 5: البحريني اللؤلؤي (أحمرياقوتي مشرق مع بياض اللؤلؤ البحريني)
    GulfThemeData(
      id: 5,
      name: 'البحريني اللؤلؤي',
      subtitle: 'أحمر ياقوتي حيوي مع إشراقة اللؤلؤ والذهب',
      primary: Color(0xFF8C2D3F),
      primaryDark: Color(0xFF5A1826),
      accent: Color(0xFFE9DFC8),
      bgLight: Color(0xFFF3EEE8),
      cardLight: Color(0xFFF9F1F1),
      paperLight: Color(0xFFFBF5F4),
      textMainLight: Color(0xFF2E1519),
      textSubLight: Color(0xFF704850),
      borderLight: Color(0xFFE2CDD0),
    ),
    // 6: رمل وقهوة (كان: الصحراوي النجدي)
    GulfThemeData(
      id: 6,
      name: 'رمل وقهوة',
      subtitle: 'رمال دافئة وقهوة عربية داكنة بلمسة ذهبية',
      primary: Color(0xFF5C4033),
      primaryDark: Color(0xFF3B2A21),
      accent: Color(0xFFB8923A),
      bgLight: Color(0xFFF1E9DA),
      cardLight: Color(0xFFF8F2E5),
      paperLight: Color(0xFFFAF5EA),
      textMainLight: Color(0xFF2A1D14),
      textSubLight: Color(0xFF6B5645),
      borderLight: Color(0xFFDCCFB9),
    ),
    // 7: الليلي الماسي
    GulfThemeData(
      id: 7,
      name: 'الليلي الماسي',
      subtitle: 'كحلي ملكي عميق مع بريق الألماس والذهب',
      primary: Color(0xFF1E293B),
      primaryDark: Color(0xFF0B132B),
      accent: Color(0xFFE2B857),
      bgLight: Color(0xFFE9ECF1),
      cardLight: Color(0xFFF2F4F7),
      paperLight: Color(0xFFF5F6F9),
      textMainLight: Color(0xFF172033),
      textSubLight: Color(0xFF4A5568),
      borderLight: Color(0xFFD0D7E2),
    ),
    // 8: لافندر أميري
    GulfThemeData(
      id: 8,
      name: 'لافندر أميري',
      subtitle: 'لافندر رمادي هادئ مع فضة لافندرية',
      primary: Color(0xFF6E5F9E),
      primaryDark: Color(0xFF463C70),
      accent: Color(0xFFC9C3DA),
      bgLight: Color(0xFFF1EEF5),
      cardLight: Color(0xFFF8F6FB),
      paperLight: Color(0xFFFAF9FD),
      textMainLight: Color(0xFF241E33),
      textSubLight: Color(0xFF5D5672),
      borderLight: Color(0xFFDDD8E8),
    ),
    // 9: حرير فيروزي
    GulfThemeData(
      id: 9,
      name: 'حرير فيروزي',
      subtitle: 'فيروزي ناعم كالحرير مع لمسة شمبانيا',
      primary: Color(0xFF197A7D),
      primaryDark: Color(0xFF0F5557),
      accent: Color(0xFFD9CBAE),
      bgLight: Color(0xFFEAF3F2),
      cardLight: Color(0xFFF4F9F8),
      paperLight: Color(0xFFF7FBFA),
      textMainLight: Color(0xFF12302F),
      textSubLight: Color(0xFF466564),
      borderLight: Color(0xFFCFE1DF),
    ),
    // 10: مخملي أرجواني
    GulfThemeData(
      id: 10,
      name: 'مخملي أرجواني',
      subtitle: 'أرجواني مخملي عميق مع وردي مغبر',
      primary: Color(0xFF7A3B69),
      primaryDark: Color(0xFF4D2142),
      accent: Color(0xFFD9BCCB),
      bgLight: Color(0xFFF3ECF1),
      cardLight: Color(0xFFFAF5F8),
      paperLight: Color(0xFFFCF9FB),
      textMainLight: Color(0xFF301827),
      textSubLight: Color(0xFF6C4F63),
      borderLight: Color(0xFFE4D3DE),
    ),
    // 11: عقيق يماني
    GulfThemeData(
      id: 11,
      name: 'عقيق يماني',
      subtitle: 'أحمر عقيقي داكن على عاج هادئ مع فضة',
      primary: Color(0xFF4F1D1B),
      primaryDark: Color(0xFF2E0F0E),
      accent: Color(0xFFC7C4C2),
      bgLight: Color(0xFFF4F1EC),
      cardLight: Color(0xFFFBF9F5),
      paperLight: Color(0xFFFDFBF8),
      textMainLight: Color(0xFF231615),
      textSubLight: Color(0xFF5E504C),
      borderLight: Color(0xFFE0DAD3),
    ),
  ];

  // الخطوط الخمسة المعتمدة فقط: هي التي يحمّلها build.yml ويسجلها في pubspec
  static const List<RuknFontOption> allFonts = [
    RuknFontOption(
      id: 'Tajawal',
      name: 'خط تجوال (الافتراضي الأنيق)',
      family: 'Tajawal',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'Cairo',
      name: 'خط القاهرة (واضح ورسمي)',
      family: 'Cairo',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'Almarai',
      name: 'خط المراعي (سلس ومريح للعين)',
      family: 'Almarai',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'ReadexPro',
      name: 'خط ريدكس برو (حداثة ودقة)',
      family: 'ReadexPro',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'IBMPlexSansArabic',
      name: 'خط آي بي إم العربي (تقني فاخر)',
      family: 'IBMPlexSansArabic',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'NotoSansArabic',
      name: 'خط نوتو سانس (متوازن وشامل)',
      family: 'NotoSansArabic',
      category: 'عصري يومي',
    ),
    RuknFontOption(
      id: 'Amiri',
      name: 'الخط الأميري (نسخ تراثي للشعر والأدب)',
      family: 'Amiri',
      category: 'أدبي وتراثي',
    ),
    RuknFontOption(
      id: 'ScheherazadeNew',
      name: 'خط شهرزاد (نسخ كلاسيكي أصيل)',
      family: 'ScheherazadeNew',
      category: 'أدبي وتراثي',
    ),
    RuknFontOption(
      id: 'NotoNaskhArabic',
      name: 'خط نوتو نسخ (قراءة مطولة مريحة)',
      family: 'NotoNaskhArabic',
      category: 'أدبي وتراثي',
    ),
    RuknFontOption(
      id: 'PlaypenSansArabic',
      name: 'خط بلاي بين (يدوي ناعم مقروء للخواطر)',
      family: 'PlaypenSansArabic',
      category: 'يدوي ناعم',
    ),
    RuknFontOption(
      id: 'ArefRuqaa',
      name: 'خط عارف رقعة (ديواني فخم للعناوين)',
      family: 'ArefRuqaa',
      category: 'ديواني وفني',
    ),
    RuknFontOption(
      id: 'ReemKufi',
      name: 'خط ريم كوفي (كوفي هندسي عريق)',
      family: 'ReemKufi',
      category: 'ديواني وفني',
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
    EditorToolDefinition(id: 'num_convert', label: 'تحويل الأرقام', icon: Icons.pin_rounded),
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
    EditorToolDefinition(id: 'search', label: 'بحث داخل المذكرة', icon: Icons.search_rounded),
    EditorToolDefinition(id: 'share_card', label: 'بطاقة مشاركة', icon: Icons.auto_awesome_outlined),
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
  double _baseFontSize = 18.0;
  double _uiScale = 1.0;

  String _userName = '';
  String _headerSubtitle = 'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار';
  String _signatureText = '';

  bool _showHijriDateInHeader = true;
  bool _keepScreenOn = true;
  bool _toolbarShowIconsOnly = false;


  List<String> _toolbarOrder =
      GulfThemes.allEditorTools.map((e) => e.id).toList();
  Set<String> _hiddenTools = GulfThemes.defaultHiddenToolIds;
  List<String> _customCategories = List<String>.from(GulfThemes.defaultUserCategories);

  int get themeIndex => _themeIndex;
  bool get isDarkMode => _isDarkMode;
  String get fontFamily => _fontFamily;
  double get baseFontSize => _baseFontSize;
  double get uiScale => _uiScale;

  /// معايرة الحجم البصري: كل الخطوط المعتمدة الآن بحجم بصري متقارب، فلا حاجة لمعامل خاص.
  double get fontOpticalScale => 1.0;

  /// مجموع تكبير نصوص الواجهة (تكبير المستخدم × معايرة الخط).
  double get uiTextScale => _uiScale * fontOpticalScale;

  // Fixed prefix "رُكْن" only as requested
  String get titlePrefix => 'رُكْن';
  String get userName => _userName;
  String get headerSubtitle => _headerSubtitle;
  String get signatureText => _signatureText;

  bool get showHijriDateInHeader => _showHijriDateInHeader;
  bool get keepScreenOn => _keepScreenOn;
  bool get toolbarShowIconsOnly => _toolbarShowIconsOnly;


  List<String> get customCategories => List.unmodifiable(_customCategories);

  GulfThemeData get theme =>
      GulfThemes.allThemes[_themeIndex.clamp(0, GulfThemes.allThemes.length - 1)];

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
      return 'رُكْن خاص';
    }
    if (cleanName.startsWith('رُكْن') || cleanName.startsWith('ركن')) {
      return cleanName;
    }
    return 'رُكْن $cleanName';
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
    _themeIndex = prefs.getInt('rukn_theme_index') ?? 0;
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
    _baseFontSize = prefs.getDouble('rukn_base_font_size') ?? 18.0;
    _uiScale = (prefs.getDouble('rukn_ui_scale') ?? 1.0).clamp(0.85, 1.35);

    _userName = prefs.getString('rukn_user_name') ?? '';
    _headerSubtitle = prefs.getString('rukn_header_subtitle') ??
        'مفكرتي اليومية وملاذي الآمن للنصوص والأفكار';
    _signatureText = prefs.getString('rukn_signature_text') ?? '';

    _showHijriDateInHeader = prefs.getBool('rukn_show_hijri') ?? true;
    _keepScreenOn = prefs.getBool('rukn_keep_screen_on') ?? true;
    _toolbarShowIconsOnly = prefs.getBool('rukn_toolbar_icons_only') ?? false;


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
