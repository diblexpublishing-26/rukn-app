import 'package:flutter/material.dart';

/// نطاق التطابق في النص الأصلي
class SmartMatchRange {
  final int start;
  final int end;

  const SmartMatchRange(this.start, this.end);
}

/// إحصائيات المستند (الكلمات، الحروف، الأسطر)
class DocumentStats {
  final int words;
  final int chars;
  final int lines;

  int get characters => chars;

  const DocumentStats({
    required this.words,
    required this.chars,
    required this.lines,
  });
}


/// نتيجة حساب الأرقام في النص
class NumberCalculationResult {
  final int count;
  final double sum;
  final String formattedSum;
  final String formattedReport;

  const NumberCalculationResult({
    required this.count,
    required this.sum,
    required this.formattedSum,
    required this.formattedReport,
  });
}

/// عنصر قائمة مهام تفاعلية
class RuknChecklistItem {
  String text;
  bool done;

  RuknChecklistItem({required this.text, this.done = false});
  bool get isDone => done;
}

/// المحرك العربي الذكي لتطبيق "رُكن"
class SmartArabicEngine {
  /// التحقق مما إذا كان الحرف تشكيلاً أو تطويلاً (كشيدة) يجب تجاهله عند البحث
  static bool isIgnoredDiacriticOrTatweel(int codeUnit) {
    // التطويل (ـ) \u0640 + الحركات والتنوين والشدة (\u064B - \u065F) + الألف الخنجرية (\u0670)
    if (codeUnit == 0x0640) return true;
    if (codeUnit >= 0x064B && codeUnit <= 0x065F) return true;
    if (codeUnit == 0x0670) return true;
    if (codeUnit >= 0x06D6 && codeUnit <= 0x06ED) return true;
    return false;
  }

  /// تطبيع الحرف العربي لتوحيد الهمزات والتاء المربوطة والألف المقصورة والأرقام
  static String normalizeArabicChar(String ch) {
    switch (ch) {
      case 'أ':
      case 'إ':
      case 'آ':
      case 'ٱ':
        return 'ا';
      case 'ة':
        return 'ه';
      case 'ى':
      case 'ئ':
        return 'ي';
      case 'ؤ':
        return 'و';
      case '٠':
        return '0';
      case '١':
        return '1';
      case '٢':
        return '2';
      case '٣':
        return '3';
      case '٤':
        return '4';
      case '٥':
        return '5';
      case '٦':
        return '6';
      case '٧':
        return '7';
      case '٨':
        return '8';
      case '٩':
        return '9';
      default:
        return ch.toLowerCase();
    }
  }

