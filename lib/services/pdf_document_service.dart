
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

class SavedDocument {
  final String id;
  final String title;
  final String type;
  final String path;
  final String createdAt;

  const SavedDocument({
    required this.id,
    required this.title,
    required this.type,
    required this.path,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'path': path,
        'createdAt': createdAt,
      };

  factory SavedDocument.fromJson(Map<String, dynamic> m) {
    return SavedDocument(
      id: '${m['id'] ?? ''}',
      title: '${m['title'] ?? ''}',
      type: '${m['type'] ?? ''}',
      path: '${m['path'] ?? ''}',
      createdAt: '${m['createdAt'] ?? ''}',
    );
  }
}

class _RasterText {
  final Uint8List bytes;
  final double width;
  final double height;

  const _RasterText({
    required this.bytes,
    required this.width,
    required this.height,
  });
}

class PdfDocumentService {
  static const String _archiveKey = 'somiti_saved_documents_v1';

  static const double _rasterScale = 3.0;

  static const PdfColor _navy = PdfColor.fromInt(0xFF102A4C);
  static const PdfColor _gold = PdfColor.fromInt(0xFFD0A522);

  static String _safe(String value) {
    return value
        .replaceAll(RegExp(r'[^\w\-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  /// Flutter TextPainter দিয়ে বাংলা লেখা রেন্ডার করা হয়।
  /// এতে বাংলা যুক্তাক্ষর, কার-ফলা ও মাত্রা সঠিকভাবে দেখানোর সুযোগ থাকে।
  /// PDF-এ সরাসরি বাংলা ফন্ট ব্যবহার না করে লেখা PNG হিসেবে যুক্ত হয়।
  static Future<_RasterText> _renderText(
    String text, {
    double fontSize = 12,
    double maxWidth = 450,
    Color color = Colors.black,
    FontWeight fontWeight = FontWeight.normal,
    double lineHeight = 1.35,
    TextAlign textAlign = TextAlign.left,
  }) async {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamilyFallback: const [
            'Noto Sans Bengali',
            'Noto Serif Bengali',
            'Noto Sans',
            'sans-serif',
          ],
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          height: lineHeight,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    );

    painter.layout(maxWidth: maxWidth);

    final logicalWidth = maxWidth;
    final logicalHeight = painter.height.ceilToDouble().clamp(1.0, 10000.0);

    final pixelWidth = (logicalWidth * _rasterScale).ceil();
    final pixelHeight = (logicalHeight * _rasterScale).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(
        0,
        0,
        pixelWidth.toDouble(),
        pixelHeight.toDouble(),
      ),
    );

    canvas.scale(_rasterScale);
    painter.paint(canvas, ui.Offset.zero);

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelWidth, pixelHeight);
    final byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );

    image.dispose();
    picture.dispose();
    painter.dispose();

    if (byteData == null) {
      throw Exception('লেখার ছবি তৈরি করা যায়নি');
    }

    return _RasterText(
      bytes: byteData.buffer.asUint8List(),
      width: logicalWidth,
      height: logicalHeight,
    );
  }

  static pw.Widget _rasterWidget(
    _RasterText text, {
    double? width,
    double? height,
    pw.BoxFit fit = pw.BoxFit.contain,
  }) {
    return pw.Image(
      pw.MemoryImage(text.bytes),
      width: width ?? text.width,
      height: height ?? text.height,
      fit: fit,
    );
  }


