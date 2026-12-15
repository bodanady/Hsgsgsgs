import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'pdf_export.dart';
import 'store.dart';

const _bg = Color(0xFF0B0F14);
const _surface = Color(0xFF161D27);
const _surface2 = Color(0xFF1D2735);
const _accent = Color(0xFF2FBF8F);
const _accent2 = Color(0xFF1E9E9A);
const _muted = Color(0xFF8FA3BF);

const _accentGradient = LinearGradient(
  colors: [_accent, _accent2],
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
);

/// دخول ناعم: ظهور تدريجي مع انزلاق خفيف، بتأخير حسب الترتيب
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 26 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// انتقال صفحات ناعم: انزلاق + ظهور
Route<T> smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(-0.06, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class ScannerApp extends StatelessWidget {
  const ScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'سكانر برو',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _accent,
          surface: _surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _bg,
          elevation: 0,
          centerTitle: true,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: _accent,
          foregroundColor: Colors.black,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: _surface2,
          selectedColor: _accent,
          labelStyle: const TextStyle(color: Colors.white),
          secondaryLabelStyle: const TextStyle(
              color: Colors.black, fontWeight: FontWeight.bold),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: _accent,
            side: const BorderSide(color: _accent),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomePage(),
      ),
    );
  }
}

/// تشغيل ماسح جوجل: اكتشاف حواف تلقائي + قص + فلاتر + إزالة ظل
Future<List<String>> runScanner() async {
  final options = DocumentScannerOptions(
    documentFormats: const {DocumentFormat.jpeg},
    mode: ScannerMode.full,
    pageLimit: 100,
    isGalleryImport: true,
  );
  final scanner = DocumentScanner(options: options);
  try {
    final result = await scanner.scanDocument();
    return result.images ?? [];
  } finally {
    scanner.close();
  }
}

