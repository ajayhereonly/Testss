import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() => runApp(const ReasoningApp());

class ReasoningApp extends StatelessWidget {
  const ReasoningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reasoning',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: Colors.black,
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: Colors.black,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const ChapterLibraryPage(),
    );
  }
}

class ReasoningTest {
  const ReasoningTest({
    required this.title,
    required this.subtitle,
    required this.questions,
    required this.duration,
    required this.asset,
  });
  final String title;
  final String subtitle;
  final String questions;
  final String duration;
  final String asset;
}

const tests = <ReasoningTest>[
  ReasoningTest(
    title: 'Sequence and Series',
    subtitle: 'Number, alphabet and alphanumeric series',
    questions: '35 Questions',
    duration: '35 Minutes',
    asset: 'assets/reasoning/sequence-and-series.html',
  ),
  ReasoningTest(
    title: 'Air Force Number Series',
    subtitle: 'Number-series practice with explanations',
    questions: '30 Questions',
    duration: '30 Minutes',
    asset: 'assets/reasoning/number-series.html',
  ),
];

class ChapterLibraryPage extends StatelessWidget {
  const ChapterLibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('REASONING', style: TextStyle(
          fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 1.4,
        )),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const Text('Practice Tests', style: TextStyle(
            fontSize: 25, fontWeight: FontWeight.w800,
          )),
          const SizedBox(height: 6),
          const Text('Choose a chapter to start your test.',
            style: TextStyle(color: Colors.black54, fontSize: 14)),
          const SizedBox(height: 22),
          for (var i = 0; i < tests.length; i++) ...[
            _TestTile(test: tests[i], index: i + 1),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 14),
          const Divider(color: Color(0xFFE5E5E5)),
          const SizedBox(height: 10),
          const Text('New tests published by your teacher will appear here after app content is synced.',
            style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.5)),
        ],
      ),
    );
  }
}

class _TestTile extends StatelessWidget {
  const _TestTile({required this.test, required this.index});
  final ReasoningTest test;
  final int index;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TestWebPage(test: test),
      )),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFDADADA)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(index.toString().padLeft(2, '0'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(test.title, style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(test.subtitle, style: const TextStyle(
                  fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 8),
                Text('${test.questions}  ·  ${test.duration}',
                  style: const TextStyle(fontSize: 11, color: Colors.black87)),
              ],
            )),
            const Icon(Icons.chevron_right, color: Colors.black),
          ],
        ),
      ),
    );
  }
}

class TestWebPage extends StatefulWidget {
  const TestWebPage({super.key, required this.test});
  final ReasoningTest test;

  @override
  State<TestWebPage> createState() => _TestWebPageState();
}

class _TestWebPageState extends State<TestWebPage> {
  late final WebViewController controller;
  bool loading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => loading = false);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() {
              loading = false;
              loadError = error.description;
            });
          }
        },
      ))
      ..loadFlutterAsset(widget.test.asset);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.test.title, style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: controller),
          if (loading) const Center(child: CircularProgressIndicator(
            color: Colors.black, strokeWidth: 2)),
          if (loadError != null)
            Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Test could not be loaded: $loadError',
                textAlign: TextAlign.center),
            )),
        ],
      ),
    );
  }
}
