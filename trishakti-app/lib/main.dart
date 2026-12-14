import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'push_notifications.dart';
import 'notification_history_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'academy_hub_page.dart';
import 'teacher_academy_page.dart';
import 'leaderboards_page.dart';
import 'live_classroom_page.dart';
import 'gift_library_page.dart';

const supabaseUrl = 'https://fvocbaawmqmypctdvbla.supabase.co';
const supabasePublishableKey = 'sb_publishable_MdiOyZeAycYQnDN7lk903w_3d5xNkt2';
final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  await Firebase.initializeApp();
  await PushNotifications.initialize(client: Supabase.instance.client);
  runApp(const ReasoningApp());
}

class ReasoningApp extends StatelessWidget {
  const ReasoningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: PushNotifications.navigatorKey,
      scaffoldMessengerKey: PushNotifications.scaffoldMessengerKey,
      title: 'Trishakti Defence Academy',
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
      if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
        return const ResetPasswordPage();
      }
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


class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});
  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool busy = false, obscure = true;

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> savePassword() async {
    if (password.text.length < 8 || password.text != confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use at least 8 characters and make both passwords match.')),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await supabase.auth.updateUser(UserAttributes(password: password.text));
      await supabase.auth.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated. Sign in with your new password.')),
        );
      }
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red.shade700),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password update failed: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Create a new password',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Use at least 8 characters.'),
          const SizedBox(height: 22),
          TextField(
            controller: password,
            obscureText: obscure,
            decoration: InputDecoration(
              labelText: 'New password',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () => setState(() => obscure = !obscure),
                icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: confirm,
            obscureText: obscure,
            decoration: const InputDecoration(
              labelText: 'Confirm new password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : savePassword,
            child: busy
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text('UPDATE PASSWORD'),
          ),
        ]),
      ),
    )),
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

  Future<void> sendPasswordReset() async {
    final mail = email.text.trim();
    if (mail.isEmpty) {
      message('Enter your email address first.', error: true);
      return;
    }
    setState(() => busy = true);
    try {
      await supabase.auth.resetPasswordForEmail(
        mail,
        redirectTo: 'com.trishakti.defenceacademy://login-callback',
      );
      message('Password reset email sent. Open its link on this device.');
    } on AuthException catch (e) {
      message(e.message, error: true);
    } catch (e) {
      message('Could not send reset email: $e', error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveProfile(String userId, String fullName, String mail, String phone) async {
    final existing = await supabase.from('Students')
      .select('full_name,mobile').eq('user_id', userId).maybeSingle();
    final savedName = fullName.trim().isNotEmpty
        ? fullName.trim() : (existing?['full_name'] ?? '').toString();
    final savedMobile = phone.trim().isNotEmpty
        ? phone.trim() : (existing?['mobile'] ?? '').toString();
    await supabase.from('Students').upsert({
      'user_id': userId,
      'full_name': savedName,
      'email': mail.trim(),
      'mobile': savedMobile,
    }, onConflict: 'user_id');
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
          if (!register && !teacherMode)
            TextButton(
              onPressed: busy ? null : sendPasswordReset,
              child: const Text('Forgot password?'),
            ),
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


class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key});
  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  bool loading = true;
  List<Map<String, dynamic>> tests = [];

  @override
  void initState() { super.initState(); load(); }

  void message(String value, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value), backgroundColor: error ? Colors.red.shade700 : Colors.black));
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final rows = await supabase.from('academy_tests').select().order('created_at', ascending: false);
      tests = List<Map<String, dynamic>>.from(rows);
    } catch (e) { message('Could not load tests: ' + e.toString(), error: true); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> createTest() async {
    final title = TextEditingController();
    final description = TextEditingController(text: 'Air Force reasoning practice test');
    final duration = TextEditingController(text: '30');
    final subjectId = TextEditingController();
    final chapterId = TextEditingController();
    final difficulty = TextEditingController(text: 'medium');
    bool isLive = false;
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Create Test'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Test title')),
          TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
          TextField(controller: duration, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Duration in minutes')),
          TextField(controller: subjectId,
            decoration: const InputDecoration(labelText: 'Optional subject UUID (from Academy Manager)')),
          TextField(controller: chapterId,
            decoration: const InputDecoration(labelText: 'Optional chapter UUID (from Academy Manager)')),
          TextField(controller: difficulty,
            decoration: const InputDecoration(labelText: 'Difficulty: easy / medium / hard')),
          const Divider(height: 24),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: isLive,
            onChanged: (value) => setDialog(() => isLive = value),
            title: const Text('Live synchronized test'),
            subtitle: const Text('All students start at the scheduled time. Live tests allow one attempt only.'),
          ),
          if (isLive)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('Schedule this test before publishing it.',
                style: TextStyle(color: Color(0xFF8A4B10), fontSize: 12)),
            ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      )),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final level = difficulty.text.trim().toLowerCase();
    if (!['easy', 'medium', 'hard'].contains(level)) {
      message('Difficulty must be easy, medium or hard.', error: true);
      return;
    }
    try {
      await supabase.from('academy_tests').insert({
        'created_by': supabase.auth.currentUser!.id,
        'title': title.text.trim(), 'description': description.text.trim(),
        'duration_minutes': (int.tryParse(duration.text) ?? 30).clamp(1, 300),
        'subject_id': subjectId.text.trim().isEmpty ? null : subjectId.text.trim(),
        'chapter_id': chapterId.text.trim().isEmpty ? null : chapterId.text.trim(),
        'difficulty': level,
        'test_type': 'practice',
        'is_live': isLive,
        'max_attempts': isLive ? 1 : 2,
        'reactions_enabled': true,
        'gifts_enabled': true,
        'chat_enabled': true,
        'marks_per_question': 1, 'negative_marks': 0.333, 'status': 'draft',
      });
      message('Test created.');
      await load();
    } catch (e) { message('Create failed: ' + e.toString(), error: true); }
  }

  Future<void> changePublishState(Map<String, dynamic> test) async {
    try {
      final questions = await supabase.from('test_questions').select('id').eq('test_id', test['id']);
      if (questions.isEmpty) { message('Add at least one question before publishing.', error: true); return; }
      final next = test['status'] == 'published' ? 'draft' : 'published';
      if (next == 'published' && test['is_live'] == true && test['scheduled_at'] == null) {
        message('Schedule the live test before publishing it.', error: true);
        return;
      }
      await supabase.from('academy_tests').update({'status': next}).eq('id', test['id']);
      if (next == 'published') {
        message('Test published. Android push delivery requires the Firebase server key to be configured.');
      } else {
        message('Test moved to draft.');
      }
      await load();
    } catch (e) { message('Status update failed: ' + e.toString(), error: true); }
  }

  Future<void> scheduleTest(Map<String, dynamic> test) async {
    final date = await showDatePicker(context: context, firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 3650)), initialDate: DateTime.now());
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null) return;
    final scheduled = DateTime(date.year, date.month, date.day, time.hour, time.minute).toUtc();
    try {
      await supabase.from('academy_tests').update({'scheduled_at': scheduled.toIso8601String()}).eq('id', test['id']);
      message('Test schedule saved.');
      await load();
    } catch (e) { message('Scheduling failed: ' + e.toString(), error: true); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('TEACHER PANEL'), actions: [
      IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
      IconButton(tooltip: 'Academy Manager', onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => const TeacherAcademyPage())),
        icon: const Icon(Icons.school_outlined)),
      IconButton(tooltip: 'Student Reports', onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => const TeacherReportsPage())),
        icon: const Icon(Icons.assessment_outlined)),
      IconButton(tooltip: 'GIF & Sound Library', onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => const GiftLibraryPage())),
        icon: const Icon(Icons.card_giftcard_outlined)),
      IconButton(tooltip: 'Sign out', onPressed: () async => supabase.auth.signOut(), icon: const Icon(Icons.logout)),
    ]),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: createTest, icon: const Icon(Icons.add), label: const Text('Create Test')),
    body: RefreshIndicator(onRefresh: load, child: ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Trishakti Defence Academy', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('Signed in as ' + (supabase.auth.currentUser?.email ?? ''),
        style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 20),
      if (loading) const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator())),
      if (!loading && tests.isEmpty) const Text('No tests yet. Create your first test.'),
      for (final test in tests) Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(padding: const EdgeInsets.all(15), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(test['title'] ?? 'Untitled',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              Chip(label: Text((test['status'] ?? 'draft').toString().toUpperCase())),
            ]),
            Text((test['duration_minutes'] ?? 30).toString() + ' min · ' +
              (test['marks_per_question'] ?? 1).toString() + ' mark/question · −' +
              (test['negative_marks'] ?? 0.333).toString() + ' negative'),
            if (test['scheduled_at'] != null)
              Text('Scheduled: ' + DateTime.parse(test['scheduled_at']).toLocal().toString()),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => QuestionManagerPage(test: test))).then((_) => load()),
                icon: const Icon(Icons.quiz_outlined), label: const Text('Questions')),
              OutlinedButton.icon(onPressed: () => scheduleTest(test),
                icon: const Icon(Icons.schedule), label: const Text('Schedule')),
              if (test['is_live'] == true)
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => LiveTestMonitorPage(test: test))),
                  icon: const Icon(Icons.monitor_heart_outlined),
                  label: const Text('Live Monitor')),
              FilledButton(onPressed: () => changePublishState(test),
                child: Text(test['status'] == 'published' ? 'Unpublish' : 'Publish')),
            ]),
          ],
        )),
      ),
      const SizedBox(height: 80),
    ])),
  );
}

