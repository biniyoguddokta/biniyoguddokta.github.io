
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

  static Future<Uint8List> _buildPdfBytes({
    required String title,
    required List<List<String>> rows,
    String? note,
    List<int>? attachmentImageBytes,
    String? attachmentLabel,
    bool premiumStatement = false,
  }) async {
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
  }) {
    return _buildPdfBytes(title: title, rows: rows, note: note);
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

  static Future<void> printDocument(SavedDocument document) async {
    final file = File(document.path);

    if (await file.exists()) {
      await Printing.layoutPdf(
        onLayout: (_) => file.readAsBytes(),
      );
    }
  }

  static Future<void> preview(SavedDocument document) async {
    final file = File(document.path);

    if (await file.exists()) {
      await Printing.layoutPdf(
        onLayout: (_) => file.readAsBytes(),
      );
    }
  }
}
