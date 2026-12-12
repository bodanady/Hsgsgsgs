import 'package:flutter/material.dart';
import 'browser.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = BrowserStore();
  await store.load();
  runApp(BrowserApp(store: store));
}

class BrowserApp extends StatelessWidget {
  final BrowserStore store;
  const BrowserApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'المتصفح',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E1116),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF4F8CFF),
          secondary: Color(0xFFFF9F43),
          surface: Color(0xFF171C24),
        ),
        useMaterial3: true,
      ),
      home: BrowserPage(store: store),
    );
  }
}