class TeacherReportsPage extends StatefulWidget {
  const TeacherReportsPage({super.key});
  @override
  State<TeacherReportsPage> createState() => _TeacherReportsPageState();
}

class _TeacherReportsPageState extends State<TeacherReportsPage> {
  bool loading = true;
  List<Map<String, dynamic>> attempts = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final rows = await supabase.from('test_attempts')
        .select('id,test_id,student_id,attempt_number,score,correct_count,wrong_count,unanswered_count,submitted_at,academy_tests(title)')
        .not('submitted_at','is',null).order('submitted_at',ascending:false);
      final profiles = await supabase.from('Students')
        .select('user_id,full_name,email,mobile');
      final byId = <String, Map<String, dynamic>>{
        for (final p in profiles) p['user_id'].toString(): Map<String, dynamic>.from(p),
      };
      attempts = List<Map<String, dynamic>>.from(rows).map((a) {
        final item = Map<String, dynamic>.from(a);
        item['student_profile'] = byId[item['student_id'].toString()] ?? {};
        return item;
      }).toList();
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text('Could not load reports: '+e.toString())));
    }
    if(mounted) setState(()=>loading=false);
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('STUDENT REPORTS'),
      actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
    body:loading?const Center(child:CircularProgressIndicator()):attempts.isEmpty
      ?const Center(child:Text('No submitted tests yet.'))
      :ListView(padding:const EdgeInsets.all(14),children:[
        Text(attempts.length.toString()+' submitted attempts',
          style:const TextStyle(fontWeight:FontWeight.w700)),
        for(final a in attempts) Builder(builder: (context) {
          final profile = Map<String, dynamic>.from(a['student_profile'] ?? {});
          final name = (profile['full_name'] ?? '').toString().trim();
          final email = (profile['email'] ?? '').toString().trim();
          final test = a['academy_tests'] is Map ? a['academy_tests']['title'] : 'Test';
          return Card(child:ListTile(
            leading:CircleAvatar(child:Text((name.isNotEmpty ? name[0] : 'S').toUpperCase())),
            title:Text(name.isNotEmpty ? name : (email.isNotEmpty ? email : 'Student'),
              style:const TextStyle(fontWeight:FontWeight.w700)),
            subtitle:Text((test ?? 'Test').toString()+
              '\\nAttempt: '+(a['attempt_number'] ?? 1).toString()+
              '\\nCorrect: '+a['correct_count'].toString()+
              ' · Wrong: '+a['wrong_count'].toString()+
              ' · Unanswered: '+a['unanswered_count'].toString()+
              '\\n'+(email.isNotEmpty ? email+' · ' : '')+
              DateTime.parse(a['submitted_at']).toLocal().toString()),
            trailing:Text(a['score'].toString(),
              style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
            isThreeLine:true,
          ));
        }),
      ]),
  );
}

class QuestionManagerPage extends StatefulWidget {
  const QuestionManagerPage({super.key, required this.test});
  final Map<String, dynamic> test;
  @override
  State<QuestionManagerPage> createState() => _QuestionManagerPageState();
}

class _QuestionManagerPageState extends State<QuestionManagerPage> {
  bool loading = true;
  List<Map<String, dynamic>> questions = [];

  @override
  void initState() { super.initState(); load(); }

