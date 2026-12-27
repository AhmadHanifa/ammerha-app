import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import '../../data/home_file.dart';
import 'work.dart';

Future<Uint8List> agreementPdf(Bag b) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
  final pdf = pw.Document();
  final lines = [
    'عمّرها   |   اتفاق الشغل رقم ${b['number']}   •   نسخة ${b['version']}',
    'صاحب البيت   ${b['customer_name']}',
    'مقدّم الخدمة   ${b['provider_name']}',
    'الاتفاق المعتمد',
    ...describe(b['terms']).split('\n'),
    'الإجمالي بالدولار   ${money(b['total'])}     المدفوع   ${money(b['paid'])}     المتبقي   ${money(b['total'] - b['paid'])}',
    'سجل القرارات من الأقدم للأحدث',
    for (final x in b['history']) ...[
      '${labels[x['type']]}   •   ${date(x['at'])}   •   ${x['by'] == 'pro' ? 'الفني' : 'صاحب البيت'}',
      ...describe(x).split('\n'),
      '${labels[x['decision']]}   •   ${date(x['decided'])}',
    ],
    'توثيق اتفاق الطرفين داخل التطبيق دون ضمان أو فحص هندسي.',
  ];
  pdf.addPage(
    pw.MultiPage(
      maxPages: 150,
      theme: pw.ThemeData.withFont(base: font),
      textDirection: pw.TextDirection.rtl,
      build: (_) => [
        for (final (i, line) in lines.indexed)
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(6),
            color: i == 0 ? PdfColors.teal900 : null,
            child: pw.Text(
              line,
              style: pw.TextStyle(
                font: font,
                fontSize: i == 0 ? 20 : 12,
                color: i == 0 ? PdfColors.white : PdfColors.teal900,
              ),
            ),
          ),
      ],
    ),
  );
  return pdf.save();
}

Future<Uint8List> achievement(Bag b, List<MediaItem> media) async {
  final finish = (b['history'] as List).firstWhere((x) => x['type'] == 'finish' && x['decision'] == 'approve');
  const green = Color(0xff20483d), gold = Color(0xffe5c589), cream = Color(0xfffcf8ee);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  void box(double x, double y, double w, double h, Color color, [double r = 0]) =>
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = color);
  void text(String s, double y, double size, Color color, {double x = 540, double width = 920}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'IBM Plex Sans Arabic', color: color, fontSize: size, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.rtl,
      ellipsis: '…',
      maxLines: 1,
    )..layout(maxWidth: width);
    tp.paint(canvas, Offset(x - tp.width / 2, y));
    tp.dispose();
  }

  box(0, 0, 1080, 1350, green);
  box(48, 48, 984, 1254, gold, 44);
  box(51, 51, 978, 1248, green, 42);
  text('عَمّرها', 88, 70, gold);
  text('بـطـاقـة إنـجـاز', 212, 68, cream);
  box(90, 350, 900, 580, cream, 28);
  text(b['provider_name'], 385, 50, green, width: 850);
  text('اتفاق موثّق   •   استلام مؤكّد من صاحب البيت', 483, 34, green);
  final chosen = [
    for (final key in ['before', 'after'])
      for (final m in media)
        if (m.id == finish[key] && m.url != null) (m, key),
  ];
  if (chosen.isEmpty) {
    box(495, 615, 90, 9, green);
    text('✓', 636, 94, green);
    text('تمّ التسليم  •  ${date(b['completed'])}', 800, 40, green);
  } else {
    for (final (i, pair) in chosen.indexed) {
      final response = await http.get(Uri.parse(pair.$1.url!)).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('image');
      final codec = await ui.instantiateImageCodec(response.bodyBytes, targetWidth: 800);
      final img = (await codec.getNextFrame()).image;
      final x = chosen.length == 1
          ? 140.0
          : i == 0
          ? 550.0
          : 120.0;
      final w = chosen.length == 1 ? 800.0 : 410.0;
      paintImage(canvas: canvas, rect: Rect.fromLTWH(x, 590, w, 255), image: img, fit: BoxFit.contain);
      text(pair.$2 == 'before' ? 'قبل' : 'بعد', 850, 30, green, x: x + w / 2);
      codec.dispose();
      img.dispose();
    }
  }
  final qr = QrImage(
    QrCode.fromData(
      data: 'https://ammerha-app.pages.dev/pro.html?id=${b['provider_id']}#${b['receipt']}',
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ),
  );
  final size = (256 / (qr.moduleCount + 8)).floorToDouble();
  box(105, 978, 256, 256, Colors.white, 14);
  final offset = (256 - qr.moduleCount * size) / 2;
  for (int i = 0; i < qr.moduleCount; i++) {
    for (int j = 0; j < qr.moduleCount; j++) {
      if (qr.isDark(i, j)) {
        box(105 + offset + size * j, 978 + offset + size * i, size, size, Colors.black);
      }
    }
  }
  text('AM • ${b['receipt'].toString().substring(0, 8).toUpperCase()}', 996, 43, gold, x: 674);
  text(date(b['completed']), 1080, 36, cream, x: 674);
  text('امسح الرمز لسجل الإنجازات', 1160, 31, cream, x: 674);
  final picture = recorder.endRecording();
  final image = await picture.toImage(1080, 1350);
  final result = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  image.dispose();
  picture.dispose();
  return result;
}

Future<void> shareWork(Bag b, List<MediaItem> media, bool card) async {
  final bytes = card ? await achievement(b, media) : await agreementPdf(b);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: card ? 'image/png' : 'application/pdf')],
      fileNameOverrides: [card ? 'Ammerha-${b['receipt']}.png' : 'Agreement-${b['number']}.pdf'],
    ),
  );
}
