import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';

Future<Uint8List> toWebp(XFile file) async {
  final bytes = await FlutterImageCompress.compressWithList(
    await file.readAsBytes(),
    minWidth: 1440,
    minHeight: 1440,
    format: CompressFormat.webp,
    quality: 82,
    keepExif: false,
  );
  if (bytes.length < 12 || String.fromCharCodes(bytes, 8, 12) != 'WEBP') throw const FormatException('تعذّر تحويل الصورة');
  return bytes;
}