/// بديل لو الماسح الذكي مش متاح على الجهاز: تصوير بالكاميرا أو اختيار من المعرض
Future<List<String>> fallbackCapture(BuildContext context, Object error) async {
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('الماسح الذكي مش شغال'),
        content: Text(
          'خدمات جوجل على جهازك مش قادرة تشغل الماسح دلوقتي.\n'
          'تقدر تصور الصفحات بالكاميرا العادية أو تختار صور من المعرض، '
          'والتطبيق هيحولها PDF بنفس الفلاتر.\n\n'
          'تفاصيل الخطأ: $error',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'gallery'),
              child: const Text('من المعرض')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'camera'),
              child: const Text('تصوير')),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return [];
  final picker = ImagePicker();
  if (choice == 'gallery') {
    final picked = await picker.pickMultiImage(imageQuality: 92);
    return picked.map((f) => f.path).toList();
  }
  final paths = <String>[];
  while (context.mounted) {
    final shot = await picker.pickImage(
        source: ImageSource.camera, imageQuality: 92);
    if (shot == null) break;
    paths.add(shot.path);
    if (!context.mounted) break;
    final more = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('اتصورت ${paths.length} صفحة'),
          content: const Text('تصور صفحة كمان ولا نخلص؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('خلاص')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('صفحة كمان')),
          ],
        ),
      ),
    );
    if (more != true) break;
  }
  return paths;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _store = DocumentStore();
  List<ScanDocument> _docs = [];
  final Map<String, int> _sizes = {};
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final docs = await _store.loadAll();
    final sizes = <String, int>{};
    for (final d in docs) {
      sizes[d.id] = await _store.totalSize(d);
    }
    if (!mounted) return;
    setState(() {
      _docs = docs;
      _sizes
        ..clear()
        ..addAll(sizes);
      _loading = false;
    });
  }

  Future<void> _scanNew() async {
    List<String> images;
    try {
      images = await runScanner();
    } catch (e) {
      if (!mounted) return;
      images = await fallbackCapture(context, e);
    }
    if (images.isEmpty || !mounted) return;
    final now = DateTime.now();
    final name =
        'مستند ${now.day}/${now.month}/${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    final doc = await _store.create(name, images);
    await _reload();
    if (mounted) _openDoc(doc);
  }

  void _openDoc(ScanDocument doc) {
    Navigator.push(
      context,
      smoothRoute(
        Directionality(
          textDirection: TextDirection.rtl,
          child: DocumentPage(store: _store, doc: doc),
        ),
      ),
    ).then((_) => _reload());
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? _docs
        : _docs.where((d) => d.name.contains(_query)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('سكانر برو',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 21)),
      ),
      body: Column(
        children: [
          FadeSlideIn(child: _header()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث في مستنداتك',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: _surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: FadeSlideIn(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0.92, end: 1.05),
                                  duration:
                                      const Duration(milliseconds: 1400),
                                  curve: Curves.easeInOut,
                                  builder: (_, scale, child) =>
                                      Transform.scale(
                                          scale: scale, child: child),
                                  child: Container(
                                    padding: const EdgeInsets.all(26),
                                    decoration: BoxDecoration(
                                      color: _surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: _accent
                                              .withValues(alpha: 0.4)),
                                    ),
                                    child: const Icon(
                                        Icons.document_scanner_outlined,
                                        size: 54,
                                        color: _accent),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'لسه مفيش مستندات\nدوس زر المسح وصور أول صفحة من كتابك',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: _muted, height: 1.7),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => FadeSlideIn(
                          index: i,
                          child: _docCard(filtered[i]),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (_, t, child) =>
            Transform.scale(scale: t.clamp(0, 1.15), child: child),
        child: Container(
          decoration: BoxDecoration(
            gradient: _accentGradient,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _accent.withValues(alpha: 0.45),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: FloatingActionButton.extended(
            onPressed: _scanNew,
            backgroundColor: Colors.transparent,
            elevation: 0,
            icon: const Icon(Icons.document_scanner),
            label: const Text('مسح جديد',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final totalPages = _docs.fold<int>(0, (s, d) => s + d.pages.length);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: _accentGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.document_scanner,
              size: 42, color: Colors.white),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('امسح كتبك ومستنداتك',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 17)),
                const SizedBox(height: 3),
                Text(
                  _docs.isEmpty
                      ? 'حوّل أي ورقة لملف PDF نضيف في ثواني'
                      : '${_docs.length} مستند • $totalPages صفحة ممسوحة',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _docCard(ScanDocument doc) {
    final date = doc.createdAt;
    return Card(
      color: _surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: FutureBuilder<String>(
          future: doc.pages.isEmpty
              ? Future.value('')
              : _store.pagePath(doc, doc.pages.first),
          builder: (_, snap) {
            if (snap.data == null || snap.data!.isEmpty) {
              return const Icon(Icons.description, size: 40, color: _muted);
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(File(snap.data!),
                  width: 44, height: 56, fit: BoxFit.cover),
            );
          },
        ),
        title: Text(doc.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${doc.pages.length} صفحة • ${formatSize(_sizes[doc.id] ?? 0)} • '
          '${date.day}/${date.month}/${date.year}',
          style: const TextStyle(color: _muted),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) => _docAction(doc, v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'rename', child: Text('إعادة تسمية')),
            PopupMenuItem(value: 'delete', child: Text('حذف')),
          ],
        ),
        onTap: () => _openDoc(doc),
      ),
    );
  }

  Future<void> _docAction(ScanDocument doc, String action) async {
    if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف المستند؟'),
            content: Text('هيتمسح «${doc.name}» بكل صفحاته نهائياً'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('إلغاء')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('حذف')),
            ],
          ),
        ),
      );
      if (ok == true) {
        await _store.delete(doc);
        _reload();
      }
    } else if (action == 'rename') {
      final name = await _askName(doc.name);
      if (name != null && name.isNotEmpty) {
        doc.name = name;
        await _store.save(doc);
        _reload();
      }
    }
  }

  Future<String?> _askName(String initial) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('اسم المستند'),
          content: TextField(controller: ctrl, autofocus: true),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
  }
}

/// صفحة المستند: ترتيب الصفحات وتعديلها وتصدير PDF
class DocumentPage extends StatefulWidget {
  final DocumentStore store;
  final ScanDocument doc;
  const DocumentPage({super.key, required this.store, required this.doc});

