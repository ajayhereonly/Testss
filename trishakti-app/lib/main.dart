import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

const supabaseUrl = 'https://fvocbaawmqmypctdvbla.supabase.co';
const supabasePublishableKey = 'sb_publishable_MdiOyZeAycYQnDN7lk903w_3d5xNkt2';
final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const ReasoningApp());
}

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
      home: const AuthGate(),
    );
  }
}


class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: supabase.auth.onAuthStateChange,
    builder: (context, snapshot) {
      final session = snapshot.data?.session ?? supabase.auth.currentSession;
      if (session == null) return const LoginPage();
      final role = supabase.auth.currentUser?.appMetadata['role'] ??
          supabase.auth.currentUser?.appMetadata['app_role'];
      return role == 'teacher'
          ? const TeacherDashboardPage()
          : const ChapterLibraryPage();
    },
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController();
  final mobile = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false, busy = false, obscure = true, teacherMode = false;

  @override
  void dispose() {
    name.dispose(); mobile.dispose(); email.dispose(); password.dispose();
    super.dispose();
  }

  void message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text), backgroundColor: error ? Colors.red.shade700 : Colors.black,
    ));
  }

  Future<void> saveProfile(String userId, String fullName, String mail, String phone) async {
    final row = await supabase.from('Students').select('id')
      .eq('user_id', userId).maybeSingle();
    if (row == null) {
      await supabase.from('Students').insert({
        'user_id': userId, 'full_name': fullName, 'email': mail, 'mobile': phone,
      });
    }
  }

  Future<void> submit() async {
    final mail = email.text.trim();
    if (mail.isEmpty || password.text.length < 6 ||
        (register && !teacherMode && (name.text.trim().isEmpty || mobile.text.trim().isEmpty))) {
      message('Fill all required fields. Password must contain at least 6 characters.', error: true);
      return;
    }
    setState(() => busy = true);
    try {
      if (teacherMode) {
        final response = await supabase.auth.signInWithPassword(
          email: mail, password: password.text,
        );
        final role = response.user?.appMetadata['role'] ??
            response.user?.appMetadata['app_role'];
        if (role != 'teacher') {
          await supabase.auth.signOut();
          message('This account is not enabled for Teacher access. Ask the academy admin to assign the teacher role.', error: true);
        }
      } else if (register) {
        final response = await supabase.auth.signUp(
          email: mail, password: password.text,
          data: {'full_name': name.text.trim(), 'mobile': mobile.text.trim()},
        );
        if (response.session != null && response.user != null) {
          await saveProfile(response.user!.id, name.text.trim(), mail, mobile.text.trim());
          message('Account created.');
        } else {
          message('Account created. Verify your email, then sign in.');
        }
      } else {
        final response = await supabase.auth.signInWithPassword(email: mail, password: password.text);
        final user = response.user;
        if (user != null) {
          final metadata = user.userMetadata ?? {};
          await saveProfile(user.id, (metadata['full_name'] ?? '').toString(),
            mail, (metadata['mobile'] ?? '').toString());
        }
      }
    } on AuthException catch (e) {
      message(e.message, error: true);
    } on PostgrestException catch (e) {
      message('Student profile error: ${e.message}', error: true);
    } catch (e) {
      message('Request failed: $e', error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('TRISHAKTI DEFENCE ACADEMY')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(teacherMode ? 'Teacher Login' : 'Student Account',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(teacherMode ? 'Sign in with your academy teacher account'
              : (register ? 'Create your student account' : 'Sign in to access Reasoning tests'),
            style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 24),
          if (register && !teacherMode) ...[
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder())),
            const SizedBox(height: 14),
            TextField(controller: mobile, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile number', border: OutlineInputBorder())),
            const SizedBox(height: 14),
          ],
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
          const SizedBox(height: 14),
          TextField(controller: password, obscureText: obscure,
            decoration: InputDecoration(labelText: 'Password', border: const OutlineInputBorder(),
              suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => obscure = !obscure)))),
          const SizedBox(height: 20),
          SizedBox(height: 50, child: FilledButton(onPressed: busy ? null : submit,
            child: busy ? const CircularProgressIndicator(color: Colors.white)
              : Text(register ? 'CREATE ACCOUNT' : 'SIGN IN'))),
          if (!teacherMode)
            TextButton(onPressed: busy ? null : () => setState(() => register = !register),
              child: Text(register ? 'Already registered? Sign in' : 'New student? Create account')),
          const Divider(height: 28),
          TextButton(
            onPressed: busy ? null : () => setState(() {
              teacherMode = !teacherMode;
              register = false;
            }),
            child: Text(teacherMode ? 'Back to Student Login' : 'Teacher Login'),
          ),
        ]),
      ),
    )),
  );
}


class TeacherDashboardPage extends StatelessWidget {
  const TeacherDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final email = supabase.auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('TEACHER PANEL'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async => supabase.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Text('Trishakti Defence Academy',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Signed in as $email', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 24),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Teacher access enabled',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text('Teacher authentication is active. Test creation, publishing, student reports and scheduling still need their database tables and teacher APIs to be connected.'),
              ]),
            ),
          ),
        ],
      ),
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
        actions: [IconButton(tooltip: 'Sign out', onPressed: () async { await supabase.auth.signOut(); }, icon: const Icon(Icons.logout))],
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
