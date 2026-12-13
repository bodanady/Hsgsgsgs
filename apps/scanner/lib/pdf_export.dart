import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// فلاتر تنضيف الصفحة
enum PageFilter {
  original('أصلي'),
  enhance('تحسين'),
  gray('رمادي'),
  bw('أبيض وأسود');

  final String label;
  const PageFilter(this.label);
}

/// جودة التصدير: بتتحكم في أبعاد الصورة وضغط JPEG وبالتالي حجم الـ PDF
enum ExportQuality {
  high('عالية', 2200, 85),
  medium('متوسطة', 1600, 72),
  small('حجم صغير', 1200, 58);

  final String label;
  final int maxDimension;
  final int jpegQuality;
  const ExportQuality(this.label, this.maxDimension, this.jpegQuality);
}

class _ProcessArgs {
  final String path;
  final PageFilter filter;
  final int maxDimension;
  final int jpegQuality;
  final int rotation; // درجات: 0 / 90 / 180 / 270
  const _ProcessArgs(
      this.path, this.filter, this.maxDimension, this.jpegQuality, this.rotation);
}

Uint8List _processPage(_ProcessArgs args) {
  final bytes = File(args.path).readAsBytesSync();
  var image = img.decodeImage(bytes);
  if (image == null) return bytes;

  if (args.rotation != 0) {
    image = img.copyRotate(image, angle: args.rotation);
  }

  switch (args.filter) {
    case PageFilter.original:
      break;
    case PageFilter.enhance:
      image = img.adjustColor(image, contrast: 1.15, brightness: 1.04);
      image = img.convolution(image,
          filter: [0, -1, 0, -1, 5, -1, 0, -1, 0]);
      break;
    case PageFilter.gray:
      image = img.grayscale(image);
      image = img.adjustColor(image, contrast: 1.12, brightness: 1.03);
      break;
    case PageFilter.bw:
      image = img.grayscale(image);
      image = img.adjustColor(image, contrast: 1.35, brightness: 1.08);
      break;
  }

  final longest =
      image.width > image.height ? image.width : image.height;
  if (longest > args.maxDimension) {
    image = image.width >= image.height
        ? img.copyResize(image, width: args.maxDimension)
        : img.copyResize(image, height: args.maxDimension);
  }

  return img.encodeJpg(image, quality: args.jpegQuality);
}

/// توليد PDF من صفحات المستند وحفظه في [outputPath]، ويرجع حجم الملف
Future<int> exportPdf({
  required List<String> pagePaths,
  required List<int> rotations,
  required PageFilter filter,
  required ExportQuality quality,
  required String outputPath,
  void Function(int done, int total)? onProgress,
}) async {
  final pdf = pw.Document();
  for (var i = 0; i < pagePaths.length; i++) {
    final jpeg = await compute(
      _processPage,
      _ProcessArgs(pagePaths[i], filter, quality.maxDimension,
          quality.jpegQuality, rotations[i]),
    );
    final image = pw.MemoryImage(jpeg);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(
          child: pw.Image(image, fit: pw.BoxFit.contain),
        ),
      ),
    );
    onProgress?.call(i + 1, pagePaths.length);
  }
  final bytes = await pdf.save();
  await File(outputPath).writeAsBytes(bytes);
  return bytes.length;
}

/// تدوير صورة صفحة وحفظها مكانها
Future<void> rotatePageFile(String path) async {
  await compute(_rotateInPlace, path);
}

void _rotateInPlace(String path) {
  final bytes = File(path).readAsBytesSync();
  final image = img.decodeImage(bytes);
  if (image == null) return;
  final rotated = img.copyRotate(image, angle: 90);
  File(path).writeAsBytesSync(img.encodeJpg(rotated, quality: 90));
}