  void message(String value, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value), backgroundColor: error ? Colors.red.shade700 : Colors.black));
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final rows = await supabase.from('test_questions').select()
        .eq('test_id', widget.test['id']).order('question_number');
      questions = List<Map<String, dynamic>>.from(rows);
    } catch (e) { message('Could not load questions: ' + e.toString(), error: true); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> addQuestion() async {
    final prompt = TextEditingController();
    final imageUrl = TextEditingController();
    final options = List.generate(4, (_) => TextEditingController());
    final explanation = TextEditingController();
    int correct = 0;
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Add Question'),
        content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: prompt, maxLines: 3,
              decoration: const InputDecoration(labelText: 'Question')),
            TextField(controller: imageUrl,
              decoration: const InputDecoration(labelText: 'Optional question image URL (PNG/JPG)')),
            for (var i = 0; i < 4; i++) TextField(controller: options[i],
              decoration: InputDecoration(labelText: 'Option ' + String.fromCharCode(65 + i))),
            const SizedBox(height: 8),
            DropdownButton<int>(value: correct, isExpanded: true,
              items: List.generate(4, (i) => DropdownMenuItem(value: i,
                child: Text('Correct answer: Option ' + String.fromCharCode(65 + i)))),
              onChanged: (v) => setDialog(() => correct = v ?? 0)),
            TextField(controller: explanation, maxLines: 2,
              decoration: const InputDecoration(labelText: 'Explanation / pattern')),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      )));
    if (ok != true) return;
    final values = options.map((c) => c.text.trim()).toList();
    if (prompt.text.trim().isEmpty || values.any((v) => v.isEmpty) || values.toSet().length != 4) {
      message('Enter a question and four different options.', error: true); return;
    }
    try {
      final number = questions.length + 1;
      final row = await supabase.from('test_questions').insert({
        'test_id': widget.test['id'], 'question_number': number,
        'prompt': prompt.text.trim(), 'options': values, 'marks': 1,
        'image_url': imageUrl.text.trim().isEmpty ? null : imageUrl.text.trim(),
      }).select('id').single();
      await supabase.from('test_answer_keys').insert({
        'question_id': row['id'], 'correct_option': correct,
        'explanation': explanation.text.trim(),
      });
      message('Question saved.');
      await load();
    } catch (e) { message('Could not save question: ' + e.toString(), error: true); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.test['title'] ?? 'Questions')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: addQuestion, icon: const Icon(Icons.add), label: const Text('Add Question')),
    body: loading ? const Center(child: CircularProgressIndicator()) :
      ListView(padding: const EdgeInsets.all(16), children: [
        Text(questions.length.toString() + ' questions',
          style: const TextStyle(fontWeight: FontWeight.w700)),
        for (final q in questions) Card(child: Padding(padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Q' + q['question_number'].toString() + '. ' + q['prompt'],
              style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (var i = 0; i < (q['options'] as List).length; i++)
              Text(String.fromCharCode(65 + i) + '. ' + (q['options'] as List)[i].toString()),
          ]))),
      ]),
  );
}

class ChapterLibraryPage extends StatefulWidget {
  const ChapterLibraryPage({super.key});
  @override
  State<ChapterLibraryPage> createState() => _ChapterLibraryPageState();
}

class _ChapterLibraryPageState extends State<ChapterLibraryPage> {
  bool loading = true;
  List<Map<String, dynamic>> onlineTests = [];
  List<Map<String, dynamic>> availableSubjects = [];
  String selectedSubjectId = 'all';
  String selectedDifficulty = 'all';
  String studentName = 'Student';
  int completedCount = 0;
  double averageScore = 0;
  double accuracyPercentage = 0;
  String testSearchQuery = '';
  bool showBookmarkedOnly = false;
  final Set<String> bookmarkedTestIds = {};
  Timer? _clockTimer;
  Duration _serverClockOffset = Duration.zero;

  DateTime get _serverNow => DateTime.now().toUtc().add(_serverClockOffset);

  Future<void> _syncServerClock() async {
    try {
      final response = await supabase.rpc('get_server_time');
      final serverTime = DateTime.parse(response.toString()).toUtc();
      _serverClockOffset = serverTime.difference(DateTime.now().toUtc());
    } catch (e) {
      debugPrint('Could not synchronize the dashboard clock: $e');
    }
  }

  String _formatCountdown(Duration value) {
    final total = value.inSeconds.clamp(0, 864000000);
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  String _scheduleLabel(Map<String, dynamic> test) {
    final scheduled = DateTime.tryParse((test['scheduled_at'] ?? '').toString())?.toUtc();
    if (scheduled == null) return '';
    final local = scheduled.toLocal().toString().substring(0, 16);
    if (test['is_live'] == true) {
      final end = scheduled.add(Duration(
        minutes: int.tryParse((test['duration_minutes'] ?? 30).toString()) ?? 30));
      if (_serverNow.isBefore(scheduled)) {
        return '\nStarts in ${_formatCountdown(scheduled.difference(_serverNow))} · $local';
      }
      if (_serverNow.isBefore(end)) {
        return '\nLIVE NOW · Ends in ${_formatCountdown(end.difference(_serverNow))}';
      }
      return '\nLive test ended';
    }
    return '\nScheduled: $local';
  }

  bool _openingPendingNotification = false;

  @override
  void initState() {
    super.initState();
    PushNotifications.pendingTestId.addListener(_onPendingTestAvailable);
    loadSavedBookmarks();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingTestIfAny());
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    PushNotifications.pendingTestId.removeListener(_onPendingTestAvailable);
    super.dispose();
  }

  void _onPendingTestAvailable() => _openPendingTestIfAny();

  Future<void> loadSavedBookmarks() async {
    try {
      final userId = supabase.auth.currentUser!.id;
      final rows = await supabase.from('student_bookmarks')
        .select('entity_id')
        .eq('student_id', userId)
        .eq('entity_type', 'test');
      if (!mounted) return;
      setState(() {
        bookmarkedTestIds
          ..clear()
          ..addAll(rows.map((row) => row['entity_id'].toString()));
      });
    } catch (e) {
      debugPrint('Could not load cloud bookmarks: $e');
    }
  }