  /// تطبيع نص كامل للاستعلام السريع
  static String normalizeText(String input) {
    final buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (isIgnoredDiacriticOrTatweel(code)) continue;
      buffer.write(normalizeArabicChar(input[i]));
    }
    return buffer.toString();
  }

  /// محرك البحث العربي الذكي (findSmartMatchRanges):
  /// يربط مواقع الأحرف المطبّعة بمواقعها الحقيقية في النص الأصلي بدقة 100%
  static List<SmartMatchRange> findSmartMatchRanges(String sourceText, String query) {
    final normalizedQuery = normalizeText(query.trim());
    if (normalizedQuery.isEmpty || sourceText.isEmpty) {
      return const [];
    }

    final normChars = StringBuffer();
    final List<int> normToOrigIndex = [];

    for (int i = 0; i < sourceText.length; i++) {
      final code = sourceText.codeUnitAt(i);
      if (isIgnoredDiacriticOrTatweel(code)) continue;
      normChars.write(normalizeArabicChar(sourceText[i]));
      normToOrigIndex.add(i);
    }

    final normalizedSource = normChars.toString();
    final List<SmartMatchRange> ranges = [];
    int searchFrom = 0;

    while (true) {
      final matchIdx = normalizedSource.indexOf(normalizedQuery, searchFrom);
      if (matchIdx == -1) break;

      final origStart = normToOrigIndex[matchIdx];
      final lastNormIdx = matchIdx + normalizedQuery.length - 1;
      int origEnd = normToOrigIndex[lastNormIdx] + 1;

      // ضم أي حركات تشكيل تابعة لآخر حرف في الكلمة المطابقة
      while (origEnd < sourceText.length &&
          isIgnoredDiacriticOrTatweel(sourceText.codeUnitAt(origEnd))) {
        origEnd++;
      }

      ranges.add(SmartMatchRange(origStart, origEnd));
      searchFrom = matchIdx + normalizedQuery.length;
    }

    return ranges;
  }

  static bool smartContains(String sourceText, String query) {
    return findSmartMatchRanges(sourceText, query).isNotEmpty;
  }

  /// استخراج مقتطف ذكي من النص حول أول كلمة مطابقة للبحث في الشاشة الرئيسية
  static String extractSmartSnippet(String content, String query, {int radius = 48}) {
    final cleanContent = content.replaceAll('\n', ' ').trim();
    if (query.trim().isEmpty) {
      return cleanContent.length <= 95
          ? cleanContent
          : '${cleanContent.substring(0, 95)}...';
    }

    final matches = findSmartMatchRanges(cleanContent, query);
    if (matches.isEmpty) {
      return cleanContent.length <= 95
          ? cleanContent
          : '${cleanContent.substring(0, 95)}...';
    }

    final first = matches.first;
    final start = (first.start - radius).clamp(0, cleanContent.length);
    final end = (first.end + radius).clamp(0, cleanContent.length);
    final prefix = start > 0 ? '...' : '';
    final suffix = end < cleanContent.length ? '...' : '';
    return '$prefix${cleanContent.substring(start, end)}$suffix';
  }

  /// بناء TextSpan مع تظليل الكلمات المطابقة باللون الأصفر (0xFFFDE047)
  static TextSpan buildHighlightedTextSpan({
    required String text,
    required String query,
    required TextStyle baseStyle,
    int? activeMatchIndex,
  }) {
    final ranges = findSmartMatchRanges(text, query);
    if (ranges.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }

    final List<InlineSpan> children = [];
    int currentPos = 0;

    for (int i = 0; i < ranges.length; i++) {
      final range = ranges[i];
      if (range.start > currentPos) {
        children.add(
          TextSpan(
            text: text.substring(currentPos, range.start),
            style: baseStyle,
          ),
        );
      }

      final isFocused = activeMatchIndex != null && activeMatchIndex == i;
      children.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: baseStyle.copyWith(
            backgroundColor: isFocused
                ? const Color(0xFFF59E0B)
                : const Color(0xFFFDE047),
            color: const Color(0xFF0F172A),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      currentPos = range.end;
    }

    if (currentPos < text.length) {
      children.add(
        TextSpan(
          text: text.substring(currentPos),
          style: baseStyle,
        ),
      );
    }

    return TextSpan(children: children, style: baseStyle);
  }

  /// استبدال ذكي لجميع التطابقات في النص الأصلي
  static String smartReplaceAll(String sourceText, String findQuery, String replacement) {
    final ranges = findSmartMatchRanges(sourceText, findQuery);
    if (ranges.isEmpty) return sourceText;

    final buffer = StringBuffer();
    int lastEnd = 0;
    for (final range in ranges) {
      if (range.start > lastEnd) {
        buffer.write(sourceText.substring(lastEnd, range.start));
      }
      buffer.write(replacement);
      lastEnd = range.end;
    }
    if (lastEnd < sourceText.length) {
      buffer.write(sourceText.substring(lastEnd));
    }
    return buffer.toString();
  }

  /// التنسيق الآلي السحري للنصوص العربية والقصائد (auto_format)
  static String autoFormatArabicText(String input) {
    if (input.trim().isEmpty) return input;

    final rawLines = input.split('\n');
    final List<String> formattedLines = [];
    int consecutiveBlankLines = 0;

    for (var line in rawLines) {
      // توحيد المسافات المتعددة داخل السطر الواحد
      var cleaned = line.replaceAll(RegExp(r'[ \t]+'), ' ').trim();

      // ضبط المسافات قبل وبعد علامات الترقيم العربية والإنجليزية
      cleaned = cleaned.replaceAll(RegExp(r'\s+([،؛؟.!,:])'), r'$1');
      cleaned = cleaned.replaceAll(RegExp(r'([،؛؟.!,:])([^\s\d\n\)\]\}»"])'), r'$1 $2');

      if (cleaned.isEmpty) {
        consecutiveBlankLines++;
        if (consecutiveBlankLines <= 1 && formattedLines.isNotEmpty) {
          formattedLines.add('');
        }
      } else {
        consecutiveBlankLines = 0;
        formattedLines.add(cleaned);
      }
    }

    while (formattedLines.isNotEmpty && formattedLines.last.isEmpty) {
      formattedLines.removeLast();
    }

    return formattedLines.join('\n');
  }

  static bool usesArabicIndicDigits(String text) {
    final arabicCount = RegExp(r'[\u0660-\u0669]').allMatches(text).length;
    final westernCount = RegExp(r'[0-9]').allMatches(text).length;
    return arabicCount > 0 && arabicCount >= westernCount;
  }

  static String toArabicIndicDigits(String text) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const westernDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    var result = text;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(westernDigits[i], arabicDigits[i]);
    }
    return result;
  }

  static String toWesternDigits(String text) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const westernDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    var result = text;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabicDigits[i], westernDigits[i]);
    }
    return result;
  }

  /// أداة محول الأرقام الفوري (١٢٣ ↔ 123)
  static String toggleArabicWesternNumbers(String text) {
    if (text.isEmpty) return text;
    if (usesArabicIndicDigits(text)) {
      return toWesternDigits(text);
    }
    return toArabicIndicDigits(text);
  }

  /// تحويل الأرقام الهندية/العربية إلى غربية لأغراض الحساب
  static String _toWesternDigitsOnly(String input) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = input;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(arabicDigits[i], i.toString());
    }
    return out;
  }

  /// حاسبة الملاحظات الذكية التلقائية (جمع الأرقام ∑)
  /// تقرأ الأرقام المالية والكميات في سطور الملاحظة وتضيف سطر الإجمالي في الأسفل
  static Map<String, dynamic> calculateAndAppendSum(String text) {
    final lines = text.split('\n');
    final List<String> cleanedLines = [];

    // إزالة سطر الإجمالي السابق إن وجد لتحديثه بدقة
    for (final line in lines) {
      if (line.trim() == '────────────────────' ||
          line.trim().startsWith('💰 الإجمالي:')) {
        continue;
      }
      cleanedLines.add(line);
    }

    double sum = 0.0;
    int count = 0;

    final numRegex = RegExp(r'[-+]?\d+(?:[.,]\d+)?');

    for (final rawLine in cleanedLines) {
      final westernLine = _toWesternDigitsOnly(rawLine).trim();
      if (westernLine.isEmpty) continue;

      // تجاهل الأرقام الترتيبية في بداية السطر مثل "1-" أو "1." أو "١)"
      final withoutListIndex = westernLine.replaceFirst(RegExp(r'^\d+\s*[-.)]\s*'), '');

      final matches = numRegex.allMatches(withoutListIndex);
      for (final m in matches) {
        final token = m.group(0)!.replaceAll(',', '');
        final value = double.tryParse(token);
        if (value != null) {
          sum += value;
          count++;
        }
      }
    }

    if (count == 0) {
      return {
        'updatedText': text,
        'count': 0,
        'formattedSum': '0',
      };
    }

    final formattedSum = _formatNumberWithCommas(sum);
    while (cleanedLines.isNotEmpty && cleanedLines.last.trim().isEmpty) {
      cleanedLines.removeLast();
    }

    cleanedLines.add('');
    cleanedLines.add('────────────────────');
    cleanedLines.add('💰 الإجمالي: $formattedSum   ($count عنصر)');

    return {
      'updatedText': cleanedLines.join('\n'),
      'count': count,
      'formattedSum': formattedSum,
    };
  }

  static String _formatNumberWithCommas(double value) {
    final isInt = value == value.roundToDouble();
    final str = isInt ? value.toInt().toString() : value.toStringAsFixed(2);
    final parts = str.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  }

  /// تحويل السطر الحالي إلى عنصر قائمة مهام تفاعلي (☐ / ☑)
  static String toggleChecklistAtCursor(String fullText, int cursorOffset) {
    if (fullText.isEmpty) {
      return '☐ ';
    }
    final safeCursor = cursorOffset.clamp(0, fullText.length);
    int lineStart = fullText.lastIndexOf('\n', safeCursor > 0 ? safeCursor - 1 : 0);
    lineStart = lineStart == -1 ? 0 : lineStart + 1;
    int lineEnd = fullText.indexOf('\n', safeCursor);
    if (lineEnd == -1) lineEnd = fullText.length;

    final currentLine = fullText.substring(lineStart, lineEnd);
    String updatedLine;
    if (currentLine.startsWith('☐ ')) {
      updatedLine = '☑ ${currentLine.substring(2)}';
    } else if (currentLine.startsWith('☑ ')) {
      updatedLine = currentLine.substring(2);
    } else {
      updatedLine = '☐ $currentLine';
    }

    return fullText.substring(0, lineStart) +
        updatedLine +
        fullText.substring(lineEnd);
  }

  /// حساب إحصائيات النص (الكلمات، الحروف، الأسطر)
  static DocumentStats computeStats(String text) {
    final chars = text.length;
    final trimmed = text.trim();
    final words = trimmed.isEmpty
        ? 0
        : trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final lines = text.isEmpty ? 1 : text.split('\n').length;
    return DocumentStats(words: words, chars: chars, lines: lines);
  }

  /// التقويم الهجري والميلادي المدمج (بدون الحاجة لاتصال بالإنترنت)
  static String getHijriAndGregorianHeaderDate([DateTime? dateTime]) {
    final now = dateTime ?? DateTime.now();
    const arabicWeekdays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    final dayName = arabicWeekdays[(now.weekday - 1).clamp(0, 6)];
    final hijri = _gregorianToHijri(now.year, now.month, now.day);

    const hijriMonths = [
      'محرم',
      'صفر',
      'ربيع الأول',
      'ربيع الآخر',
      'جمادى الأولى',
      'جمادى الآخرة',
      'رجب',
      'شعبان',
      'رمضان',
      'شوال',
      'ذو القعدة',
      'ذو الحجة',
    ];

    final hDay = hijri['day']!;
    final hMonth = hijriMonths[(hijri['month']! - 1).clamp(0, 11)];
    final hYear = hijri['year']!;

    String two(int n) => n.toString().padLeft(2, '0');
    final gregStr = '${now.year}/${two(now.month)}/${two(now.day)}م';

    return '$dayName  •  $hDay $hMonth ${hYear}هـ  •  $gregStr';
  }

  /// صيغة التاريخ والوقت الجاهزة للإدراج داخل المحرر
  static String getInsertableDateTimeString() {
    final now = DateTime.now();
    final header = getHijriAndGregorianHeaderDate(now);
    int hour = now.hour;
    final period = hour >= 12 ? 'م' : 'ص';
    hour = hour % 12;
    if (hour == 0) hour = 12;
    final min = now.minute.toString().padLeft(2, '0');
    return '📅 $header — $hour:$min $period';
  }

  /// خوارزمية تحويل التاريخ الميلادي إلى هجري بدقة عالية
  static Map<String, int> _gregorianToHijri(int year, int month, int day) {
    int m = month;
    int y = year;
    if (m < 3) {
      y -= 1;
      m += 12;
    }
    int a = (y / 100).floor();
    int b = 2 - a + (a / 4).floor();
    if (y < 1583) b = 0;
    if (y == 1582) {
      if (m > 10) b = -10;
      if (m == 10) {
        b = 0;
        if (day > 4) b = -10;
      }
    }

    int jd = (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524;

    double iyear = 10631.0 / 30.0;
    int epochAstro = 1948084;
    double shift1 = 8.01 / 60.0;

    int z = jd - epochAstro;
    int cyc = (z / 10631.0).floor();
    z = z - 10631 * cyc;
    int j = ((z - shift1) / iyear).floor();
    int iy = 30 * cyc + j;
    z = z - (j * iyear + shift1).floor();
    int im = ((z + 28.5001) / 29.5).floor();
    if (im == 13) im = 12;
    int id = z - (29.5001 * im - 29).floor();

    return {
      'day': id.clamp(1, 30),
      'month': im.clamp(1, 12),
      'year': iy,
    };
  }

  static bool containsSmartMatch(String sourceText, String query) =>
      smartContains(sourceText, query);

  static String extractSearchSnippet(String content, String query, {int radius = 48}) =>
      extractSmartSnippet(content, query, radius: radius);

  static String getHeaderDateString([DateTime? dateTime]) =>
      getHijriAndGregorianHeaderDate(dateTime);

  static String getFormattedHijriAndGregorianNow() =>
      getInsertableDateTimeString();

  static String toggleArabicIndicAndWesternDigits(String text) =>
      toggleArabicWesternNumbers(text);

  static NumberCalculationResult? calculateNumbersInText(String text) {
    final lines = text.split('\n');
    double sum = 0.0;
    int count = 0;
    final numRegex = RegExp(r'[-+]?\d+(?:[.,]\d+)?');

    for (final rawLine in lines) {
      final t = rawLine.trim();
      if (t == '────────────────────' || t.startsWith('💰 الإجمالي:') || t.startsWith('الإجمالي:')) {
        continue;
      }
      final westernLine = _toWesternDigitsOnly(t);
      if (westernLine.isEmpty) continue;
      final withoutListIndex = westernLine.replaceFirst(RegExp(r'^\d+\s*[-.)]\s*'), '');
      final matches = numRegex.allMatches(withoutListIndex);
      for (final m in matches) {
        final token = m.group(0)!.replaceAll(',', '');
        final value = double.tryParse(token);
        if (value != null) {
          sum += value;
          count++;
        }
      }
    }
    if (count == 0) return null;
    final formatted = _formatNumberWithCommas(sum);
    return NumberCalculationResult(
      count: count,
      sum: sum,
      formattedSum: formatted,
      formattedReport: '────────────────────\nالإجمالي: $formatted   ($count عنصر)',
    );
  }

  static String _toArabicIndicDigits(int num) {
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return num.toString().split('').map((d) {
      final idx = int.tryParse(d);
      return idx != null ? ar[idx] : d;
    }).join();
  }

  /// استمرار ذكي للقوائم (الرقمية والنقطية والمهام) عند الضغط على Enter،
  /// وإلغاء التنسيق وتحويل السطر لسطر عادي عند الضغط على Enter مرة ثانية على سطر فارغ.
  static Map<String, dynamic>? handleSmartListOnEnter({
    required String prevText,
    required String currText,
    required int cursorOffset,
  }) {
    if (currText.length != prevText.length + 1) return null;
    if (cursorOffset <= 0 || cursorOffset > currText.length) return null;
    if (currText[cursorOffset - 1] != '\n') return null;
    if (currText.substring(0, cursorOffset - 1) + currText.substring(cursorOffset) != prevText) {
      return null;
    }

    final prevNewlineIdx = cursorOffset >= 2 ? currText.lastIndexOf('\n', cursorOffset - 2) : -1;
    final prevLineStart = prevNewlineIdx == -1 ? 0 : prevNewlineIdx + 1;
    final prevLine = currText.substring(prevLineStart, cursorOffset - 1);

    // 1. القائمة الرقمية (1. أو ١. أو 1- أو 1))
    final numMatch = RegExp(r'^(\s*)([0-9\u0660-\u0669]+)([.)-]+\s+)(.*)$').firstMatch(prevLine);
    if (numMatch != null) {
      final indent = numMatch.group(1)!;
      final numStr = numMatch.group(2)!;
      final sep = numMatch.group(3)!;
      final body = numMatch.group(4)!;
      if (body.trim().isEmpty) {
        final newText = currText.substring(0, prevLineStart) + currText.substring(cursorOffset);
        return {'text': newText, 'cursor': prevLineStart};
      }
      final currentNum = int.tryParse(_toWesternDigitsOnly(numStr)) ?? 1;
      final nextNum = currentNum + 1;
      final isArabicDigits = RegExp(r'[\u0660-\u0669]').hasMatch(numStr);
      final nextNumStr = isArabicDigits ? _toArabicIndicDigits(nextNum) : nextNum.toString();
      final prefix = '$indent$nextNumStr$sep';
      final newText = currText.substring(0, cursorOffset) + prefix + currText.substring(cursorOffset);
      return {'text': newText, 'cursor': cursorOffset + prefix.length};
    }

    // 2. القائمة النقطية (• أو -) مع استثناء الفواصل السطرية (--- / ───)
    final trimmedPrev = prevLine.trim();
    if (!trimmedPrev.startsWith('---') && !trimmedPrev.startsWith('───')) {
      final bulletMatch = RegExp(r'^(\s*)([•▪●\-])(\s+)(.*)$').firstMatch(prevLine);
      if (bulletMatch != null) {
        final indent = bulletMatch.group(1)!;
        final bullet = bulletMatch.group(2)!;
        final sp = bulletMatch.group(3)!;
        final body = bulletMatch.group(4)!;
        if (body.trim().isEmpty) {
          final newText = currText.substring(0, prevLineStart) + currText.substring(cursorOffset);
          return {'text': newText, 'cursor': prevLineStart};
        }
        final prefix = '$indent$bullet$sp';
        final newText = currText.substring(0, cursorOffset) + prefix + currText.substring(cursorOffset);
        return {'text': newText, 'cursor': cursorOffset + prefix.length};
      }
    }

    // 3. قائمة المهام النصية (☐ / ☑ / [ ] / [x])
    final checkMatch = RegExp(r'^(\s*)(☐|☑|\[ \]|\[x\]|\[X\])(\s+)(.*)$').firstMatch(prevLine);
    if (checkMatch != null) {
      final indent = checkMatch.group(1)!;
      final body = checkMatch.group(4)!;
      if (body.trim().isEmpty) {
        final newText = currText.substring(0, prevLineStart) + currText.substring(cursorOffset);
        return {'text': newText, 'cursor': prevLineStart};
      }
      final prefix = '$indent☐ ';
      final newText = currText.substring(0, cursorOffset) + prefix + currText.substring(cursorOffset);
      return {'text': newText, 'cursor': cursorOffset + prefix.length};
    }

    return null;
  }

  /// تحويل التحديد (سطر أو عدة أسطر) إلى قائمة رقمية أو نقطية مع الحفاظ الكامل على البيانات
  static Map<String, dynamic> applyListFormattingToSelection(
    String fullText,
    int selectionStart,
    int selectionEnd, {
    required bool numbered,
  }) {
    final safeStart = selectionStart.clamp(0, fullText.length);
    final safeEnd = selectionEnd.clamp(safeStart, fullText.length);
    final hasRange = safeEnd > safeStart;

    final int blockStart = safeStart == 0 ? 0 : (fullText.lastIndexOf('\n', safeStart - 1) + 1);
    final int searchEnd = (hasRange && fullText[safeEnd - 1] == '\n') ? safeEnd - 1 : safeEnd;
    final int nextNl = fullText.indexOf('\n', searchEnd);
    final int blockEnd = nextNl == -1 ? fullText.length : nextNl;

    final block = fullText.substring(blockStart, blockEnd);
    final lines = block.split('\n');

    int detectNextNumberAbove() {
      if (blockStart == 0) return 1;
      final beforeBlock = fullText.substring(0, blockStart).split('\n');
      for (int i = beforeBlock.length - 1; i >= 0; i--) {
        final t = _toWesternDigitsOnly(beforeBlock[i].trim());
        if (t.isEmpty) continue;
        final m = RegExp(r'^(\d+)\s*[.)-]+\s+').firstMatch(t);
        if (m != null) {
          return (int.tryParse(m.group(1)!) ?? 0) + 1;
        }
        break;
      }
      return 1;
    }

    // حالة المؤشر على سطر فارغ تماماً بدون تحديد
    if (!hasRange && block.trim().isEmpty) {
      final prefix = numbered ? '${detectNextNumberAbove()}. ' : '• ';
      final newText = fullText.substring(0, safeStart) + prefix + fullText.substring(safeEnd);
      final pos = safeStart + prefix.length;
      return {
        'text': newText,
        'selStart': pos,
        'selEnd': pos,
        'cursor': pos,
      };
    }

    final numLineRx = RegExp(r'^(\s*)([0-9\u0660-\u0669]+\s*[.)-]+\s+)(.*)$');
    final bulletLineRx = RegExp(r'^(\s*)([•▪●\-]\s+)(.*)$');
    final nonEmptyLines = lines.where((l) => l.trim().isNotEmpty).toList();

    final bool allAlreadyFormatted = nonEmptyLines.isNotEmpty &&
        nonEmptyLines.every((l) => numbered ? numLineRx.hasMatch(l) : bulletLineRx.hasMatch(l));

    final List<String> formattedLines = [];
    int counter = (!hasRange && lines.length == 1) ? detectNextNumberAbove() : 1;

    for (final line in lines) {
      if (line.trim().isEmpty) {
        formattedLines.add(line);
        continue;
      }

      if (allAlreadyFormatted) {
        final m = (numbered ? numLineRx : bulletLineRx).firstMatch(line);
        formattedLines.add(m != null ? '${m.group(1)!}${m.group(3)!}' : line);
      } else if (numbered) {
        final mNum = numLineRx.firstMatch(line);
        final mBul = bulletLineRx.firstMatch(line);
        String indent = '';
        String body = line;
        if (mNum != null) {
          indent = mNum.group(1)!;
          body = mNum.group(3)!;
        } else if (mBul != null) {
          indent = mBul.group(1)!;
          body = mBul.group(3)!;
        } else {
          final mLead = RegExp(r'^(\s*)(.*)$').firstMatch(line);
          indent = mLead?.group(1) ?? '';
          body = mLead?.group(2) ?? line;
        }
        formattedLines.add('$indent${counter++}. $body');
      } else {
        final mBul = bulletLineRx.firstMatch(line);
        final mNum = numLineRx.firstMatch(line);
        String indent = '';
        String body = line;
        if (mBul != null) {
          indent = mBul.group(1)!;
          body = mBul.group(3)!;
        } else if (mNum != null) {
          indent = mNum.group(1)!;
          body = mNum.group(3)!;
        } else {
          final mLead = RegExp(r'^(\s*)(.*)$').firstMatch(line);
          indent = mLead?.group(1) ?? '';
          body = mLead?.group(2) ?? line;
        }
        formattedLines.add('$indent• $body');
      }
    }

    final formattedBlock = formattedLines.join('\n');
    final newText = fullText.substring(0, blockStart) + formattedBlock + fullText.substring(blockEnd);
    final newStart = hasRange ? blockStart : blockStart + formattedBlock.length;
    final newEnd = blockStart + formattedBlock.length;

    return {
      'text': newText,
      'selStart': newStart,
      'selEnd': newEnd,
      'cursor': newEnd,
    };
  }

  /// إدراج تعداد رقمي متسلسل عند موضع المؤشر أو تحويل الأسطر المحددة
  static Map<String, dynamic> insertNumberedListAtCursor(
    String fullText,
    int cursorStart,
    int cursorEnd,
  ) {
    return applyListFormattingToSelection(
      fullText,
      cursorStart,
      cursorEnd,
      numbered: true,
    );
  }

  static List<RuknChecklistItem> parseChecklistItems(String content) {
    final lines = content.split('\n');
    final items = <RuknChecklistItem>[];
    for (final rawLine in lines) {
      final raw = rawLine.trim();
      if (raw.isEmpty) continue;
      bool done = false;
      String text = raw;
      if (raw.startsWith('☑ ')) {
        done = true;
        text = raw.substring(2).trim();
      } else if (raw.startsWith('[x] ') || raw.startsWith('[X] ')) {
        done = true;
        text = raw.substring(4).trim();
      } else if (raw.startsWith('☐ ')) {
        done = false;
        text = raw.substring(2).trim();
      } else if (raw.startsWith('[ ] ')) {
        done = false;
        text = raw.substring(4).trim();
      } else if (raw.startsWith('- ') || raw.startsWith('• ')) {
        done = false;
        text = raw.substring(2).trim();
      }
      if (text.isNotEmpty) {
        items.add(RuknChecklistItem(text: text, done: done));
      }
    }
    return items;
  }

  static String serializeChecklistItems(List<RuknChecklistItem> items) {
    return items.map((e) => '${e.done ? '☑' : '☐'} ${e.text}').join('\n');
  }

}