  @override
  State<DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends State<DocumentPage> {
  PageFilter _filter = PageFilter.enhance;
  ExportQuality _quality = ExportQuality.medium;
  bool _exporting = false;
  double _progress = 0;

  ScanDocument get doc => widget.doc;

  Future<void> _addPages() async {
    List<String> images;
    try {
      images = await runScanner();
    } catch (e) {
      if (!mounted) return;
      images = await fallbackCapture(context, e);
    }
    if (images.isEmpty) return;
    await widget.store.appendPages(doc, images);
    if (mounted) setState(() {});
  }

  Future<String> _export() async {
    final dir = await getApplicationDocumentsDirectory();
    final safeName = doc.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final outPath = '${dir.path}/$safeName.pdf';
    final paths = <String>[];
    for (final page in doc.pages) {
      paths.add(await widget.store.pagePath(doc, page));
    }
    setState(() {
      _exporting = true;
      _progress = 0;
    });
    try {
      final size = await exportPdf(
        pagePaths: paths,
        rotations: List.filled(paths.length, 0),
        filter: _filter,
        quality: _quality,
        outputPath: outPath,
        onProgress: (done, total) {
          if (mounted) setState(() => _progress = done / total);
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('اتعمل الـ PDF بحجم ${formatSize(size)}')));
      }
      return outPath;
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(doc.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_a_photo_outlined),
            tooltip: 'إضافة صفحات',
            onPressed: _exporting ? null : _addPages,
          ),
        ],
      ),
      body: Column(
        children: [
          FadeSlideIn(child: _exportPanel()),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _exporting
                ? LinearProgressIndicator(
                    key: const ValueKey('progress'),
                    value: _progress,
                    minHeight: 3,
                    color: _accent,
                  )
                : const SizedBox(key: ValueKey('idle'), height: 3),
          ),
          Expanded(
            child: doc.pages.isEmpty
                ? const Center(
                    child: Text('مفيش صفحات، دوس إضافة صفحات',
                        style: TextStyle(color: _muted)))
                : ReorderableListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: doc.pages.length,
                    onReorder: (oldIndex, newIndex) async {
                      setState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final page = doc.pages.removeAt(oldIndex);
                        doc.pages.insert(newIndex, page);
                      });
                      await widget.store.save(doc);
                    },
                    itemBuilder: (_, i) => FadeSlideIn(
                        key: ValueKey(doc.pages[i]),
                        index: i,
                        child: _pageTile(i)),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _exportPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('فلتر الصفحات',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final f in PageFilter.values)
                ChoiceChip(
                  label: Text(f.label),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('جودة وحجم الـ PDF',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final q in ExportQuality.values)
                ChoiceChip(
                  label: Text(q.label),
                  selected: _quality == q,
                  onSelected: (_) => setState(() => _quality = q),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _exporting || doc.pages.isEmpty
                      ? null
                      : () async {
                          final path = await _export();
                          await OpenFilex.open(path);
                        },
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('تصدير وفتح PDF'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exporting || doc.pages.isEmpty
                      ? null
                      : () async {
                          final path = await _export();
                          await SharePlus.instance.share(
                            ShareParams(files: [XFile(path)]),
                          );
                        },
                  icon: const Icon(Icons.share),
                  label: const Text('مشاركة'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pageTile(int i) {
    final page = doc.pages[i];
    return Card(
      key: ValueKey(page),
      color: _surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: FutureBuilder<String>(
          future: widget.store.pagePath(doc, page),
          builder: (_, snap) {
            if (snap.data == null) {
              return const SizedBox(width: 44, height: 56);
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(File(snap.data!),
                  width: 44, height: 56, fit: BoxFit.cover),
            );
          },
        ),
        title: Text('صفحة ${i + 1}'),
        subtitle: const Text('اسحب للترتيب',
            style: TextStyle(color: _muted, fontSize: 12)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.rotate_right),
              tooltip: 'تدوير',
              onPressed: () async {
                final path = await widget.store.pagePath(doc, page);
                await rotatePageFile(path);
                if (mounted) setState(() {});
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'حذف الصفحة',
              onPressed: () async {
                final path = await widget.store.pagePath(doc, page);
                setState(() => doc.pages.removeAt(i));
                await widget.store.save(doc);
                final f = File(path);
                if (await f.exists()) await f.delete();
              },
            ),
            const Icon(Icons.drag_handle, color: _muted),
          ],
        ),
      ),
    );
  }
}