  Future<void> toggleTestBookmark(String testId) async {
    final wasBookmarked = bookmarkedTestIds.contains(testId);
    setState(() {
      if (wasBookmarked) {
        bookmarkedTestIds.remove(testId);
      } else {
        bookmarkedTestIds.add(testId);
      }
    });
    try {
      final userId = supabase.auth.currentUser!.id;
      if (wasBookmarked) {
        await supabase.from('student_bookmarks').delete()
          .eq('student_id', userId)
          .eq('entity_type', 'test')
          .eq('entity_id', testId);
      } else {
        await supabase.from('student_bookmarks').insert({
          'student_id': userId,
          'entity_type': 'test',
          'entity_id': testId,
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (wasBookmarked) {
          bookmarkedTestIds.add(testId);
        } else {
          bookmarkedTestIds.remove(testId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cloud bookmark could not be saved: $e')),
      );
    }
  }

  List<Map<String, dynamic>> get visibleOnlineTests {
    final query = testSearchQuery.trim().toLowerCase();
    return onlineTests.where((test) {
      final id = (test['id'] ?? '').toString();
      if (showBookmarkedOnly && !bookmarkedTestIds.contains(id)) return false;
      if (selectedSubjectId != 'all' &&
          test['subject_id']?.toString() != selectedSubjectId) return false;
      if (selectedDifficulty != 'all' &&
          (test['difficulty'] ?? 'medium').toString().toLowerCase() != selectedDifficulty) return false;
      if (query.isEmpty) return true;
      final title = (test['title'] ?? '').toString().toLowerCase();
      final description = (test['description'] ?? '').toString().toLowerCase();
      return title.contains(query) || description.contains(query);
    }).toList();
  }

  Future<void> _openPendingTestIfAny() async {
    if (_openingPendingNotification || !mounted) return;
    final id = PushNotifications.pendingTestId.value ??
        await PushNotifications.getPendingTestId();
    if (id == null || id.isEmpty || !mounted) return;

    _openingPendingNotification = true;
    try {
      final row = await supabase.from('academy_tests')
          .select()
          .eq('id', id)
          .eq('status', 'published')
          .maybeSingle();
      await PushNotifications.clearPendingTestId();
      if (row != null && mounted) {
        await openTest(Map<String, dynamic>.from(row));
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This test is no longer available.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open the notified test: $error')),
        );
      }
    } finally {
      _openingPendingNotification = false;
    }
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    await _syncServerClock();
    try {
      final user = supabase.auth.currentUser!;
      final metadata = user.userMetadata ?? {};
      final profile = await supabase.from('Students')
        .select('full_name,mobile').eq('user_id', user.id).maybeSingle();
      studentName = (profile?['full_name'] ?? metadata['full_name'] ?? 'Student')
        .toString().trim();
      if (studentName.isEmpty) studentName = 'Student';
      if (profile == null) {
        await supabase.from('Students').upsert({
          'user_id': user.id,
          'full_name': (metadata['full_name'] ?? '').toString(),
          'email': user.email,
          'mobile': (metadata['mobile'] ?? '').toString(),
        }, onConflict: 'user_id');
      }
      final catalogue = await Future.wait<dynamic>([
        supabase.from('academy_tests').select()
          .eq('status', 'published')
          .isFilter('archived_at', null)
          .order('created_at', ascending: false),
        supabase.from('academy_subjects').select('id,name,sort_order')
          .eq('is_published', true).order('sort_order'),
      ]);
      final nowUtc = _serverNow;
      onlineTests = List<Map<String, dynamic>>.from(catalogue[0] as List)
        .where((test) {
          final scheduled = DateTime.tryParse((test['scheduled_at'] ?? '').toString())?.toUtc();
          if (test['is_live'] == true && scheduled != null) {
            final end = scheduled.add(Duration(
              minutes: int.tryParse((test['duration_minutes'] ?? 30).toString()) ?? 30));
            return nowUtc.isBefore(end);
          }
          return true;
        }).toList();
      availableSubjects = List<Map<String, dynamic>>.from(catalogue[1] as List);
      final completed = await supabase.from('test_attempts')
        .select('score,correct_count,wrong_count')
        .eq('student_id', user.id)
        .not('submitted_at', 'is', null);
      completedCount = completed.length;
      final totalScore = completed.fold<double>(0, (sum, row) =>
        sum + (double.tryParse((row['score'] ?? 0).toString()) ?? 0));
      averageScore = completedCount == 0 ? 0 : totalScore / completedCount;
      final correctTotal = completed.fold<int>(0, (sum, row) =>
        sum + (int.tryParse((row['correct_count'] ?? 0).toString()) ?? 0));
      final wrongTotal = completed.fold<int>(0, (sum, row) =>
        sum + (int.tryParse((row['wrong_count'] ?? 0).toString()) ?? 0));
      final markedTotal = correctTotal + wrongTotal;
      accuracyPercentage = markedTotal == 0
        ? 0
        : (correctTotal * 100) / markedTotal;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not refresh your dashboard: $e')));
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> openTest(Map<String, dynamic> test) async {
    final scheduledAt = DateTime.tryParse((test['scheduled_at'] ?? '').toString())?.toUtc();
    final nowUtc = _serverNow;
    if (scheduledAt != null && nowUtc.isBefore(scheduledAt)) {
      final localStart = scheduledAt.toLocal();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          'This live test starts in ${_formatCountdown(scheduledAt.difference(nowUtc))} '
          '( ${localStart.toString().substring(0, 16)} ).',
        ),
      ));
      return;
    }
    if (test['is_live'] == true && scheduledAt != null) {
      final duration = int.tryParse((test['duration_minutes'] ?? 30).toString()) ?? 30;
      if (!nowUtc.isBefore(scheduledAt.add(Duration(minutes: duration)))) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The live test window has ended.')),
        );
        return;
      }
    }
    Map<String, dynamic>? existingAttempt;
    try {
      final pendingRows = await supabase.from('test_attempts')
        .select('id,attempt_number,answers,marked_for_review,started_at,submitted_at')
        .eq('test_id', test['id'])
        .eq('student_id', supabase.auth.currentUser!.id)
        .order('started_at', ascending: false)
        .limit(10);
      for (final row in pendingRows) {
        final attempt = Map<String, dynamic>.from(row);
        if (attempt['submitted_at'] == null) {
          existingAttempt = attempt;
          break;
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not check your saved attempt: $e')));
      return;
    }

    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(test['title'] ?? 'Online Test'),
      content: Text(existingAttempt == null
        ? 'Duration: ${test['duration_minutes'] ?? 30} minutes\\n'
          'Correct answer: +${test['marks_per_question'] ?? 1} marks\\n'
          'Negative marking: −${test['negative_marks'] ?? 0.333} marks\\n\\n'
          'The timer starts when you begin. Your answers are saved online.'
        : 'You have an unfinished attempt for this test. Resume it to continue with your saved answers. The original timer will continue from when you first started.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true),
          child: Text(existingAttempt == null ? 'Start Test' : 'Resume Test')),
      ],
    ));
    if (ok == true && mounted) {
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => OnlineTestPage(test: test, existingAttempt: existingAttempt)));
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: const Text('TRISHAKTI', style: TextStyle(
        fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
      actions: [
        IconButton(tooltip: 'Academy Hub', onPressed: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const AcademyHubPage())).then((_) => load()),
          icon: const Icon(Icons.menu_book_outlined)),
        IconButton(tooltip: 'Notifications', onPressed: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const NotificationHistoryPage())).then((_) => load()),
          icon: const Icon(Icons.notifications_active_outlined)),
        IconButton(tooltip: 'My test history', onPressed: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const StudentHistoryPage())),
          icon: const Icon(Icons.history_rounded)),
        IconButton(tooltip: 'My profile', onPressed: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => const StudentProfilePage())).then((_) => load()),
          icon: const Icon(Icons.account_circle_outlined)),
        IconButton(tooltip: 'Sign out', onPressed: () async => supabase.auth.signOut(),
          icon: const Icon(Icons.logout)),
      ]),
    body: RefreshIndicator(onRefresh: load, child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF202A5A), Color(0xFF6553B9)],
              begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('STUDENT DASHBOARD', style: TextStyle(
              color: Color(0xFFDCD8FF), fontSize: 11, letterSpacing: 1.5,
              fontWeight: FontWeight.w800)),
            const SizedBox(height: 9),
            Text('Hello, $studentName',
              style: const TextStyle(color: Colors.white, fontSize: 23,
                fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('Prepare. Practice. Improve.',
              style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 17),
            Row(children: [
              Expanded(child: _DashboardMetric(
                label: 'Published tests', value: onlineTests.length.toString())),
              const SizedBox(width: 12),
              Expanded(child: _DashboardMetric(
                label: 'Tests completed', value: completedCount.toString())),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _DashboardMetric(
                label: 'Average score',
                value: averageScore.toStringAsFixed(1))),
              const SizedBox(width: 12),
              Expanded(child: _DashboardMetric(
                label: 'Accuracy',
                value: accuracyPercentage.toStringAsFixed(1) + '%')),
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Online tests', style: TextStyle(
            fontSize: 21, fontWeight: FontWeight.w900)),
          TextButton.icon(onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const StudentHistoryPage())),
            icon: const Icon(Icons.history), label: const Text('History')),
        ]),
        const Text('Tests published by your teacher. Results are saved to your account.',
          style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => testSearchQuery = value),
          decoration: InputDecoration(
            hintText: 'Search tests by title or description',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: testSearchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () => setState(() => testSearchQuery = ''),
                  icon: const Icon(Icons.close),
                ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EF))),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EF))),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(
            value: selectedSubjectId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Subject',
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('All subjects')),
              for (final subject in availableSubjects)
                DropdownMenuItem(
                  value: subject['id'].toString(),
                  child: Text((subject['name'] ?? 'Subject').toString(),
                    overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() => selectedSubjectId = value ?? 'all'),
          )),
          const SizedBox(width: 10),
          Expanded(child: DropdownButtonFormField<String>(
            value: selectedDifficulty,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Difficulty',
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('All levels')),
              DropdownMenuItem(value: 'easy', child: Text('Easy')),
              DropdownMenuItem(value: 'medium', child: Text('Medium')),
              DropdownMenuItem(value: 'hard', child: Text('Hard')),
            ],
            onChanged: (value) => setState(() => selectedDifficulty = value ?? 'all'),
          )),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            selected: showBookmarkedOnly,
            avatar: Icon(
              showBookmarkedOnly ? Icons.bookmark : Icons.bookmark_border,
              size: 18),
            label: const Text('Bookmarked only'),
            onSelected: (selected) =>
              setState(() => showBookmarkedOnly = selected),
          ),
        ),
        const SizedBox(height: 4),
        if (loading) const Center(child: Padding(
          padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        for (final test in visibleOnlineTests) Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE5E7EF))),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            leading: Container(width: 44, height: 44,
              decoration: BoxDecoration(color: const Color(0xFFEDE9FE),
                borderRadius: BorderRadius.circular(13)),
              child: const Icon(Icons.assignment_rounded, color: Color(0xFF5146A8))),
            title: Text(test['title'] ?? 'Test',
              style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Padding(padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${test['is_live'] == true ? 'LIVE TEST' : 'PRACTICE TEST'} · '
                '${test['duration_minutes'] ?? 30} min · '
                '+${test['marks_per_question'] ?? 1} / −${test['negative_marks'] ?? 0.333} marks'
                '${_scheduleLabel(test)}'
                '${(test['description'] ?? '').toString().isNotEmpty ? '\\n${test['description']}' : ''}'
              )),
            isThreeLine: true,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: bookmarkedTestIds.contains(test['id'].toString())
                  ? 'Remove bookmark'
                  : 'Bookmark test',
                onPressed: () => toggleTestBookmark(test['id'].toString()),
                icon: Icon(
                  bookmarkedTestIds.contains(test['id'].toString())
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                  color: const Color(0xFF5146A8)),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
            onTap: () => openTest(test),
          )),
        if (!loading && visibleOnlineTests.isEmpty)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(onlineTests.isEmpty
              ? 'No online tests are published yet.'
              : (showBookmarkedOnly
                ? 'No bookmarked tests match this view.'
                : 'No tests match your search.')),
          ),
        const SizedBox(height: 10),
      ],
    )),
  );
}