  /// স্ক্রিনশট-স্টাইল সদস্য/সংগঠন স্টেটমেন্ট
  ///
  /// ■ সম্পূর্ণ (সব মাস) ডাউনলোড:
  ///   কলাম: মাসের নাম | জমা | খরচ | আয় | বিনিয়োগ
  ///   সারাংশ: মোট জমা, মোট খরচ, মোট আয়, মোট বিনিয়োগ, মোট অবশিষ্ট
  ///
  /// ■ একক মাস ডাউনলোড:
  ///   বিস্তারিত: তারিখ | বিবরণ | জমা | খরচ | আয় | বিনিয়োগ
  ///   সারাংশ: সেই মাসের হিসাব + অবশিষ্ট
  static Future<Uint8List> _buildBankStyleStatement({
    required String title,
    required List<List<String>> rows,
    String? note,
  }) async {
    final meta = <String, String>{};
    final ledger = <List<String>>[];

    for (final row in rows) {
      if (row.isEmpty) continue;

      // 5+ column ledger: date, desc, debit/খরচ, credit/জমা, balance
      // optionally extra cols for income / investment if caller sends them
      if (row.length >= 5) {
        ledger.add(List<String>.from(row.map((e) => '$e')));
        continue;
      }

      if (row.length >= 2) {
        final key = row[0].trim();
        final val = row[1].trim();
        const metaKeys = {
          'সদস্যের নাম',
          'সদস্য নাম',
          'সদস্য নম্বর',
          'সদস্য আইডি',
          'মোবাইল',
          'সময়কাল',
          'হিসাবের ধরন',
          'প্রতিবেদন তারিখ',
          'মোট জমা',
          'মোট সঞ্চয়',
          'সঞ্চয়',
          'মোট খরচ',
          'মোট উত্তোলন',
          'মোট ব্যয়',
          'মোট আয়',
          'মোট বিনিয়োগ',
          'বিনিয়োগ',
          'মোট আদায়',
          'আদায়',
          'বর্তমান ব্যালেন্স',
          'মোট অবশিষ্ট',
          'অবশিষ্ট',
          'অবশিষ্ট টাকা',
          'বকেয়া',
          'লেনদেনের সংখ্যা',
          'সদস্য সংখ্যা',
          'মোট লেনদেন',
          'নিট (জমা + আয় - ব্যয়)',
          'প্রতিবেদনের সময়কাল',
          'সংগঠনের নাম',
        };
        // যেকোনো "মোট ..." বা মেটা-কী বা : দিয়ে শেষ হওয়া কী → মেটা
        final cleanKey = key.replaceAll(':', '').trim();
        if (metaKeys.contains(key) ||
            metaKeys.contains(cleanKey) ||
            key.endsWith(':') ||
            cleanKey.startsWith('মোট ')) {
          meta[cleanKey] = val;
        } else {
          // Legacy 2-col → approximate ledger
          final left = key;
          final right = val;
          String date = '';
          String desc = left;
          if (left.contains('•')) {
            final p = left.split('•');
            date = p[0].trim();
            desc = p.length > 1 ? p.sublist(1).join('•').trim() : left;
          }
          String amount = right;
          if (right.contains('•')) {
            amount = right.split('•').first.trim();
          }
          final isOut = desc.contains('খরচ') ||
              desc.contains('ব্যয়') ||
              desc.contains('উত্তোলন') ||
              desc.toLowerCase().contains('expense');
          final isIncome = desc.contains('আয়') ||
              desc.toLowerCase().contains('income');
          final isInvest = desc.contains('বিনিয়োগ') ||
              desc.toLowerCase().contains('invest');

          // date, desc, খরচ, জমা, ব্যালেন্স, আয়, বিনিয়োগ
          ledger.add([
            date,
            desc,
            isOut ? amount : '-',
            (!isOut && !isIncome && !isInvest) ? amount : '-',
            '',
            isIncome ? amount : '-',
            isInvest ? amount : '-',
          ]);
        }
      }
    }

    String m(String a, [String b = '']) {
      if (meta[a] != null && meta[a]!.isNotEmpty) return meta[a]!;
      if (b.isNotEmpty && meta[b] != null && meta[b]!.isNotEmpty) {
        return meta[b]!;
      }
      return '—';
    }

    final memberName = m('সদস্যের নাম', 'সদস্য নাম');
    final orgName = m('সংগঠনের নাম');
    final memberPhone = m('মোবাইল');
    final memberId = m('সদস্য নম্বর', 'সদস্য আইডি');
    final period = m('সময়কাল', 'প্রতিবেদনের সময়কাল');
    final reportDate = m('প্রতিবেদন তারিখ');
    final memberCount = m('সদস্য সংখ্যা');
    final accountType = m('হিসাবের ধরন').isEmpty || m('হিসাবের ধরন') == '—'
        ? (title.contains('সংগঠন') ? 'সংগঠন হিসাব' : 'সদস্য হিসাব')
        : m('হিসাবের ধরন');

    final isMember = !title.contains('সংগঠন') &&
        !accountType.contains('সংগঠন');

    // অ্যাপের রিয়েল টোটাল — যে কী পাঠানো হয় সেটাই দেখায়
    final totalDeposit = m('মোট জমা');
    final totalSavings = meta.containsKey('মোট সঞ্চয়')
        ? m('মোট সঞ্চয়')
        : (meta.containsKey('সঞ্চয়') ? m('সঞ্চয়') : totalDeposit);
    final totalWithdraw = meta.containsKey('মোট খরচ')
        ? m('মোট খরচ')
        : (meta.containsKey('মোট উত্তোলন')
            ? m('মোট উত্তোলন')
            : m('মোট ব্যয়'));
    final totalIncome = m('মোট আয়');
    final totalInvest = meta.containsKey('মোট বিনিয়োগ')
        ? m('মোট বিনিয়োগ')
        : m('বিনিয়োগ');
    final totalCollection = meta.containsKey('মোট আদায়')
        ? m('মোট আদায়')
        : m('আদায়');
    // হোম পেজ কার্ডের মোট অবশিষ্ট
    final totalRemaining = meta.containsKey('মোট অবশিষ্ট')
        ? m('মোট অবশিষ্ট')
        : (meta.containsKey('অবশিষ্ট')
            ? m('অবশিষ্ট')
            : (meta.containsKey('অবশিষ্ট টাকা')
                ? m('অবশিষ্ট টাকা')
                : (meta.containsKey('বর্তমান ব্যালেন্স')
                    ? m('বর্তমান ব্যালেন্স')
                    : m('নিট (জমা + আয় - ব্যয়)'))));
    final overdueMeta = m('বকেয়া');

    final teal = PdfColor.fromInt(0xFF0B5F6B);
    final tealDark = PdfColor.fromInt(0xFF0A4A54);
    final soft = PdfColor.fromInt(0xFFF3F8F9);
    final line = PdfColor.fromInt(0xFFD5E3E6);
    final textDark = PdfColor.fromInt(0xFF1A2B2E);
    final textMuted = PdfColor.fromInt(0xFF5B6F74);
    final overdueBg = PdfColor.fromInt(0xFFFDECEC);
    final overdueText = const Color(0xFFB71C1C);

    Future<_RasterText> t(
      String s, {
      double size = 10,
      FontWeight w = FontWeight.normal,
      Color c = const Color(0xFF1A2B2E),
      double maxW = 500,
      TextAlign align = TextAlign.left,
    }) {
      return _renderText(
        s,
        fontSize: size,
        maxWidth: maxW,
        fontWeight: w,
        color: c,
        textAlign: align,
      );
    }

    // ---------- helpers: month key / label / amount ----------
    String _monthKey(String dateRaw, String desc) {
      final d = dateRaw.trim();
      if (d.isEmpty && desc.isEmpty) return 'অন্যান্য';

      final iso = RegExp(r'(\d{4})[-/](\d{1,2})');
      final m1 = iso.firstMatch(d);
      if (m1 != null) {
        return '${m1.group(1)}-${m1.group(2)!.padLeft(2, '0')}';
      }
      final dmy = RegExp(r'(\d{1,2})[-/](\d{1,2})[-/](\d{4})');
      final m2 = dmy.firstMatch(d);
      if (m2 != null) {
        return '${m2.group(3)}-${m2.group(2)!.padLeft(2, '0')}';
      }

      const banglaMonths = {
        'জানুয়ারি': '01',
        'জানুয়ারি': '01',
        'ফেব্রুয়ারি': '02',
        'ফেব্রুয়ারি': '02',
        'মার্চ': '03',
        'এপ্রিল': '04',
        'মে': '05',
        'জুন': '06',
        'জুলাই': '07',
        'আগস্ট': '08',
        'সেপ্টেম্বর': '09',
        'অক্টোবর': '10',
        'নভেম্বর': '11',
        'ডিসেম্বর': '12',
      };
      final combined = '$d $desc';
      for (final entry in banglaMonths.entries) {
        if (combined.contains(entry.key)) {
          final yMatch =
              RegExp(r'(২০\d{2}|19\d{2}|20\d{2})').firstMatch(combined);
          var y = DateTime.now().year.toString();
          if (yMatch != null) {
            y = yMatch
                .group(1)!
                .replaceAll('০', '0')
                .replaceAll('১', '1')
                .replaceAll('২', '2')
                .replaceAll('৩', '3')
                .replaceAll('৪', '4')
                .replaceAll('৫', '5')
                .replaceAll('৬', '6')
                .replaceAll('৭', '7')
                .replaceAll('৮', '8')
                .replaceAll('৯', '9');
          }
          return '$y-${entry.value}';
        }
      }
      if (d.length <= 20 && !d.contains(RegExp(r'\d{1,2}:\d{2}'))) {
        return d.isNotEmpty ? d : desc;
      }
      return d.isNotEmpty ? d : 'অন্যান্য';
    }

    String _monthLabel(String key) {
      final parts = key.split('-');
      if (parts.length == 2) {
        const names = {
          '01': 'জানুয়ারি',
          '02': 'ফেব্রুয়ারি',
          '03': 'মার্চ',
          '04': 'এপ্রিল',
          '05': 'মে',
          '06': 'জুন',
          '07': 'জুলাই',
          '08': 'আগস্ট',
          '09': 'সেপ্টেম্বর',
          '10': 'অক্টোবর',
          '11': 'নভেম্বর',
          '12': 'ডিসেম্বর',
        };
        final name = names[parts[1]] ?? parts[1];
        return '$name ${parts[0]}';
      }
      return key;
    }

    double _parseAmount(String raw) {
      if (raw.isEmpty || raw == '-' || raw == '—') return 0;
      final cleaned = raw
          .replaceAll('৳', '')
          .replaceAll('টাকা', '')
          .replaceAll(',', '')
          .replaceAll(' ', '')
          .replaceAll('−', '-')
          .trim();
      return double.tryParse(cleaned) ?? 0;
    }

    String _fmt(double v) => v > 0 ? v.toStringAsFixed(0) : '-';

    // Classify a ledger row into categories
    // Returns map: joma, khoroch, ay, biniyog
    Map<String, double> _classify(List<String> r) {
      final desc = r.length > 1 ? r[1] : '';
      final debit = r.length > 2 ? _parseAmount(r[2]) : 0; // খরচ side
      final credit = r.length > 3 ? _parseAmount(r[3]) : 0; // জমা side
      // optional extended cols
      final ayCol = r.length > 5 ? _parseAmount(r[5]) : 0;
      final invCol = r.length > 6 ? _parseAmount(r[6]) : 0;

      double joma = 0, khoroch = 0, ay = 0, biniyog = 0;

      final isIncome = desc.contains('আয়') ||
          desc.toLowerCase().contains('income') ||
          ayCol > 0;
      final isInvest = desc.contains('বিনিয়োগ') ||
          desc.toLowerCase().contains('invest') ||
          invCol > 0;
      final isOut = desc.contains('খরচ') ||
          desc.contains('ব্যয়') ||
          desc.contains('উত্তোলন') ||
          desc.toLowerCase().contains('expense');

      if (isInvest) {
        biniyog = (invCol > 0 ? invCol : (debit > 0 ? debit : credit)).toDouble();
      } else if (isIncome) {
        ay = (ayCol > 0 ? ayCol : (credit > 0 ? credit : debit)).toDouble();
      } else if (isOut || debit > 0) {
        khoroch = (debit > 0 ? debit : credit).toDouble();
      } else {
        joma = (credit > 0 ? credit : debit).toDouble();
      }

      // If extended cols already set, prefer them
      if (ayCol > 0) ay = ayCol.toDouble();
      if (invCol > 0) biniyog = invCol.toDouble();

      return {
        'joma': joma,
        'khoroch': khoroch,
        'ay': ay,
        'biniyog': biniyog,
      };
    }

    // ---------- aggregate by month ----------
    final monthOrder = <String>[];
    final monthJoma = <String, double>{};
    final monthKhoroch = <String, double>{};
    final monthAy = <String, double>{};
    final monthBiniyog = <String, double>{};
    final monthOverdue = <String, bool>{};

    for (final r in ledger) {
      final date = r.isNotEmpty ? r[0] : '';
      final desc = r.length > 1 ? r[1] : '';
      final key = _monthKey(date, desc);
      if (!monthOrder.contains(key)) monthOrder.add(key);

      final cat = _classify(r);
      monthJoma[key] = (monthJoma[key] ?? 0) + cat['joma']!;
      monthKhoroch[key] = (monthKhoroch[key] ?? 0) + cat['khoroch']!;
      monthAy[key] = (monthAy[key] ?? 0) + cat['ay']!;
      monthBiniyog[key] = (monthBiniyog[key] ?? 0) + cat['biniyog']!;

      final isOverdue = desc.contains('বকেয়া') ||
          desc.contains('বকেয়া') ||
          desc.toLowerCase().contains('due') ||
          desc.toLowerCase().contains('overdue');
      if (isOverdue) monthOverdue[key] = true;
    }

    final hasOverdueMeta = overdueMeta != '—' &&
        overdueMeta.isNotEmpty &&
        _parseAmount(overdueMeta) > 0;
    if (hasOverdueMeta && monthOrder.length == 1) {
      monthOverdue[monthOrder.first] = true;
    }

    // সম্পূর্ণ = একাধিক মাস  → মাস সারাংশ টেবিল
    // একক মাস / কম সারি → বিস্তারিত
    final isFullMultiMonth = monthOrder.length > 1;

    // ---------- brand / section labels ----------
    final brandTitle = await t(
      'বিনিয়োগ উদ্যোক্তা',
      size: 18,
      w: FontWeight.w800,
      c: const Color(0xFF0B5F6B),
      maxW: 320,
    );
    final brandSub = await t(
      'আজকের সঞ্চয়, আগামী দিনের উদ্যোগ',
      size: 8,
      c: const Color(0xFF5B6F74),
      maxW: 320,
    );
    final secInfo = await t(
      isMember ? 'সদস্যের তথ্য' : 'সংগঠনের তথ্য',
      size: 12,
      w: FontWeight.w800,
      c: const Color(0xFF0B5F6B),
      maxW: 240,
    );
    final secStmt = await t(
      'স্টেটমেন্টের তথ্য',
      size: 12,
      w: FontWeight.w800,
      c: const Color(0xFF0B5F6B),
      maxW: 240,
    );
    final secSummary = await t(
      'হিসাবের সারাংশ',
      size: 12,
      w: FontWeight.w800,
      c: const Color(0xFF0B5F6B),
      maxW: 500,
    );
    final noteTitle = await t(
      'নোট',
      size: 11,
      w: FontWeight.w800,
      c: const Color(0xFF0B5F6B),
      maxW: 200,
    );
    final noteBody = await t(
      note?.trim().isNotEmpty == true
          ? note!.trim()
          : (isMember
              ? 'এটি একটি স্বয়ংক্রিয়ভাবে তৈরি সদস্য স্টেটমেন্ট।\nধন্যবাদ, বিনিয়োগ উদ্যোক্তা পরিবার।'
              : 'এটি একটি স্বয়ংক্রিয়ভাবে তৈরি সংগঠন স্টেটমেন্ট।\nধন্যবাদ, বিনিয়োগ উদ্যোক্তা পরিবার।'),
      size: 9,
      c: const Color(0xFF5B6F74),
      maxW: 320,
    );
    final footer = await t(
      'একসাথে গড়ি সমৃদ্ধ ভবিষ্যৎ',
      size: 9,
      w: FontWeight.w600,
      c: const Color(0xFF0B5F6B),
      maxW: 400,
      align: TextAlign.center,
    );
    final scanLabel = await t(
      'Scan for App',
      size: 8,
      c: const Color(0xFF5B6F74),
      maxW: 80,
      align: TextAlign.center,
    );

    Future<List<pw.Widget>> metaLine(String label, String value) async {
      final a = await t(label, size: 9, c: const Color(0xFF5B6F74), maxW: 90);
      final b = await t(':  $value', size: 9, w: FontWeight.w600, maxW: 150);
      return [
        pw.Row(children: [
          _rasterWidget(a, width: 90, height: a.height),
          _rasterWidget(b, width: 150, height: b.height),
        ]),
        pw.SizedBox(height: 3),
      ];
    }

    // বাম মেটা
    final leftMeta = <pw.Widget>[];
    if (isMember) {
      leftMeta.addAll(await metaLine('সদস্যের নাম', memberName));
      leftMeta.addAll(await metaLine('মোবাইল নম্বর', memberPhone));
      leftMeta.addAll(await metaLine('সদস্য আইডি', memberId));
    } else {
      leftMeta.addAll(await metaLine(
        'সংগঠনের নাম',
        orgName != '—' ? orgName : (memberName != '—' ? memberName : title),
      ));
      leftMeta.addAll(await metaLine('সদস্য সংখ্যা', memberCount));
      leftMeta.addAll(await metaLine('মোবাইল নম্বর', memberPhone));
    }

    // ডান মেটা
    final rightMeta = <pw.Widget>[];
    rightMeta.addAll(await metaLine('হিসাবের ধরন', accountType));
    rightMeta.addAll(await metaLine('সময়কাল', period));
    rightMeta.addAll(await metaLine(
      'প্রতিবেদন তারিখ',
      reportDate == '—'
          ? DateTime.now().toIso8601String().split('T').first
          : reportDate,
    ));

    Future<pw.Widget> summaryLine(
      String label,
      String value, {
      bool bold = false,
    }) async {
      final a = await t(label, size: 10, c: const Color(0xFF5B6F74), maxW: 140);
      final b = await t(
        value.startsWith('৳') || value.startsWith('ট') || value == '—'
            ? value
            : '৳ $value',
        size: 11,
        w: bold ? FontWeight.w800 : FontWeight.w700,
        c: const Color(0xFF1A2B2E),
        maxW: 160,
      );
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(
          children: [
            _rasterWidget(a, width: 140, height: a.height),
            pw.Text(' :  ',
                style: pw.TextStyle(color: textMuted, fontSize: 10)),
            _rasterWidget(b, width: 160, height: b.height),
          ],
        ),
      );
    }

