import 'package:flutter/material.dart';
import 'gulf_themes.dart';
import 'luxury_ui.dart';
import 'storage_vault.dart';

class RuknSettingsScreen extends StatefulWidget {
  final AppSettingsController settings;
  final StorageVaultController? vault;
  final VoidCallback? onOpenToolbarCustomizer;

  const RuknSettingsScreen({
    super.key,
    required this.settings,
    this.vault,
    this.onOpenToolbarCustomizer,
  });

  @override
  State<RuknSettingsScreen> createState() => _RuknSettingsScreenState();
}

class _RuknSettingsScreenState extends State<RuknSettingsScreen> {
  late TextEditingController _signatureCtrl;
  bool _isPickingFolder = false;

  @override
  void initState() {
    super.initState();
    _signatureCtrl = TextEditingController(text: widget.settings.signatureText);
  }

  @override
  void dispose() {
    _signatureCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveIdentity() async {
    await widget.settings.updatePersonalIdentity(
      userName: widget.settings.userName,
      subtitle: widget.settings.headerSubtitle,
      signature: _signatureCtrl.text,
    );
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    showRuknToast(context, widget.settings, 'تم حفظ التوقيع');
  }

  Future<void> _showSelectionModeDropdownDialog() async {
    final s = widget.settings;
    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: s.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: s.borderColor),
          ),
          title: Text(
            'اختر وضع التحديد والمؤشر (١١ وضعاً)',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: s.textMainColor,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 440,
            child: ListView.separated(
              itemCount: GulfThemes.allSelectionModes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, idx) {
                final m = GulfThemes.allSelectionModes[idx];
                final isSelected = s.selectionFixMode == m.id;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      RuknHaptics.selection();
                      s.setSelectionFixMode(m.id);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? s.primaryColor.withOpacity(0.10)
                            : s.bgColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? s.primaryInkColor : s.borderColor,
                          width: isSelected ? 1.6 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 13.8,
                                    fontWeight: FontWeight.w800,
                                    color: s.textMainColor,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  m.subtitle,
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 11.5,
                                    height: 1.35,
                                    color: s.textSubColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle_rounded,
                              color: s.primaryInkColor,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showThemeDropdownDialog() async {
    final s = widget.settings;
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) {
        return Container(
          constraints: const BoxConstraints(maxHeight: 500),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.palette_outlined, color: s.accentInkColor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اختر الثيم الملكي',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: s.textMainColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close_rounded, color: s.textSubColor),
                  ),
                ],
              ),
              const Divider(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: GulfThemes.allThemes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = GulfThemes.allThemes[idx];
                    final isSelected = s.themeIndex == idx;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        RuknHaptics.selection();
                        await s.setThemeIndex(idx);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? item.primary.withOpacity(0.12)
                              : s.bgColor.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? item.primary : s.borderColor,
                            width: isSelected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [item.primaryDark, item.primary],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                ),
                                border: Border.all(
                                  color: item.accent,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: TextStyle(
                                      fontFamily: s.fontFamily,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: s.textMainColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.subtitle,
                                    style: TextStyle(
                                      fontFamily: s.fontFamily,
                                      fontSize: 12,
                                      color: s.textSubColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                color: item.primary,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showFontDropdownDialog() async {
    final s = widget.settings;
    await showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) {
        return Container(
          constraints: const BoxConstraints(maxHeight: 520),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.font_download_outlined, color: s.accentInkColor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اختر الخط العربي',
                      style: TextStyle(
                        fontFamily: s.fontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: s.textMainColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close_rounded, color: s.textSubColor),
                  ),
                ],
              ),
              const Divider(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: GulfThemes.allFonts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final f = GulfThemes.allFonts[idx];
                    final isSelected = s.fontFamily == f.family;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        RuknHaptics.selection();
                        await s.setFontFamily(f.family);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? s.primaryColor.withOpacity(0.11)
                              : s.bgColor.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? s.primaryInkColor : s.borderColor,
                            width: isSelected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    f.name,
                                    style: TextStyle(
                                      fontFamily: f.family,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: s.textMainColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ • ${f.category}',
                                    style: TextStyle(
                                      fontFamily: f.family,
                                      fontSize: 12.5,
                                      color: s.textSubColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                color: s.primaryInkColor,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.settings,
      builder: (context, _) {
        final s = widget.settings;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: s.bgColor,
            body: Column(
              children: [
                _buildTopBar(s),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      // 0. مختبر التحديد والمؤشر (١٠ أوضاع منفصلة)
                      _buildSectionCard(
                        s: s,
                        title: 'محرك التحديد والمؤشر (١١ حلاً)',
                        icon: Icons.touch_app_rounded,
                        children: [
                          _buildDropdownRow(
                            s: s,
                            label: 'الوضع النشط',
                            valueText: s.selectionModeOption.name,
                            leadingColor: s.accentColor,
                            accentColor: s.primaryColor,
                            onTap: _showSelectionModeDropdownDialog,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.selectionModeOption.subtitle,
                            style: TextStyle(
                              fontFamily: s.fontFamily,
                              fontSize: 12,
                              height: 1.45,
                              color: s.textSubColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 1. المظهر والثيم والخطوط (قوائم منسدلة مرتبة)
                      _buildSectionCard(
                        s: s,
                        title: 'المظهر والخطوط',
                        icon: Icons.palette_outlined,
                        children: [
                          // 0. واجهة البرنامج (بسيطة | احترافية)
                          Row(
                            children: [
                              Expanded(
                                child: _buildTitleWithHelp(
                                  s: s,
                                  title: 'واجهة البرنامج',
                                  helpTitle: 'الفرق بين الواجهتين',
                                  helpBody:
                                      '• الواجهة البسيطة: شاشة هادئة خالية من الزحمة، تعرض عنوان الملف وتاريخه فقط مع محرر مبسّط بالأساسيات.\n\n'
                                      '• الواجهة الاحترافية: تعرض مقتطف النص وعدد الكلمات، وأزرار البحث داخل الملف، وقوائم المهام، واستوديو بطاقات الاقتباس.',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: s.bgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: s.borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildCompactModeChip(
                                      s: s,
                                      label: 'بسيطة',
                                      selected: s.isSimpleUi,
                                      onTap: () => s.setSimpleUi(true),
                                    ),
                                    _buildCompactModeChip(
                                      s: s,
                                      label: 'احترافية',
                                      selected: !s.isSimpleUi,
                                      onTap: () => s.setSimpleUi(false),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          _buildDropdownRow(
                            s: s,
                            label: 'الثيم الملكي',
                            valueText: s.theme.name,
                            leadingColor: s.primaryColor,
                            accentColor: s.accentColor,
                            onTap: _showThemeDropdownDialog,
                          ),
                          const SizedBox(height: 12),
                          _buildDropdownRow(
                            s: s,
                            label: 'الخط العربي',
                            valueText: s.font.name,
                            onTap: _showFontDropdownDialog,
                          ),
                          const SizedBox(height: 8),
                          RuknSlidingSwitchRow(
                            title: 'الوضع الليلي الداكن',
                            subtitle: 'خلفية داكنة مريحة للعين في الإضاءة المنخفضة',
                            value: s.isDarkMode,
                            onChanged: (v) => s.setDarkMode(v),
                            settings: s,
                          ),
                          const Divider(height: 18),
                          Row(
                            children: [
                              Text(
                                'حجم خط التطبيق',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: s.textMainColor,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: s.primaryColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${(s.uiScale * 100).round()}%',
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: s.primaryInkColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: s.uiScale,
                            min: 0.85,
                            max: 1.35,
                            divisions: 10,
                            activeColor: s.primaryInkColor,
                            inactiveColor: s.borderColor,
                            onChanged: (val) => s.setUiScale(val),
                          ),
                          const Divider(height: 18),
                          Row(
                            children: [
                              Text(
                                'حجم خط المفكرة',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: s.textMainColor,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: s.primaryColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${s.baseFontSize.toInt()}',
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: s.primaryInkColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: s.baseFontSize,
                            min: 14.0,
                            max: 30.0,
                            divisions: 16,
                            activeColor: s.primaryInkColor,
                            inactiveColor: s.borderColor,
                            onChanged: (val) => s.setBaseFontSize(val),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // 2. أدوات التحرير والقراءة
                      _buildSectionCard(
                        s: s,
                        title: 'أدوات التحرير والقراءة',
                        icon: Icons.tune_rounded,
                        children: [
                          // "عرض أدوات التحرير" مع زر [ نصوص | رموز ] متناسق ومحتوى داخل المستطيل 100%
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'عرض أدوات التحرير',
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: s.textMainColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: s.bgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: s.borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildCompactModeChip(
                                      s: s,
                                      label: 'نصوص',
                                      selected: !s.toolbarShowIconsOnly,
                                      onTap: () => s.setToolbarShowIconsOnly(false),
                                    ),
                                    _buildCompactModeChip(
                                      s: s,
                                      label: 'رموز',
                                      selected: s.toolbarShowIconsOnly,
                                      onTap: () => s.setToolbarShowIconsOnly(true),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          RuknSpringButton(
                            onTap: widget.onOpenToolbarCustomizer ??
                                () => showRuknToolbarCustomizer(
                                    context, widget.settings),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: s.primaryColor.withOpacity(0.09),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: s.primaryColor.withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.reorder_rounded,
                                    color: s.primaryInkColor,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'تخصيص وترتيب أدوات التحرير',
                                        style: TextStyle(
                                          fontFamily: s.fontFamily,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: s.primaryInkColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          RuknSlidingSwitchRow(
                            title: 'إبقاء الشاشة مضاءة أثناء القراءة',
                            subtitle: 'منع انطفاء الشاشة تلقائياً داخل شاشة المستند',
                            value: s.keepScreenOn,
                            onChanged: (v) => s.setKeepScreenOn(v),
                            settings: s,
                          ),
                          RuknSlidingSwitchRow(
                            title: 'إظهار التاريخ الهجري والميلادي',
                            subtitle: 'عرض التاريخ الهجري والميلادي أعلى الشاشة الرئيسية',
                            value: s.showHijriDateInHeader,
                            onChanged: (v) => s.setShowHijriDateInHeader(v),
                            settings: s,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // 3. التوقيع الشخصي
                      _buildSectionCard(
                        s: s,
                        title: 'التوقيع الشخصي',
                        icon: Icons.draw_rounded,
                        children: [
                          _buildTextField(
                            s: s,
                            controller: _signatureCtrl,
                            label: 'نص التوقيع',
                            hint: 'مثال: بقلم أبو عبدالله بن محمد...',
                          ),
                          const SizedBox(height: 12),
                          RuknSpringButton(
                            onTap: _saveIdentity,
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: s.primaryColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'حفظ التوقيع',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (widget.vault != null) ...[
                        const SizedBox(height: 16),
                        // 4. مجلد الملفات النصية (.txt) — في أسفل الإعدادات
                        AnimatedBuilder(
                          animation: widget.vault!,
                          builder: (context, _) {
                            final v = widget.vault!;
                            return _buildSectionCard(
                              s: s,
                              title: 'مجلد الملفات النصية (.txt)',
                              icon: Icons.folder_open_rounded,
                              helpTitle: 'ربط مجلد الملفات النصية',
                              helpBody:
                                  'يمكنك اختيار أي مجلد في ذاكرة جهازك يحتوي على ملفات (.txt) لتظهر هنا وتُعدّل وتُحفظ مباشرة في مسارها الأصلي دون تكرار.\n\n'
                                  'كما يمكنك تبديل المجلد أو العودة للمجلد الداخلي الافتراضي في أي وقت.',
                              children: [
                                Text(
                                  'المجلد الحالي: ${v.linkedFolderDisplayName} (${v.notes.length} ملف)',
                                  style: TextStyle(
                                    fontFamily: s.fontFamily,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: s.textMainColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: s.primaryColor,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(double.infinity, 46),
                                    elevation: 1,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: _isPickingFolder
                                      ? null
                                      : () async {
                                          RuknHaptics.light();
                                          setState(() => _isPickingFolder = true);
                                          try {
                                            final name = await v.pickAndLinkCustomFolder();
                                            if (!mounted) return;
                                            if (name != null) {
                                              showRuknToast(
                                                context,
                                                s,
                                                'تم ربط مجلد «$name» (${v.notes.length} ملف .txt)',
                                              );
                                            } else if (v.lastPickerError != null) {
                                              showRuknToast(
                                                context,
                                                s,
                                                v.lastPickerError!,
                                                isError: true,
                                              );
                                            } else {
                                              showRuknToast(
                                                context,
                                                s,
                                                'لم يتم اختيار أي مجلد',
                                              );
                                            }
                                          } finally {
                                            if (mounted) {
                                              setState(() => _isPickingFolder = false);
                                            }
                                          }
                                        },
                                  icon: _isPickingFolder
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(
                                          Icons.create_new_folder_outlined,
                                          color: s.accentColor,
                                          size: 19,
                                        ),
                                  label: Text(
                                    _isPickingFolder
                                        ? 'جارٍ فتح المجلدات...'
                                        : (v.hasLinkedCustomFolder
                                            ? 'تبديل مجلد الملفات (.txt)'
                                            : 'اختيار مجلد ملفات (.txt)'),
                                    style: TextStyle(
                                      fontFamily: s.fontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (v.hasLinkedCustomFolder) ...[
                                  const SizedBox(height: 8),
                                  RuknSpringButton(
                                    onTap: () => _confirmResetToInternalFolder(s, v),
                                    child: Container(
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: s.bgColor,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(color: s.borderColor),
                                      ),
                                      child: Text(
                                        'العودة للمجلد الافتراضي الداخلي',
                                        style: TextStyle(
                                          fontFamily: s.fontFamily,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: s.textSubColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // 5. حول تطبيق رُكن والحقوق المحفوظة
                      _buildSectionCard(
                        s: s,
                        title: 'حول تطبيق رُكن',
                        icon: Icons.info_outline_rounded,
                        children: [
                          Text(
                            'رُكن — المفكرة العربية والمنظم اليومي الفاخر',
                            style: TextStyle(
                              fontFamily: s.fontFamily,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: s.textMainColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'الإصدار $kRuknAppVersion — جميع الحقوق محفوظة © 2026 د. حارث رجب مزود',
                            style: TextStyle(
                              fontFamily: s.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: s.textSubColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _showFullAboutRuknDialog(s),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: s.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: Icon(
                                Icons.menu_book_rounded,
                                color: s.accentColor,
                                size: 18,
                              ),
                              label: Text(
                                'حول تطبيق رُكن',
                                style: TextStyle(
                                  fontFamily: s.fontFamily,
                                  fontSize: 13.5,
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
              ],
            ),
          ),
        );
      },
    );
  }

  // عنوان الشريط العلوي
  Widget _buildTopBar(AppSettingsController s) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 10,
        bottom: 14,
        right: 16,
        left: 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [s.primaryDarkColor, s.primaryColor],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        border: Border(
          bottom: BorderSide(color: s.accentColor, width: 1.4),
        ),
      ),
      child: Row(
        children: [
          RuknSpringButton(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s.accentColor.withOpacity(0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'رجوع',
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Text(
            'إعدادات رُكن',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _showHelpModal(AppSettingsController s, String title, String body) {
    showRuknModalDialog(
      context: context,
      settings: s,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.help_outline_rounded, color: s.accentInkColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: s.textMainColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              body,
              style: TextStyle(
                fontFamily: s.fontFamily,
                fontSize: 13,
                height: 1.65,
                color: s.textSubColor,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'حسناً',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontWeight: FontWeight.w800,
                    color: s.primaryInkColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleWithHelp({
    required AppSettingsController s,
    required String title,
    required String helpTitle,
    required String helpBody,
    TextStyle? textStyle,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            title,
            style: textStyle ??
                TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: s.textMainColor,
                ),
          ),
        ),
        const SizedBox(width: 4),
        Transform.translate(
          offset: const Offset(0, -5),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              RuknHaptics.light();
              _showHelpModal(s, helpTitle, helpBody);
            },
            child: Container(
              width: 17,
              height: 17,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: s.primaryColor.withOpacity(0.10),
                border: Border.all(
                  color: s.accentColor.withOpacity(0.65),
                  width: 0.9,
                ),
              ),
              child: Text(
                '؟',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 10,
                  height: 1.0,
                  fontWeight: FontWeight.w900,
                  color: s.accentInkTextColor,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required AppSettingsController s,
    required String title,
    required IconData icon,
    required List<Widget> children,
    String? helpTitle,
    String? helpBody,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: s.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: s.borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(s.isDarkMode ? 0.22 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: s.primaryInkColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: (helpTitle != null && helpBody != null)
                    ? _buildTitleWithHelp(
                        s: s,
                        title: title,
                        helpTitle: helpTitle,
                        helpBody: helpBody,
                        textStyle: TextStyle(
                          fontFamily: s.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: s.primaryInkColor,
                        ),
                      )
                    : Text(
                        title,
                        style: TextStyle(
                          fontFamily: s.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: s.primaryInkColor,
                        ),
                      ),
              ),
            ],
          ),
          const Divider(height: 22),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDropdownRow({
    required AppSettingsController s,
    required String label,
    required String valueText,
    required VoidCallback onTap,
    Color? leadingColor,
    Color? accentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: s.fontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: s.textSubColor,
          ),
        ),
        const SizedBox(height: 6),
        RuknSpringButton(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: s.bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: s.borderColor, width: 1.2),
            ),
            child: Row(
              children: [
                if (leadingColor != null) ...[
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: leadingColor,
                      border: Border.all(
                        color: accentColor ?? s.accentColor,
                        width: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    valueText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: s.textMainColor,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: s.primaryInkColor,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactModeChip({
    required AppSettingsController s,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        RuknHaptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? s.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: s.fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : s.textSubColor,
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required AppSettingsController s,
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: s.fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: s.textSubColor,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          style: TextStyle(
            fontFamily: s.fontFamily,
            fontSize: 14,
            color: s.textMainColor,
          ),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            filled: true,
            fillColor: s.bgColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: s.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: s.borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: s.primaryInkColor, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmResetToInternalFolder(
    AppSettingsController s,
    StorageVaultController v,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: s.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: s.accentColor.withOpacity(0.45)),
          ),
          title: Row(
            children: [
              Icon(Icons.folder_off_outlined, color: s.accentInkColor, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'العودة للمجلد الافتراضي الداخلي؟',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: s.textMainColor,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'سينتقل التطبيق إلى مساره الداخلي الخاص (Rukn_Notes)، ولن يعرض أو يقرأ الملفات الموجودة في المجلد الحالي المختار من جهازك.\n\n'
            'ملاحظة: ملفاتك الموجودة في المجلد الخارجي ستبقى محفوظة كما هي ولن يُحذف منها أي ملف.',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 13.5,
              height: 1.65,
              color: s.textMainColor,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  color: s.textSubColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: s.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'تأكيد العودة',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await v.setCustomNotesFolder(null);
      if (!mounted) return;
      showRuknToast(
        context,
        s,
        'تمت العودة إلى المجلد الافتراضي الداخلي (Rukn_Notes)',
      );
    }
  }

  Future<void> _showFullAboutRuknDialog(AppSettingsController s) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: s.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: s.accentColor.withOpacity(0.55)),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_stories_rounded, color: s.accentInkColor, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'حول تطبيق رُكن',
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: s.primaryInkColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'الإصدار $kRuknAppVersion',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: s.accentInkTextColor,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تطبيق رُكن هو مفكرتك العربية الخاصة والمنظم اليومي المتكامل للخواطر، الملاحظات، والملفات النصية المحلية بصيغة (.txt)، صُمم بهوية عربية هادئة تجمع بين راحة العين وسرعة التدوين.',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 13.5,
                    height: 1.7,
                    color: s.textMainColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'أبرز قدرات التطبيق:\n'
                  '• ربط أي مجلد محلي يحوي ملفات (.txt) وتعديلها وحفظها في مسارها الأصلي مباشرة دون نسخ مكررة.\n'
                  '• واجهتان مرنتان: واجهة بسيطة للكتابة السريعة، وواجهة احترافية بأدوات ذكية وقابلة للتخصيص.\n'
                  '• وضع قوائم المهام والمشتريات التفاعلية مع الترتيب والشطب وحساب المبالغ والأرقام.\n'
                  '• محرك بحث وتنسيق عربي يتجاهل التشكيل والهمزات، مع تحويل فوري بين الأرقام العربية (٠١٢٣) والإنجليزية (0123).\n'
                  '• حفظ تلقائي فوري ومسودات أمان طارئة مع نسخ احتياطية مضغوطة (ZIP).\n'
                  '• 15 ثيماً فاخراً متوازناً في الوضعين النهاري والليلي مع مجموعة خطوط عربية أصيلة.',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 12.8,
                    height: 1.75,
                    color: s.textSubColor,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: s.bgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: s.borderColor),
                  ),
                  child: Text(
                    'جميع الحقوق محفوظة © 2026 — د. حارث رجب مزود',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: s.fontFamily,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: s.accentInkTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: s.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'إغلاق',
                style: TextStyle(
                  fontFamily: s.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// نافذة تخصيص وترتيب أدوات التحرير (مشتركة بين الإعدادات وشاشة المحرر)
// ===========================================================================
Future<void> showRuknToolbarCustomizer(
  BuildContext context, AppSettingsController s) async {
  List<EditorToolDefinition> workingOrder = List.from(s.orderedAllTools);
  Set<String> hiddenSet = workingOrder
      .where((t) => !s.isToolVisible(t.id))
      .map((t) => t.id)
      .toSet();

  await showRuknModalDialog(
    context: context,
    settings: s,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // الرأس + زر استعادة الافتراضي في الأعلى
                Row(
                  children: [
                    Icon(
                      Icons.handyman_outlined,
                      color: s.accentInkColor,
                      size: 21,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تخصيص أدوات التحرير',
                        style: TextStyle(
                          fontFamily: s.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: s.textMainColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final confirm = await _confirmResetToolbar(context, s);
                        if (confirm) {
                          await s.resetToolbarToDefault();
                          setModalState(() {
                            workingOrder = List.from(s.orderedAllTools);
                            hiddenSet
                              ..clear()
                              ..addAll(GulfThemes.defaultHiddenToolIds);
                          });
                        }
                      },
                      child: Text(
                        'استعادة الافتراضي',
                        style: TextStyle(
                          fontFamily: s.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: s.accentInkColor,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'اسحب من مقبض الترتيب على اليمين لتحريك الأداة للأعلى أو الأسفل بسهولة:',
                  style: TextStyle(
                    fontFamily: s.fontFamily,
                    fontSize: 12,
                    color: s.textSubColor,
                  ),
                ),
                const SizedBox(height: 12),

                // القائمة القابلة للسحب مع مقبض فوري الاستجابة على اليمين
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 330),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, index, animation) =>
                          Material(
                        type: MaterialType.transparency,
                        child: child,
                      ),
                      itemCount: workingOrder.length,
                      onReorder: (oldIndex, newIndex) {
                        RuknHaptics.selection();
                        setModalState(() {
                          if (newIndex > oldIndex) newIndex -= 1;
                          final item = workingOrder.removeAt(oldIndex);
                          workingOrder.insert(newIndex, item);
                        });
                      },
                      itemBuilder: (context, index) {
                        final tool = workingOrder[index];
                        final isVisible = !hiddenSet.contains(tool.id);

                        return Container(
                          key: ValueKey(tool.id),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: s.bgColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isVisible
                                  ? s.accentColor.withOpacity(0.45)
                                  : s.borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              // مقبض السحب الفوري على اليمين (أول عنصر في صف RTL)
                              ReorderableDragStartListener(
                                index: index,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  color: Colors.transparent,
                                  child: Icon(
                                    Icons.drag_indicator_rounded,
                                    color: s.accentInkColor,
                                    size: 22,
                                  ),
                                ),
                              ),
                              Icon(
                                tool.icon,
                                size: 19,
                                color: isVisible
                                    ? s.textMainColor
                                    : s.textSubColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: Text(
                                    tool.label,
                                    style: TextStyle(
                                      fontFamily: s.fontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isVisible
                                          ? s.textMainColor
                                          : s.textSubColor,
                                    ),
                                  ),
                                ),
                              ),
                              Checkbox(
                                value: isVisible,
                                activeColor: s.primaryInkColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                onChanged: (val) {
                                  RuknHaptics.selection();
                                  setModalState(() {
                                    if (val == true) {
                                      hiddenSet.remove(tool.id);
                                    } else {
                                      hiddenSet.add(tool.id);
                                    }
                                  });
                                },
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                // أزرار الحفظ والإلغاء فقط في الأسفل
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
                          await s.saveToolbarCustomization(
                            orderedIds:
                                workingOrder.map((e) => e.id).toList(),
                            hiddenIds: hiddenSet,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          
                        },
                        child: Text(
                          'حفظ',
                          style: TextStyle(
                            fontFamily: s.fontFamily,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<bool> _confirmResetToolbar(
  BuildContext context, AppSettingsController s) async {
  bool confirmed = false;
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
            'استعادة الترتيب الافتراضي؟',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: s.textMainColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'سيتم إعادة الأدوات إلى ترتيبها الافتراضي وإخفاء الأدوات الإضافية.',
            style: TextStyle(
              fontFamily: s.fontFamily,
              fontSize: 13,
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
                    'تراجع',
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
                    backgroundColor: s.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    confirmed = true;
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'تأكيد',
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
  return confirmed;
}