class _DashboardMetric extends StatelessWidget {
  const _DashboardMetric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.13),
      borderRadius: BorderRadius.circular(13)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(color: Colors.white,
        fontSize: 22, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]),
  );
}

class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key});
  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  final name = TextEditingController();
  final mobile = TextEditingController();
  String email = '';
  bool loading = true, saving = false;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { name.dispose(); mobile.dispose(); super.dispose(); }

  Future<void> load() async {
    final user = supabase.auth.currentUser!;
    email = user.email ?? '';
    try {
      final row = await supabase.from('Students').select('full_name,mobile')
        .eq('user_id', user.id).maybeSingle();
      name.text = (row?['full_name'] ?? user.userMetadata?['full_name'] ?? '').toString();
      mobile.text = (row?['mobile'] ?? user.userMetadata?['mobile'] ?? '').toString();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile could not be loaded: $e')));
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    final user = supabase.auth.currentUser!;
    if (name.text.trim().isEmpty || mobile.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your full name and mobile number.')));
      return;
    }
    setState(() => saving = true);
    try {
      await supabase.from('Students').upsert({
        'user_id': user.id, 'full_name': name.text.trim(),
        'email': email, 'mobile': mobile.text.trim(),
      }, onConflict: 'user_id');
      await supabase.auth.updateUser(UserAttributes(data: {
        'full_name': name.text.trim(), 'mobile': mobile.text.trim(),
      }));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile saved.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save profile: $e')));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Profile')),
    body: loading ? const Center(child: CircularProgressIndicator()) :
      ListView(padding: const EdgeInsets.all(20), children: [
        const CircleAvatar(radius: 38, child: Icon(Icons.person, size: 42)),
        const SizedBox(height: 18),
        TextField(controller: name, textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name',
            border: OutlineInputBorder(), prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 14),
        TextField(controller: mobile, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Mobile number',
            border: OutlineInputBorder(), prefixIcon: Icon(Icons.phone_outlined))),
        const SizedBox(height: 14),
        InputDecorator(decoration: const InputDecoration(labelText: 'Login email',
          border: OutlineInputBorder(), prefixIcon: Icon(Icons.email_outlined)),
          child: Text(email)),
        const SizedBox(height: 24),
        FilledButton.icon(onPressed: saving ? null : save,
          icon: saving ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
          label: const Text('Save profile')),
      ]),
  );
}

class StudentHistoryPage extends StatefulWidget {
  const StudentHistoryPage({super.key});
  @override
  State<StudentHistoryPage> createState() => _StudentHistoryPageState();
}

class _StudentHistoryPageState extends State<StudentHistoryPage> {
  bool loading = true;
  DateTime? serverNow;
  List<Map<String, dynamic>> attempts = [];
  @override
  void initState() { super.initState(); load(); }

