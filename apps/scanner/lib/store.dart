import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// مستند محفوظ: مجلد فيه صور الصفحات + ملف بيانات،
/// والـ PDF بيتولد عند التصدير عشان تقدر تعدل في أي وقت.
class ScanDocument {
  final String id;
  String name;
  final DateTime createdAt;
  final List<String> pages; // أسماء ملفات الصور داخل مجلد المستند

  ScanDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.pages,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'pages': pages,
      };

  factory ScanDocument.fromJson(Map<String, dynamic> json) => ScanDocument(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        pages: (json['pages'] as List).cast<String>(),
      );
}

class DocumentStore {
  Directory? _root;

  Future<Directory> _docsDir() async {
    if (_root != null) return _root!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/documents');
    if (!await dir.exists()) await dir.create(recursive: true);
    _root = dir;
    return dir;
  }

  Future<Directory> docDir(String id) async {
    final root = await _docsDir();
    final dir = Directory('${root.path}/$id');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<List<ScanDocument>> loadAll() async {
    final root = await _docsDir();
    final docs = <ScanDocument>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final meta = File('${entry.path}/meta.json');
      if (!await meta.exists()) continue;
      try {
        final json =
            jsonDecode(await meta.readAsString()) as Map<String, dynamic>;
        docs.add(ScanDocument.fromJson(json));
      } catch (_) {
        // ملف بيانات تالف، نتجاهله
      }
    }
    docs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return docs;
  }

  Future<void> save(ScanDocument doc) async {
    final dir = await docDir(doc.id);
    await File('${dir.path}/meta.json')
        .writeAsString(jsonEncode(doc.toJson()));
  }

  Future<ScanDocument> create(String name, List<String> imagePaths) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final dir = await docDir(id);
    final pages = <String>[];
    for (var i = 0; i < imagePaths.length; i++) {
      final fileName = 'page_${i.toString().padLeft(4, '0')}.jpg';
      await File(imagePaths[i]).copy('${dir.path}/$fileName');
      pages.add(fileName);
    }
    final doc = ScanDocument(
      id: id,
      name: name,
      createdAt: DateTime.now(),
      pages: pages,
    );
    await save(doc);
    return doc;
  }

  /// إضافة صفحات جديدة لآخر مستند موجود (مفيد للكتب على أجزاء)
  Future<void> appendPages(ScanDocument doc, List<String> imagePaths) async {
    final dir = await docDir(doc.id);
    var next = doc.pages.length;
    for (final path in imagePaths) {
      final fileName = 'page_${next.toString().padLeft(4, '0')}.jpg';
      await File(path).copy('${dir.path}/$fileName');
      doc.pages.add(fileName);
      next++;
    }
    await save(doc);
  }

  Future<void> delete(ScanDocument doc) async {
    final dir = await docDir(doc.id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<String> pagePath(ScanDocument doc, String pageFile) async {
    final dir = await docDir(doc.id);
    return '${dir.path}/$pageFile';
  }

  Future<int> totalSize(ScanDocument doc) async {
    final dir = await docDir(doc.id);
    var size = 0;
    for (final page in doc.pages) {
      final f = File('${dir.path}/$page');
      if (await f.exists()) size += await f.length();
    }
    return size;
  }
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes بايت';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} كيلوبايت';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميجا';
}