    // হিসাবের সারাংশ — অ্যাপের রিয়েল টোটাল
    // সঞ্চয়, খরচ, আয়, বিনিয়োগ, আদায়, অবশিষ্ট
    final sumWidgets = <pw.Widget>[
      await summaryLine('মোট সঞ্চয়', totalSavings),
      await summaryLine('মোট খরচ', totalWithdraw),
      await summaryLine('মোট আয়', totalIncome),
      await summaryLine('মোট বিনিয়োগ', totalInvest),
      await summaryLine('মোট আদায়', totalCollection),
      await summaryLine('মোট অবশিষ্ট', totalRemaining, bold: true),
    ];
    // জমা আলাদা থাকলে (সঞ্চয় থেকে ভিন্ন) দেখাও
    if (totalDeposit != '—' &&
        totalDeposit != totalSavings &&
        totalDeposit.isNotEmpty) {
      sumWidgets.insert(0, await summaryLine('মোট জমা', totalDeposit));
    }

    // ===================== TABLE =====================
    final tableChildren = <pw.TableRow>[];

    if (isFullMultiMonth) {
      // ----- সম্পূর্ণ: মাসের নাম | জমা | খরচ | আয় | বিনিয়োগ -----
      final hMonth =
          await t('মাসের নাম', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 100);
      final hJoma =
          await t('জমা (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70);
      final hKhoroch =
          await t('খরচ (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70);
      final hAy =
          await t('আয় (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70);
      final hInv =
          await t('বিনিয়োগ (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 80);

      tableChildren.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: teal),
          children: [
            for (final h in [hMonth, hJoma, hKhoroch, hAy, hInv])
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                child: _rasterWidget(h, width: h == hMonth ? 100.0 : 70.0, height: h.height),
              ),
          ],
        ),
      );

      for (var i = 0; i < monthOrder.length; i++) {
        final key = monthOrder[i];
        final isOverdue = monthOverdue[key] == true;
        final bg = isOverdue ? overdueBg : (i.isEven ? PdfColors.white : soft);
        final tc = isOverdue ? overdueText : const Color(0xFF1A2B2E);

        final cells = [
          await t(_monthLabel(key), size: 8.5, c: tc, maxW: 100),
          await t(_fmt(monthJoma[key] ?? 0), size: 8.5, c: tc, maxW: 70),
          await t(_fmt(monthKhoroch[key] ?? 0), size: 8.5, c: tc, maxW: 70),
          await t(_fmt(monthAy[key] ?? 0), size: 8.5, c: tc, maxW: 70),
          await t(_fmt(monthBiniyog[key] ?? 0), size: 8.5, c: tc, maxW: 80),
        ];

        tableChildren.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(color: bg),
            children: [
              for (var c = 0; c < 5; c++)
                pw.Padding(
                  padding:
                      const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: _rasterWidget(
                    cells[c],
                    width: c == 0 ? 100.0 : 70.0,
                    height: cells[c].height,
                  ),
                ),
            ],
          ),
        );
      }
    } else {
      // ----- একক মাস: তারিখ | বিবরণ | জমা | খরচ | আয় | বিনিয়োগ -----
      final hDate =
          await t('তারিখ', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70);
      final hDesc =
          await t('বিবরণ', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 140);
      final hJoma =
          await t('জমা (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60);
      final hKhoroch =
          await t('খরচ (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60);
      final hAy =
          await t('আয় (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60);
      final hInv =
          await t('বিনিয়োগ (৳)', size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70);

      tableChildren.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: teal),
          children: [
            for (final h in [hDate, hDesc, hJoma, hKhoroch, hAy, hInv])
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                child: _rasterWidget(
                  h,
                  width: h == hDesc ? 140.0 : (h == hDate ? 70.0 : 60.0),
                  height: h.height,
                ),
              ),
          ],
        ),
      );

      for (var i = 0; i < ledger.length; i++) {
        final r = ledger[i];
        final date = r.isNotEmpty ? r[0] : '';
        final desc = r.length > 1 ? r[1] : '';
        final cat = _classify(r);
        final isOverdue = desc.contains('বকেয়া') ||
            desc.contains('বকেয়া') ||
            desc.toLowerCase().contains('overdue') ||
            desc.toLowerCase().contains('due');
        final bg = isOverdue ? overdueBg : (i.isEven ? PdfColors.white : soft);
        final tc = isOverdue ? overdueText : const Color(0xFF1A2B2E);

        final cells = [
          await t(date.isEmpty ? '-' : date, size: 8, c: tc, maxW: 70),
          await t(desc.isEmpty ? '-' : desc, size: 8, c: tc, maxW: 140),
          await t(_fmt(cat['joma']!), size: 8, c: tc, maxW: 60),
          await t(_fmt(cat['khoroch']!), size: 8, c: tc, maxW: 60),
          await t(_fmt(cat['ay']!), size: 8, c: tc, maxW: 60),
          await t(_fmt(cat['biniyog']!), size: 8, c: tc, maxW: 70),
        ];

        tableChildren.add(
          pw.TableRow(
            decoration: pw.BoxDecoration(color: bg),
            children: [
              for (var c = 0; c < 6; c++)
                pw.Padding(
                  padding:
                      const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
                  child: _rasterWidget(
                    cells[c],
                    width: c == 1 ? 140.0 : (c == 0 ? 70.0 : 60.0),
                    height: cells[c].height,
                  ),
                ),
            ],
          ),
        );
      }
    }

    // নিচের মোট সারি (টেবিল ফুটার)
    final totalsLabel = await t(
      'মোট',
      size: 9,
      w: FontWeight.w800,
      c: Colors.white,
      maxW: 100,
    );

    if (isFullMultiMonth) {
      double tj = 0, tk = 0, ta = 0, tb = 0;
      for (final k in monthOrder) {
        tj += monthJoma[k] ?? 0;
        tk += monthKhoroch[k] ?? 0;
        ta += monthAy[k] ?? 0;
        tb += monthBiniyog[k] ?? 0;
      }
      final tCells = [
        totalsLabel,
        await t(_fmt(tj), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70),
        await t(_fmt(tk), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70),
        await t(_fmt(ta), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70),
        await t(_fmt(tb), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 80),
      ];
      tableChildren.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: tealDark),
          children: [
            for (var c = 0; c < 5; c++)
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                child: _rasterWidget(
                  tCells[c],
                  width: c == 0 ? 100.0 : 70.0,
                  height: tCells[c].height,
                ),
              ),
          ],
        ),
      );
    } else if (ledger.isNotEmpty) {
      double tj = 0, tk = 0, ta = 0, tb = 0;
      for (final r in ledger) {
        final cat = _classify(r);
        tj += cat['joma']!;
        tk += cat['khoroch']!;
        ta += cat['ay']!;
        tb += cat['biniyog']!;
      }
      final empty = await t('', size: 8, c: Colors.white, maxW: 70);
      final tCells = [
        empty,
        totalsLabel,
        await t(_fmt(tj), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60),
        await t(_fmt(tk), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60),
        await t(_fmt(ta), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 60),
        await t(_fmt(tb), size: 9, w: FontWeight.w800, c: Colors.white, maxW: 70),
      ];
      tableChildren.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: tealDark),
          children: [
            for (var c = 0; c < 6; c++)
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                child: _rasterWidget(
                  tCells[c],
                  width: c == 1 ? 140.0 : (c == 0 ? 70.0 : 60.0),
                  height: tCells[c].height,
                ),
              ),
          ],
        ),
      );
    }

    // সদস্যে নিচের ব্যালেন্স বার শুধু পাতলা লাইন
    final finalBalLabel = await t(
      'মোট অবশিষ্ট',
      size: 10,
      w: FontWeight.w800,
      c: Colors.white,
      maxW: 200,
    );
    final finalBalVal = await t(
      totalRemaining.startsWith('৳') ? totalRemaining : '৳ $totalRemaining',
      size: 11,
      w: FontWeight.w800,
      c: Colors.white,
      maxW: 120,
      align: TextAlign.right,
    );

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 28),
        build: (context) => [
          // Header
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Container(
                width: 36,
                height: 36,
                decoration: pw.BoxDecoration(
                  color: teal,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'BU',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _rasterWidget(brandTitle, width: 280, height: brandTitle.height),
                  pw.SizedBox(height: 2),
                  _rasterWidget(brandSub, width: 280, height: brandSub.height),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Container(height: 1.2, color: teal),
          pw.SizedBox(height: 14),

          // Info sections
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _rasterWidget(secInfo, width: 200, height: secInfo.height),
                    pw.SizedBox(height: 8),
                    ...leftMeta,
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _rasterWidget(secStmt, width: 200, height: secStmt.height),
                    pw.SizedBox(height: 8),
                    ...rightMeta,
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Summary
          _rasterWidget(secSummary, width: 300, height: secSummary.height),
          pw.SizedBox(height: 8),
          ...sumWidgets,
          pw.SizedBox(height: 12),

          // Table
          pw.Table(
            border: pw.TableBorder.all(color: line, width: 0.6),
            columnWidths: isFullMultiMonth
                ? {
                    0: const pw.FlexColumnWidth(1.6),
                    1: const pw.FlexColumnWidth(1.1),
                    2: const pw.FlexColumnWidth(1.1),
                    3: const pw.FlexColumnWidth(1.1),
                    4: const pw.FlexColumnWidth(1.2),
                  }
                : {
                    0: const pw.FlexColumnWidth(1.1),
                    1: const pw.FlexColumnWidth(2.0),
                    2: const pw.FlexColumnWidth(1.0),
                    3: const pw.FlexColumnWidth(1.0),
                    4: const pw.FlexColumnWidth(1.0),
                    5: const pw.FlexColumnWidth(1.1),
                  },
            children: tableChildren,
          ),

          // Final bar
          if (isMember)
            pw.Container(
              width: double.infinity,
              height: 2.5,
              decoration: pw.BoxDecoration(
                color: tealDark,
                borderRadius: const pw.BorderRadius.only(
                  bottomLeft: pw.Radius.circular(4),
                  bottomRight: pw.Radius.circular(4),
                ),
              ),
            )
          else
            pw.Container(
              width: double.infinity,
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: pw.BoxDecoration(
                color: tealDark,
                borderRadius: const pw.BorderRadius.only(
                  bottomLeft: pw.Radius.circular(6),
                  bottomRight: pw.Radius.circular(6),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _rasterWidget(
                      finalBalLabel, width: 180, height: finalBalLabel.height),
                  _rasterWidget(
                      finalBalVal, width: 120, height: finalBalVal.height),
                ],
              ),
            ),

          pw.SizedBox(height: 18),
          pw.Container(height: 1, color: line),
          pw.SizedBox(height: 12),

          // Note + QR
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 18,
                      height: 18,
                      decoration: pw.BoxDecoration(
                        color: teal,
                        shape: pw.BoxShape.circle,
                      ),
                      child: pw.Center(
                        child: pw.Text(
                          'i',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _rasterWidget(
                              noteTitle, width: 100, height: noteTitle.height),
                          pw.SizedBox(height: 4),
                          _rasterWidget(
                              noteBody, width: 300, height: noteBody.height),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Column(
                children: [
                  pw.Container(
                    width: 64,
                    height: 64,
                    padding: const pw.EdgeInsets.all(4),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: textDark, width: 1.2),
                    ),
                    child: pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: 'https://biniyoguddokta.github.io',
                      width: 56,
                      height: 56,
                      color: textDark,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  _rasterWidget(
                      scanLabel, width: 70, height: scanLabel.height),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 20),
          pw.Center(
            child: _rasterWidget(footer, width: 280, height: footer.height),
          ),
        ],
      ),
    );

    return doc.save();
  }


  static Future<Uint8List> _buildPdfBytes({
    required String title,
    required List<List<String>> rows,
    String? note,
    List<int>? attachmentImageBytes,
    String? attachmentLabel,
    bool premiumStatement = false,
  }) async {
    if (premiumStatement) {
      return _buildBankStyleStatement(
        title: title,
        rows: rows,
        note: note,
      );
    }

    const double pageContentWidth = 527;
    const double firstColumnWidth = 175;
    const double secondColumnWidth = pageContentWidth - firstColumnWidth;

    final doc = pw.Document();

    final heading = await _renderText(
      'বিনিয়োগ উদ্যোক্তা',
      fontSize: 22,
      maxWidth: 480,
      color: premiumStatement ? Colors.white : Colors.black,
      fontWeight: FontWeight.bold,
      textAlign: TextAlign.center,
    );

    final titleImage = await _renderText(
      title,
      fontSize: 16,
      maxWidth: 480,
      color: premiumStatement
          ? const Color(0xFFFFD76A)
          : Colors.black,
      fontWeight: FontWeight.bold,
      textAlign: TextAlign.center,
    );

    final footerText = await _renderText(
      'পৃষ্ঠা ১',
      fontSize: 8,
      maxWidth: 450,
      color: const Color(0xFF666666),
      textAlign: TextAlign.right,
    );

    final tableRows = <pw.TableRow>[];

    for (final row in rows) {
      final firstValue = row.isNotEmpty ? row[0] : '';
      final secondValue = row.length > 1 ? row[1] : '';

      final firstText = await _renderText(
        firstValue,
        fontSize: 10,
        maxWidth: firstColumnWidth - 16,
        fontWeight: FontWeight.bold,
      );

      final secondText = await _renderText(
        secondValue,
        fontSize: 10,
        maxWidth: secondColumnWidth - 16,
      );

      final rowHeight = [
        firstText.height,
        secondText.height,
      ].reduce((a, b) => a > b ? a : b);

      tableRows.add(
        pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              constraints: pw.BoxConstraints(minHeight: rowHeight + 16),
              child: _rasterWidget(
                firstText,
                width: firstColumnWidth - 16,
                height: firstText.height,
              ),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              constraints: pw.BoxConstraints(minHeight: rowHeight + 16),
              child: _rasterWidget(
                secondText,
                width: secondColumnWidth - 16,
                height: secondText.height,
              ),
            ),
          ],
        ),
      );
    }

    _RasterText? noteHeading;
    _RasterText? noteText;
    _RasterText? attachmentHeading;
    _RasterText? createdAtText;
    _RasterText? signatureLeft;
    _RasterText? signatureRight;
    _RasterText? disclaimer;

    if (note != null && note.trim().isNotEmpty) {
      noteHeading = await _renderText(
        'বিবরণ / শর্তাবলি',
        fontSize: 12,
        maxWidth: 450,
        fontWeight: FontWeight.bold,
      );

      noteText = await _renderText(
        note,
        fontSize: 10,
        maxWidth: 450,
      );
    }

    if (attachmentImageBytes != null &&
        attachmentImageBytes.isNotEmpty) {
      attachmentHeading = await _renderText(
        attachmentLabel ?? 'সংযুক্ত ছবি',
        fontSize: 12,
        maxWidth: 450,
        fontWeight: FontWeight.bold,
      );
    }

    createdAtText = await _renderText(
      'তৈরির সময়: ${DateTime.now().toLocal()}',
      fontSize: 9,
      maxWidth: 450,
      color: const Color(0xFF666666),
    );

    signatureLeft = await _renderText(
      'প্রস্তুতকারীর স্বাক্ষর: __________________',
      fontSize: 10,
      maxWidth: 230,
    );

    signatureRight = await _renderText(
      'গ্রহণকারীর স্বাক্ষর: __________________',
      fontSize: 10,
      maxWidth: 230,
    );

    disclaimer = await _renderText(
      'নোট: এটি অ্যাপ থেকে তৈরি নথি। অনুমোদন, স্বাক্ষর যাচাই বা সার্ভার রেকর্ডের প্রমাণ নয়।',
      fontSize: 8,
      maxWidth: 450,
      color: const Color(0xFF666666),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(34),
        footer: (context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pw.Text(
              'পৃষ্ঠা ${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfColors.grey700,
              ),
            ),
          );
        },
        build: (context) {
          final content = <pw.Widget>[];

          if (premiumStatement) {
            content.add(
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 12,
                ),
                decoration: const pw.BoxDecoration(
                  color: _navy,
                  border: pw.Border(
                    bottom: pw.BorderSide(
                      color: _gold,
                      width: 3,
                    ),
                  ),
                ),
                child: pw.Column(
                  children: [
                    _rasterWidget(
                      heading,
                      width: 480,
                      height: heading.height,
                    ),
                    pw.SizedBox(height: 5),
                    _rasterWidget(
                      titleImage,
                      width: 480,
                      height: titleImage.height,
                    ),
                  ],
                ),
              ),
            );
          } else {
            content.add(
              pw.Column(
                children: [
                  pw.Center(
                    child: _rasterWidget(
                      heading,
                      width: 480,
                      height: heading.height,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Center(
                    child: _rasterWidget(
                      titleImage,
                      width: 480,
                      height: titleImage.height,
                    ),
                  ),
                ],
              ),
            );
          }

          content.add(pw.SizedBox(height: 18));

          content.add(
            pw.Table(
              border: pw.TableBorder.all(
                color: premiumStatement
                    ? _gold
                    : PdfColors.grey400,
                width: .5,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(firstColumnWidth),
                1: const pw.FixedColumnWidth(secondColumnWidth),
              },
              children: tableRows,
            ),
          );

          if (noteHeading != null && noteText != null) {
            content.addAll([
              pw.SizedBox(height: 16),
              _rasterWidget(noteHeading),
              pw.SizedBox(height: 5),
              _rasterWidget(noteText),
            ]);
          }

          if (attachmentImageBytes != null &&
              attachmentImageBytes.isNotEmpty &&
              attachmentHeading != null) {
            content.addAll([
              pw.SizedBox(height: 18),
              _rasterWidget(attachmentHeading),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Image(
                  pw.MemoryImage(
                    Uint8List.fromList(attachmentImageBytes),
                  ),
                  width: 280,
                  height: 220,
                  fit: pw.BoxFit.contain,
                ),
              ),
            ]);
          }

          content.addAll([
            pw.SizedBox(height: 34),
            _rasterWidget(createdAtText!),
            pw.SizedBox(height: 34),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _rasterWidget(signatureLeft!),
                _rasterWidget(signatureRight!),
              ],
            ),
            pw.SizedBox(height: 18),
            _rasterWidget(disclaimer!),
          ]);

          return content;
        },
      ),
    );

    return doc.save();
  }

  static final Map<String, Uint8List> _memoryPdf = {};

  static Future<SavedDocument> create({
    required String type,
    required String title,
    required List<List<String>> rows,
    String? note,
    List<int>? attachmentImageBytes,
    String? attachmentLabel,
    bool premiumStatement = false,
  }) async {
    final bytes = await _buildPdfBytes(
      title: title,
      rows: rows,
      note: note,
      attachmentImageBytes: attachmentImageBytes,
      attachmentLabel: attachmentLabel,
      premiumStatement: premiumStatement,
    );

    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}';
    var path = '';

    if (!kIsWeb) {
      try {
        final base = await getApplicationDocumentsDirectory();
        final dir = Directory('${base.path}/somiti_documents/$type');
        await dir.create(recursive: true);
        final file = File('${dir.path}/${_safe(type)}_$id.pdf');
        await file.writeAsBytes(bytes, flush: true);
        path = file.path;
      } catch (_) {
        path = '';
      }
    }

    if (path.isEmpty) {
      path = 'memory://${_safe(type)}_$id.pdf';
      _memoryPdf[path] = Uint8List.fromList(bytes);
    }

    final item = SavedDocument(
      id: id,
      title: title,
      type: type,
      path: path,
      createdAt: now.toIso8601String(),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final all = prefs.getStringList(_archiveKey) ?? [];
      all.insert(0, jsonEncode(item.toJson()));
      await prefs.setStringList(_archiveKey, all);
    } catch (_) {}

    return item;
  }

  static Future<Uint8List> buildBytes({
    required String title,
    required List<List<String>> rows,
    String? note,
    bool premiumStatement = false,
  }) {
    return _buildPdfBytes(
      title: title,
      rows: rows,
      note: note,
      premiumStatement: premiumStatement,
    );
  }

  /// PDF-এর সব পৃষ্ঠা একত্র করে একটি লম্বা PNG তৈরি করে।
  static Future<void> exportLongPng({
    required String type,
    required String title,
    required List<List<String>> rows,
    String? note,
    bool premiumStatement = false,
  }) async {
    final pdfBytes = await _buildPdfBytes(
      title: title,
      rows: rows,
      note: note,
      premiumStatement: premiumStatement,
    );

    final rasters = await Printing.raster(
      pdfBytes,
      dpi: 96,
    ).toList();

    if (rasters.isEmpty) {
      throw Exception('স্টেটমেন্টের পৃষ্ঠা তৈরি হয়নি');
    }

    final decodedImages = <ui.Image>[];

    try {
      var width = 0;
      var totalHeight = 0;

      for (final raster in rasters) {
        final png = await raster.toPng();
        final codec = await ui.instantiateImageCodec(png);
        final frame = await codec.getNextFrame();

        decodedImages.add(frame.image);
        codec.dispose();

        if (frame.image.width > width) {
          width = frame.image.width;
        }

        totalHeight += frame.image.height;
      }

      final recorder = ui.PictureRecorder();

      final canvas = ui.Canvas(
        recorder,
        ui.Rect.fromLTWH(
          0,
          0,
          width.toDouble(),
          totalHeight.toDouble(),
        ),
      );

      canvas.drawColor(
        const ui.Color(0xFFFFFFFF),
        ui.BlendMode.src,
      );

      var top = 0.0;

      for (final page in decodedImages) {
        canvas.drawImage(
          page,
          ui.Offset(0, top),
          ui.Paint(),
        );

        top += page.height;
      }

      final picture = recorder.endRecording();
      final combined = await picture.toImage(width, totalHeight);

      final data = await combined.toByteData(
        format: ui.ImageByteFormat.png,
      );

      combined.dispose();
      picture.dispose();

      if (data == null) {
        throw Exception('PNG তৈরি করা যায়নি');
      }

      final filename =
          '${_safe(type)}_${DateTime.now().millisecondsSinceEpoch}.png';

      await Share.shareXFiles(
        [
          XFile.fromData(
            data.buffer.asUint8List(),
            mimeType: 'image/png',
            name: filename,
          ),
        ],
        text: title,
      );
    } finally {
      for (final image in decodedImages) {
        image.dispose();
      }
    }
  }

  static Future<List<SavedDocument>> list() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_archiveKey) ?? [];

    final documents = <SavedDocument>[];

    for (final item in saved) {
      try {
        final document = SavedDocument.fromJson(
          jsonDecode(item) as Map<String, dynamic>,
        );

        if (await File(document.path).exists()) {
          documents.add(document);
        }
      } catch (_) {
        // ভুল বা অসম্পূর্ণ archive entry বাদ দেওয়া হবে।
      }
    }

    return documents;
  }

  static Future<void> delete(SavedDocument document) async {
    final file = File(document.path);

    if (await file.exists()) {
      await file.delete();
    }

    final prefs = await SharedPreferences.getInstance();
    final all = prefs.getStringList(_archiveKey) ?? [];

    all.removeWhere((item) {
      try {
        final decoded = jsonDecode(item) as Map<String, dynamic>;
        return SavedDocument.fromJson(decoded).id == document.id;
      } catch (_) {
        return false;
      }
    });

    await prefs.setStringList(_archiveKey, all);
  }

  static Future<void> share(SavedDocument document) async {
    // Memory / web path
    if (document.path.startsWith('memory://')) {
      final bytes = _memoryPdf[document.path];
      if (bytes == null) {
        throw Exception('PDF ডেটা পাওয়া যায়নি। আবার চেষ্টা করুন।');
      }
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
            name: '${_safe(document.type)}_${document.id}.pdf',
          ),
        ],
        text: document.title,
      );
      return;
    }

    if (!kIsWeb) {
      final file = File(document.path);
      if (await file.exists()) {
        await Share.shareXFiles(
          [XFile(file.path)],
          text: document.title,
        );
        return;
      }
    }

    throw Exception('PDF ফাইল পাওয়া যায়নি।');
  }

  static Future<Uint8List?> _bytesOf(SavedDocument document) async {
    if (document.path.startsWith('memory://')) {
      return _memoryPdf[document.path];
    }
    if (!kIsWeb) {
      final file = File(document.path);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    }
    return null;
  }

  static Future<void> printDocument(SavedDocument document) async {
    final bytes = await _bytesOf(document);
    if (bytes == null) {
      throw Exception('PDF ফাইল পাওয়া যায়নি।');
    }
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> preview(SavedDocument document) async {
    final bytes = await _bytesOf(document);
    if (bytes == null) {
      // fallback share
      await share(document);
      return;
    }
    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (_) {
      await share(document);
    }
  }
}