  bool canReviewAttempt(Map<String, dynamic> attempt) {
    final test = attempt['academy_tests'];
    if (test is! Map) return false;
    if (test['is_live'] != true) return true;
    final scheduled = DateTime.tryParse((test['scheduled_at'] ?? '').toString())?.toUtc();
    if (scheduled == null || serverNow == null) return false;
    final duration = int.tryParse((test['duration_minutes'] ?? 30).toString()) ?? 30;
    return !serverNow!.isBefore(scheduled.add(Duration(minutes: duration)));
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      try {
        final time = await supabase.rpc('get_server_time');
        serverNow = DateTime.parse(time.toString()).toUtc();
      } catch (_) {
        serverNow = null;
      }
      final rows = await supabase.from('test_attempts')
        .select('id,test_id,attempt_number,answers,marked_for_review,score,correct_count,wrong_count,unanswered_count,started_at,submitted_at,academy_tests(id,title,duration_minutes,marks_per_question,negative_marks,description,is_live,max_attempts,scheduled_at)')
        .eq('student_id', supabase.auth.currentUser!.id)
        .order('started_at', ascending: false);
      attempts = List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load history: $e')));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Results & Test History'),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))]),
    body: loading ? const Center(child: CircularProgressIndicator()) :
      attempts.isEmpty ? const Center(child: Text('Your submitted tests will appear here.')) :
      ListView(padding: const EdgeInsets.all(16), children: [
        Text('${attempts.where((a) => a['submitted_at'] != null).length} completed · ${attempts.where((a) => a['submitted_at'] == null).length} unfinished',
          style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        for (final a in attempts) Card(child: ListTile(
          leading: Icon(a['submitted_at'] == null ? Icons.pending_actions : Icons.task_alt,
            color: a['submitted_at'] == null ? Colors.orange : Colors.green),
          title: Text((a['academy_tests'] is Map
            ? a['academy_tests']['title'] : 'Test') ?? 'Test',
            style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(a['submitted_at'] == null
            ? 'Attempt ${a['attempt_number'] ?? 1} · Not submitted · Started: ${DateTime.parse(a['started_at']).toLocal()}'
            : 'Attempt ${a['attempt_number'] ?? 1} · Score: ${a['score']} · Correct: ${a['correct_count']} · Wrong: ${a['wrong_count']}\\nSubmitted: ${DateTime.parse(a['submitted_at']).toLocal()}'),
          isThreeLine: true,
          trailing: a['submitted_at'] == null
            ? const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF5146A8))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (canReviewAttempt(a))
                  IconButton(
                    tooltip: 'View leaderboard and answer sheets',
                    onPressed: a['academy_tests'] is Map ? () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => TestLeaderboardsPage(
                        testId: a['test_id'].toString(),
                        testTitle: ((a['academy_tests'] as Map)['title'] ?? 'Test').toString(),
                        isLive: (a['academy_tests'] as Map)['is_live'] == true,
                      ))) : null,
                    icon: const Icon(Icons.leaderboard_outlined, color: Color(0xFF5146A8)),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.lock_clock_outlined, color: Colors.black38),
                  ),
                if (a['academy_tests'] is Map &&
                    a['academy_tests']['is_live'] != true &&
                    (int.tryParse((a['attempt_number'] ?? 1).toString()) ?? 1) == 1 &&
                    !attempts.any((other) => other['test_id'] == a['test_id'] &&
                      (int.tryParse((other['attempt_number'] ?? 0).toString()) ?? 0) == 2))
                  TextButton(
                    onPressed: () async {
                      final test = Map<String, dynamic>.from(a['academy_tests']);
                      await Navigator.push(context, MaterialPageRoute(
                        builder: (_) => OnlineTestPage(test: test)));
                      await load();
                    },
                    child: const Text('Retest'),
                  ),
              ]),
          onTap: a['academy_tests'] is Map
            ? () async {
                final test = Map<String, dynamic>.from(a['academy_tests']);
                if (a['submitted_at'] == null) {
                  await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OnlineTestPage(test: test, existingAttempt: a)));
                } else if (!canReviewAttempt(a)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Live answer review and leaderboards unlock after the scheduled test window ends.'),
                    ),
                  );
                } else {
                  await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => AttemptReviewPage(
                      attemptId: a['id'].toString(),
                      title: (test['title'] ?? 'Test review').toString(),
                    )));
                }
                await load();
              }
            : null,
        )),
      ]),
  );
}


class AttemptReviewPage extends StatefulWidget {
  const AttemptReviewPage({super.key, required this.attemptId, required this.title});
  final String attemptId;
  final String title;

  @override
  State<AttemptReviewPage> createState() => _AttemptReviewPageState();
}

class _AttemptReviewPageState extends State<AttemptReviewPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> questions = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final response = await supabase.rpc('get_attempt_review', params: {
        'p_attempt_id': widget.attemptId,
      });
      if (response is! List) {
        throw Exception('Unexpected review response from server.');
      }
      questions = response
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (e) {
      error = 'Could not load answer review: $e';
    }
    if (mounted) setState(() => loading = false);
  }

  Widget _optionTile(int index, String text, int? selected, int correct) {
    final isCorrect = index == correct;
    final isSelected = index == selected;
    final background = isCorrect
        ? const Color(0xFFE7F5EC)
        : isSelected
            ? const Color(0xFFFFE9E9)
            : Colors.white;
    final border = isCorrect
        ? const Color(0xFF2E8B57)
        : isSelected
            ? const Color(0xFFD9534F)
            : const Color(0xFFE4E7EF);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: (isCorrect || isSelected)
              ? (isCorrect ? const Color(0xFF2E8B57) : const Color(0xFFD9534F))
              : const Color(0xFFF0F1F5),
          child: Text(
            String.fromCharCode(65 + index),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: (isCorrect || isSelected) ? Colors.white : Colors.black87,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
        if (isCorrect)
          const Icon(Icons.check_circle, color: Color(0xFF2E8B57))
        else if (isSelected)
          const Icon(Icons.cancel, color: Color(0xFFD9534F)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(title: Text(widget.title, maxLines: 1,
      overflow: TextOverflow.ellipsis)),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
            ? Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error!, textAlign: TextAlign.center)))
            : questions.isEmpty
                ? const Center(child: Text('No answer review is available.'))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        '${questions.length} questions · Correct answers and explanations',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      for (final question in questions) Builder(builder: (context) {
                        final rawOptions = question['options'];
                        final options = rawOptions is List
                            ? rawOptions
                            : <dynamic>[];
                        final selected = int.tryParse(
                          (question['selected_option'] ?? '').toString());
                        final correct = int.tryParse(
                          (question['correct_option'] ?? '').toString()) ?? -1;
                        final number = question['question_number'] ?? '';
                        final imageUrl = (question['image_url'] ?? '').toString().trim();
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xFFE5E7EF))),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Q$number',
                                  style: const TextStyle(
                                    color: Color(0xFF5146A8),
                                    fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Text((question['prompt'] ?? '').toString(),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4)),
                                if (imageUrl.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: imageUrl.toLowerCase().contains('.svg')
                                        ? SvgPicture.network(
                                            imageUrl,
                                            placeholderBuilder: (_) => const SizedBox(
                                              height: 140,
                                              child: Center(child: CircularProgressIndicator())),
                                          )
                                        : Image.network(
                                            imageUrl,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) => const Text(
                                              'Question image could not be loaded.'),
                                          ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                for (var i = 0; i < options.length; i++)
                                  _optionTile(i, options[i].toString(), selected, correct),
                                const SizedBox(height: 6),
                                Text(
                                  selected == null
                                      ? 'Your answer: Not answered'
                                      : 'Your answer: Option ${String.fromCharCode(65 + selected)}',
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  correct >= 0
                                      ? 'Correct answer: Option ${String.fromCharCode(65 + correct)}'
                                      : 'Correct answer unavailable',
                                  style: const TextStyle(
                                    color: Color(0xFF2E8B57),
                                    fontWeight: FontWeight.w700)),
                                if ((question['explanation'] ?? '').toString().trim().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  const Text('Explanation',
                                    style: TextStyle(fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  Text(question['explanation'].toString(),
                                    style: const TextStyle(height: 1.4)),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
  );
}

class OnlineTestPage extends StatefulWidget {
  const OnlineTestPage({super.key, required this.test, this.existingAttempt});
  final Map<String, dynamic> test;
  final Map<String, dynamic>? existingAttempt;
  @override
  State<OnlineTestPage> createState() => _OnlineTestPageState();
}

class _OnlineTestPageState extends State<OnlineTestPage> {
  bool loading = true, submitting = false;
  List<Map<String, dynamic>> questions = [];
  final Map<String, String> answers = {};
  final Set<String> markedForReview = {};
  String? attemptId, error;
  Map<String, dynamic>? result;
  Timer? timer;
  Stopwatch? attemptClock;
  int initialRemaining = 0;
  int secondsLeft = 1800, currentIndex = 0, attemptNumber = 1;

  @override
  void initState() { super.initState(); startTest(); }
  @override
  void dispose() {
    timer?.cancel();
    attemptClock?.stop();
    super.dispose();
  }

  void _startCountdown() {
    timer?.cancel();
    attemptClock ??= Stopwatch()..start();
    if (attemptClock != null && !attemptClock!.isRunning) attemptClock!.start();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || result != null) { t.cancel(); return; }
      final left = initialRemaining - (attemptClock?.elapsed.inSeconds ?? 0);
      if (left <= 0) {
        setState(() => secondsLeft = 0);
        t.cancel();
        submitTest();
      } else if (left != secondsLeft) {
        setState(() => secondsLeft = left);
      }
    });
  }

  Future<void> startTest() async {
    try {
      final durationSeconds =
        (int.tryParse(widget.test['duration_minutes'].toString()) ?? 30) * 60;
      Map<String, dynamic> saved;
      if (widget.existingAttempt != null) {
        saved = Map<String, dynamic>.from(widget.existingAttempt!);
      } else {
        final response = await supabase.rpc('start_test_attempt', params: {
          'p_test_id': widget.test['id'],
        });
        if (response is! Map) throw Exception('Unexpected response while starting the test.');
        saved = Map<String, dynamic>.from(response);
      }
      attemptId = saved['id'].toString();
      attemptNumber = int.tryParse((saved['attempt_number'] ?? 1).toString()) ?? 1;
      final rawAnswers = saved['answers'];
      if (rawAnswers is Map) {
        rawAnswers.forEach((key, value) => answers[key.toString()] = value.toString());
      }
      final rawMarked = saved['marked_for_review'];
      if (rawMarked is List) {
        markedForReview.addAll(rawMarked.map((value) => value.toString()));
      }
      final startedAt = DateTime.parse(saved['started_at'].toString()).toUtc();
      final rows = await supabase.from('test_questions').select()
        .eq('test_id', widget.test['id']).order('question_number', ascending: true);
      questions = List<Map<String, dynamic>>.from(rows);
      questions.sort((a, b) =>
        (int.tryParse(a['question_number'].toString()) ?? 0)
          .compareTo(int.tryParse(b['question_number'].toString()) ?? 0));
      if (questions.isEmpty) throw Exception('No questions are available in this test.');
      final serverTimeResponse = await supabase.rpc('get_server_time');
      final serverNow = DateTime.parse(serverTimeResponse.toString()).toUtc();
      final elapsed = serverNow.difference(startedAt).inSeconds;
      secondsLeft = elapsed >= durationSeconds ? 0 : durationSeconds - elapsed;
      initialRemaining = secondsLeft;
      attemptClock = Stopwatch()..start();
      if (secondsLeft <= 0) {
        Future.microtask(submitTest);
      } else {
        _startCountdown();
      }
    } catch (e) { error = 'Could not start test: ' + e.toString(); }
    if (mounted) setState(() => loading = false);
  }

  Future<void> saveProgress() async {
    if (attemptId == null || result != null) return;
    try {
      await supabase.from('test_attempts').update({
        'answers': answers,
        'marked_for_review': markedForReview.toList(),
      }).eq('id', attemptId!);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Answer could not be synced: $e')));
    }
  }

  Future<void> chooseAnswer(String questionId, int optionIndex) async {
    setState(() => answers[questionId] = optionIndex.toString());
    await saveProgress();
  }

  Future<void> clearAnswer(String questionId) async {
    if (!answers.containsKey(questionId)) return;
    setState(() => answers.remove(questionId));
    await saveProgress();
  }

  Future<void> showQuestionPalette() async {
    if (questions.isEmpty) return;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Question palette', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Purple: answered · Orange: marked for review · Grey: not answered'),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true, itemCount: questions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10,
                childAspectRatio: 1.35),
              itemBuilder: (ctx, index) {
                final id = questions[index]['id'].toString();
                final color = markedForReview.contains(id) ? const Color(0xFFFFE4C2)
                  : answers.containsKey(id) ? const Color(0xFFE4DFFF)
                  : const Color(0xFFF0F1F5);
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => currentIndex = index);
                  },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: color,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: index == currentIndex
                        ? const Color(0xFF5146A8) : Colors.transparent, width: 2)),
                    child: Text((index + 1).toString(),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                );
              },
            ),
          ],
        ),
      )),
    );
  }

  Future<void> confirmSubmitTest() async {
    final unanswered = questions.length - answers.length;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Submit test?'),
      content: Text('Answered: ${answers.length}\\nUnanswered: $unanswered\\nMarked for review: ${markedForReview.length}\\n\\nAfter submission, answers cannot be changed.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continue test')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit now')),
      ],
    ));
    if (ok == true) await submitTest();
  }

  Future<void> submitTest() async {
    if (submitting || result != null || attemptId == null) return;
    setState(() => submitting = true);
    timer?.cancel();
    try {
      await supabase.from('test_attempts').update({'answers': answers})
        .eq('id', attemptId!);
      final response = await supabase.rpc('submit_test_attempt', params: {
        'p_attempt_id': attemptId, 'p_answers': answers,
      });
      result = Map<String, dynamic>.from(response as Map);
    } catch (e) {
      error = 'Submission failed: $e';
      _startCountdown();
    }
    if (mounted) setState(() => submitting = false);
  }

  String get formattedTime =>
    (secondsLeft ~/ 60).toString().padLeft(2, '0') + ':' +
    (secondsLeft % 60).toString().padLeft(2, '0');

  Widget optionTile(Map<String, dynamic> question, int index, String label) {
    final id = question['id'].toString();
    final selected = answers[id] == index.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? const Color(0xFFEDE9FE) : Colors.white,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: submitting ? null : () => chooseAnswer(id, index),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected ? const Color(0xFF6D5CE8) : const Color(0xFFE4E7EF),
                width: selected ? 1.7 : 1),
            ),
            child: Row(children: [
              Container(
                width: 34, height: 34, alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF6D5CE8) : const Color(0xFFF1F3F8),
                  borderRadius: BorderRadius.circular(10)),
                child: Text(String.fromCharCode(65 + index), style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : const Color(0xFF475467))),
              ),
              const SizedBox(width: 13),
              Expanded(child: Text(label, style: TextStyle(
                fontSize: 15, height: 1.35,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: const Color(0xFF20243A)))),
              if (selected) const Icon(Icons.check_circle_rounded, color: Color(0xFF6D5CE8)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = questions.length;
    final answered = answers.length;
    final q = total > 0 ? questions[currentIndex] : null;
    final rawOptions = q?['options'];
    final options = rawOptions is List ? rawOptions : <dynamic>[];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6FB),
        title: Text(
          '${widget.test['title'] ?? 'Test'} · Attempt $attemptNumber/${widget.test['is_live'] == true ? 1 : 2}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14, top: 10, bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF202A5A), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.timer_outlined, color: Colors.white, size: 17),
              const SizedBox(width: 6),
              Text(formattedTime, style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
            ]),
          ),
        ],
      ),
      body: loading ? const Center(child: CircularProgressIndicator()) :
        error != null ? Center(child: Padding(padding: const EdgeInsets.all(24),
          child: Text(error!, textAlign: TextAlign.center))) :
        result != null ? Center(child: Card(
          margin: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(padding: const EdgeInsets.all(24), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.verified_rounded, size: 54, color: Color(0xFF16A36A)),
              const SizedBox(height: 14),
              const Text('Test Submitted', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text('Score: ' + result!['score'].toString(),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Correct: ' + result!['correct'].toString() + '  ·  Wrong: ' +
                result!['wrong'].toString() + '  ·  Unanswered: ' + result!['unanswered'].toString(),
                textAlign: TextAlign.center),
              const SizedBox(height: 20),
              if (widget.test['is_live'] == true)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Your live result is saved. Answer review and leaderboards unlock after the scheduled test window closes. Open My Results & Test History after the test ends.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, height: 1.4),
                  ),
                )
              else ...[
                OutlinedButton.icon(
                  onPressed: attemptId == null ? null : () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AttemptReviewPage(
                      attemptId: attemptId!,
                      title: (widget.test['title'] ?? 'Test review').toString(),
                    )),
                  ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Review Answers'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => TestLeaderboardsPage(
                      testId: widget.test['id'].toString(),
                      testTitle: (widget.test['title'] ?? 'Test leaderboard').toString(),
                      isLive: widget.test['is_live'] == true,
                    ),
                  )),
                  icon: const Icon(Icons.leaderboard_outlined),
                  label: const Text('View Leaderboards'),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ],
          )),
        )) :
        Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('QUESTION ' + (currentIndex + 1).toString() + ' OF ' + total.toString(),
                  style: const TextStyle(fontSize: 12, letterSpacing: 1.1,
                    fontWeight: FontWeight.w800, color: Color(0xFF5D6480))),
                Text(answered.toString() + ' answered',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                    color: Color(0xFF6D5CE8))),
              ]),
              const SizedBox(height: 9),
              ClipRRect(borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : (currentIndex + 1) / total,
                  minHeight: 7, backgroundColor: const Color(0xFFE3E6F0),
                  color: const Color(0xFF6D5CE8))),
            ]),
          ),
          Expanded(child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(19, 20, 19, 22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF252F68), Color(0xFF5146A8)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(21),
                  boxShadow: const [BoxShadow(
                    color: Color(0x22252F68), blurRadius: 18, offset: Offset(0, 8))]),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20)),
                    child: Text(widget.test['is_live'] == true ? 'LIVE REASONING TEST' : 'REASONING PRACTICE',
                      style: const TextStyle(color: Colors.white, fontSize: 10,
                        letterSpacing: 1.2, fontWeight: FontWeight.w800))),
                  const SizedBox(height: 17),
                  Text('Q' + (q?['question_number'] ?? currentIndex + 1).toString(),
                    style: const TextStyle(color: Color(0xFFD9D5FF),
                      fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  Text(q?['prompt']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white, fontSize: 19,
                      height: 1.45, fontWeight: FontWeight.w700)),
                ]),
              ),
              if ((q?['image_url'] ?? '').toString().trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ClipRRect(borderRadius: BorderRadius.circular(16), child:
                  q!['image_url'].toString().toLowerCase().contains('.svg')
                    ? SvgPicture.network(q['image_url'].toString(), placeholderBuilder: (_) =>
                        const SizedBox(height: 150, child: Center(child: CircularProgressIndicator())))
                    : Image.network(q['image_url'].toString(), fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) => progress == null ? child
                          : const SizedBox(height: 150, child: Center(child: CircularProgressIndicator())),
                        errorBuilder: (context, error, stack) => const Padding(
                          padding: EdgeInsets.all(12), child: Text('Question image could not be loaded.')),
                      )),
              ],
              const SizedBox(height: 20),
              const Padding(padding: EdgeInsets.only(left: 3, bottom: 11),
                child: Text('SELECT ONE ANSWER', style: TextStyle(fontSize: 11,
                  letterSpacing: 1, color: Color(0xFF737B91), fontWeight: FontWeight.w800))),
              for (var i = 0; i < options.length; i++)
                optionTile(q!, i, options[i].toString()),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.info_outline, size: 16, color: Color(0xFF858BA0)),
                const SizedBox(width: 7),
                Expanded(child: Text(
                  'Correct +' + (widget.test['marks_per_question'] ?? 1).toString() +
                  '  ·  Negative −' + (widget.test['negative_marks'] ?? 0.333).toString(),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF858BA0)))),
              ]),
            ]),
          )),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Expanded(child: TextButton.icon(
                onPressed: showQuestionPalette,
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Question palette'))),
              Expanded(child: TextButton.icon(
                onPressed: submitting ? null : () async {
                  final id = questions[currentIndex]['id'].toString();
                  setState(() {
                    if (markedForReview.contains(id)) {
                      markedForReview.remove(id);
                    } else {
                      markedForReview.add(id);
                    }
                  });
                  await saveProgress();
                },
                icon: Icon(markedForReview.contains(q?['id']?.toString())
                  ? Icons.bookmark_added : Icons.bookmark_add_outlined),
                label: Text(markedForReview.contains(q?['id']?.toString())
                  ? 'Marked' : 'Mark review'))),
              Expanded(child: TextButton.icon(
                onPressed: answers.containsKey(q?['id']?.toString())
                  ? () => clearAnswer(q!['id'].toString()) : null,
                icon: const Icon(Icons.backspace_outlined),
                label: const Text('Clear'))),
            ]),
          ),
          SafeArea(top: false, child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: const BoxDecoration(color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE8EAF1)))),
            child: Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: currentIndex == 0 ? null : () => setState(() => currentIndex--),
                icon: const Icon(Icons.arrow_back_rounded), label: const Text('Previous'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 49),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(
                onPressed: submitting ? null : (currentIndex == total - 1
                  ? confirmSubmitTest : () => setState(() => currentIndex++)),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF5146A8),
                  minimumSize: const Size(0, 49),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                child: submitting
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(currentIndex == total - 1 ? 'Submit Test' : 'Next Question'),
                      const SizedBox(width: 6),
                      Icon(currentIndex == total - 1
                        ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 18),
                    ]))),
            ]),
          )),
          if (widget.test['is_live'] == true && q != null)
            LiveInteractionsPanel(
              key: ValueKey('live-${widget.test['id']}-${q['id']}'),
              testId: widget.test['id'].toString(),
              questionId: q['id'].toString(),
              reactionsEnabled: widget.test['reactions_enabled'] != false,
              giftsEnabled: widget.test['gifts_enabled'] != false,
              chatEnabled: widget.test['chat_enabled'] != false,
            ),
        ]),
    );
  }
}

