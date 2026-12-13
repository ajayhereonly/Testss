import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AcademyHubPage extends StatefulWidget {
  const AcademyHubPage({super.key});
  @override
  State<AcademyHubPage> createState() => _AcademyHubPageState();
}

class _AcademyHubPageState extends State<AcademyHubPage> {
  final SupabaseClient db = Supabase.instance.client;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> subjects = [], courses = [], chapters = [], materials = [];
  List<Map<String, dynamic>> assignments = [], submissions = [], doubts = [];
  List<Map<String, dynamic>> liveClasses = [], announcements = [], attendance = [], fees = [], leaderboard = [];

  String get userId => db.auth.currentUser!.id;

  @override
  void initState() { super.initState(); load(); }

  String value(dynamic v, [String fallback = '—']) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  String dateValue(dynamic v) {
    if (v == null) return 'Not scheduled';
    final parsed = DateTime.tryParse(v.toString());
    return parsed == null ? v.toString() : parsed.toLocal().toString().substring(0, 16);
  }

  List<Map<String, dynamic>> castRows(dynamic v) =>
      List<Map<String, dynamic>>.from(v as List);

  void message(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: isError ? Colors.red.shade700 : Colors.black87,
    ));
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final result = await Future.wait<dynamic>([
        db.from('academy_subjects').select().eq('is_published', true).order('sort_order'),
        db.from('academy_courses').select().eq('is_published', true).order('created_at', ascending: false),
        db.from('academy_chapters').select().eq('is_published', true).order('sort_order'),
        db.from('study_materials').select().eq('is_published', true).order('sort_order'),
        db.from('academy_assignments').select().eq('is_published', true).order('due_at'),
        db.from('assignment_submissions').select().eq('student_id', userId).order('submitted_at', ascending: false),
        db.from('student_doubts').select().eq('student_id', userId).order('created_at', ascending: false),
        db.from('academy_live_classes').select().eq('is_published', true).order('starts_at'),
        db.from('academy_announcements').select().eq('status', 'published').order('published_at', ascending: false),
        db.from('academy_attendance').select().eq('student_id', userId).order('session_date', ascending: false).limit(100),
        db.from('academy_fee_records').select().eq('student_id', userId).order('due_date', ascending: false),
        db.rpc('get_student_leaderboard', params: {'p_limit': 20}),
      ]);
      subjects = castRows(result[0]);
      courses = castRows(result[1]);
      chapters = castRows(result[2]);
      materials = castRows(result[3]);
      assignments = castRows(result[4]);
      submissions = castRows(result[5]);
      doubts = castRows(result[6]);
      liveClasses = castRows(result[7]);
      announcements = castRows(result[8]);
      attendance = castRows(result[9]);
      fees = castRows(result[10]);
      leaderboard = castRows(result[11]);
    } catch (e) {
      error = e.toString();
      if (mounted) message('Academy data could not be fully loaded: ' + e.toString(), isError: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> copyLink(String link) async {
    if (link.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: link));
    message('Link copied.');
  }

  Future<void> submitAssignment(Map<String, dynamic> assignment) async {
    final existing = submissions.where((row) =>
      row['assignment_id'].toString() == assignment['id'].toString()).toList();
    final answer = TextEditingController(
      text: existing.isEmpty ? '' : value(existing.first['submission_text'], ''));
    final file = TextEditingController(
      text: existing.isEmpty ? '' : value(existing.first['file_url'], ''));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(existing.isEmpty ? 'Submit assignment' : 'Update submission'),
      content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: answer, minLines: 4, maxLines: 8,
            decoration: const InputDecoration(labelText: 'Your answer', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: file,
            decoration: const InputDecoration(labelText: 'Optional file link', border: OutlineInputBorder())),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
      ],
    ));
    if (ok != true) return;
    if (answer.text.trim().isEmpty && file.text.trim().isEmpty) {
      message('Enter your answer or a file link.', isError: true);
      return;
    }
    try {
      final payload = {
        'assignment_id': assignment['id'], 'student_id': userId,
        'submission_text': answer.text.trim(),
        'file_url': file.text.trim().isEmpty ? null : file.text.trim(),
        'submitted_at': DateTime.now().toUtc().toIso8601String(), 'status': 'submitted',
      };
      if (existing.isEmpty) {
        await db.from('assignment_submissions').insert(payload);
      } else {
        await db.from('assignment_submissions').update(payload)
          .eq('id', existing.first['id']).eq('student_id', userId);
      }
      message('Assignment submitted.');
      await load();
    } catch (e) { message('Submission failed: ' + e.toString(), isError: true); }
  }

  Future<void> askDoubt() async {
    final title = TextEditingController();
    final question = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Ask a doubt'),
      content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(
            labelText: 'Topic / title', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: question, minLines: 4, maxLines: 7,
            decoration: const InputDecoration(labelText: 'Your question', border: OutlineInputBorder())),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
      ],
    ));
    if (ok != true) return;
    if (title.text.trim().isEmpty || question.text.trim().isEmpty) {
      message('Enter a title and question.', isError: true);
      return;
    }
    try {
      await db.from('student_doubts').insert({
        'student_id': userId, 'title': title.text.trim(),
        'question': question.text.trim(), 'status': 'open',
      });
      message('Doubt sent to the teacher.');
      await load();
    } catch (e) { message('Could not send doubt: ' + e.toString(), isError: true); }
  }

  Widget empty(String text) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: Text(text, textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.black54))),
  );

  Widget card(String title, String subtitle, Widget child, {Widget? trailing}) => Card(
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15),
      side: const BorderSide(color: Color(0xFFE5E7EF))),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          if (trailing != null) trailing,
        ]),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(subtitle, style: const TextStyle(color: Colors.black54, fontSize: 12)),
        ],
        const SizedBox(height: 8),
        child,
      ],
    )),
  );

  Widget learningTab() {
    if (subjects.isEmpty && courses.isEmpty && materials.isEmpty) return empty('No study material has been published yet.');
    final subjectNames = <String, String>{for (final x in subjects) x['id'].toString(): value(x['name'])};
    final chapterNames = <String, String>{for (final x in chapters) x['id'].toString(): value(x['title'])};
    return ListView(padding: const EdgeInsets.all(14), children: [
      if (subjects.isNotEmpty) card('Subjects', subjects.length.toString() + ' available',
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final item in subjects) Chip(label: Text(value(item['name']))),
        ])),
      for (final course in courses)
        card(value(course['title']),
          (subjectNames[course['subject_id']?.toString()] ?? value(course['level'], 'Course')) +
          ' · ' + value(course['description'], ''),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final ch in chapters.where((x) => x['course_id']?.toString() == course['id']?.toString()))
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                const Icon(Icons.menu_book_outlined, size: 17, color: Color(0xFF5146A8)),
                const SizedBox(width: 8), Expanded(child: Text(value(ch['title']))),
              ])),
          ])),
      if (materials.isNotEmpty) const Padding(
        padding: EdgeInsets.fromLTRB(2, 12, 2, 8),
        child: Text('STUDY MATERIAL', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 12))),
      for (final item in materials)
        card(value(item['title']),
          value(item['resource_type']).toUpperCase() + ' · ' +
          (chapterNames[item['chapter_id']?.toString()] ?? 'Study resource'),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (value(item['description'], '').isNotEmpty) Text(value(item['description'], '')),
            if (value(item['content_text'], '').isNotEmpty) ...[
              const SizedBox(height: 7), SelectableText(value(item['content_text'], '')),
            ],
            if (value(item['content_url'], '').isNotEmpty)
              Align(alignment: Alignment.centerRight, child: TextButton.icon(
                onPressed: () => copyLink(value(item['content_url'], '')),
                icon: const Icon(Icons.copy, size: 16), label: const Text('Copy resource link'))),
          ])),
    ]);
  }

  Widget assignmentsTab() {
    if (assignments.isEmpty) return empty('No assignments are available.');
    final byAssignment = <String, Map<String, dynamic>>{
      for (final x in submissions) x['assignment_id'].toString(): x,
    };
    return ListView(padding: const EdgeInsets.all(14), children: [
      for (final item in assignments)
        Builder(builder: (context) {
          final submitted = byAssignment[item['id'].toString()];
          return card(value(item['title']),
            'Due: ' + dateValue(item['due_at']) + ' · Max score: ' + value(item['max_score']),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (value(item['description'], '').isNotEmpty) Text(value(item['description'], '')),
              if (submitted != null) ...[
                const SizedBox(height: 8),
                Text('Status: ' + value(submitted['status']) + ' · Score: ' + value(submitted['score'], 'Pending'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                if (value(submitted['feedback'], '').isNotEmpty)
                  Text('Teacher feedback: ' + value(submitted['feedback'], '')),
              ],
              Align(alignment: Alignment.centerRight, child: FilledButton.tonal(
                onPressed: () => submitAssignment(item),
                child: Text(submitted == null ? 'Submit assignment' : 'Edit submission'))),
            ]),
            trailing: Icon(submitted == null ? Icons.pending_actions : Icons.check_circle,
              color: submitted == null ? Colors.orange : Colors.green),
          );
        }),
    ]);
  }

  Widget doubtsTab() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      child: SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: askDoubt, icon: const Icon(Icons.add_comment_outlined), label: const Text('Ask a doubt')))),
    Expanded(child: doubts.isEmpty ? empty('Your doubts and teacher replies will appear here.')
      : ListView(padding: const EdgeInsets.all(14), children: [
        for (final item in doubts)
          card(value(item['title']), value(item['status']).toUpperCase() + ' · ' + dateValue(item['created_at']),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value(item['question'], '')),
              if (value(item['answer'], '').isNotEmpty) ...[
                const Divider(height: 20),
                const Text('Teacher response', style: TextStyle(fontWeight: FontWeight.w800)),
                Text(value(item['answer'], '')),
              ],
            ])),
      ])),
  ]);

  Widget classesTab() => ListView(padding: const EdgeInsets.all(14), children: [
    const Text('LIVE CLASSES', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
    const SizedBox(height: 8),
    if (liveClasses.isEmpty) empty('No live classes are scheduled.')
    else for (final item in liveClasses)
      card(value(item['title']), dateValue(item['starts_at']) + ' · ' + value(item['duration_minutes']) + ' minutes',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (value(item['description'], '').isNotEmpty) Text(value(item['description'], '')),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: () => copyLink(value(item['meeting_url'], '')),
            icon: const Icon(Icons.copy, size: 16), label: const Text('Copy meeting link'))),
        ])),
    const Divider(height: 28),
    const Text('ACADEMY ANNOUNCEMENTS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
    const SizedBox(height: 8),
    if (announcements.isEmpty) empty('No announcements yet.')
    else for (final item in announcements)
      card(value(item['title']), dateValue(item['published_at']),
        SelectableText(value(item['body'], ''))),
  ]);

  Widget attendanceTab() {
    if (attendance.isEmpty) return empty('Attendance records are not available yet.');
    final present = attendance.where((x) => x['status'] == 'present').length;
    final absent = attendance.where((x) => x['status'] == 'absent').length;
    return ListView(padding: const EdgeInsets.all(14), children: [
      card('Attendance summary', attendance.length.toString() + ' recorded sessions',
        Text('Present: ' + present.toString() + ' · Absent: ' + absent.toString() +
          ' · Other: ' + (attendance.length - present - absent).toString(),
          style: const TextStyle(fontWeight: FontWeight.w700))),
      for (final item in attendance)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(item['status'] == 'present' ? Icons.check_circle
            : item['status'] == 'absent' ? Icons.cancel : Icons.info_outline,
            color: item['status'] == 'present' ? Colors.green : Colors.orange),
          title: Text(dateValue(item['session_date'])),
          subtitle: Text(value(item['status']).toUpperCase() + ' · ' + value(item['remarks'], '')),
        ),
    ]);
  }

  Widget feesTab() {
    final due = fees.where((x) => x['status'] == 'due' || x['status'] == 'overdue')
      .fold<double>(0, (sum, x) => sum + (double.tryParse(x['amount'].toString()) ?? 0));
    final paid = fees.where((x) => x['status'] == 'paid')
      .fold<double>(0, (sum, x) => sum + (double.tryParse(x['amount'].toString()) ?? 0));
    return ListView(padding: const EdgeInsets.all(14), children: [
      card('Fee summary', '',
        Row(children: [
          Expanded(child: Text('Paid\n₹' + paid.toStringAsFixed(2),
            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.green))),
          Expanded(child: Text('Due / overdue\n₹' + due.toStringAsFixed(2),
            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.deepOrange))),
        ])),
      if (fees.isEmpty) empty('No fee records have been added.')
      else for (final item in fees)
        card('₹' + value(item['amount']) + ' · ' + value(item['status']).toUpperCase(),
          'Due date: ' + dateValue(item['due_date']),
          Text([
            if (item['paid_at'] != null) 'Paid: ' + dateValue(item['paid_at']),
            if (value(item['reference'], '').isNotEmpty) 'Reference: ' + value(item['reference']),
            if (value(item['notes'], '').isNotEmpty) value(item['notes']),
          ].join(' · '))),
    ]);
  }

  Widget leaderboardTab() {
    if (leaderboard.isEmpty) return empty('Leaderboard will appear after students submit tests.');
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('ACADEMY TOP PERFORMERS', style: TextStyle(
        fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      for (final item in leaderboard)
        Card(elevation: 0, child: ListTile(
          leading: CircleAvatar(child: Text(value(item['rank']))),
          title: Text(value(item['display_name'], 'Student'), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(value(item['completed_tests']) + ' tests · ' + value(item['accuracy_percent']) + '% accuracy'),
          trailing: Text(value(item['avg_score']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        )),
    ]);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 7,
    child: Scaffold(
      backgroundColor: const Color(0xFFF5F6FB),
      appBar: AppBar(
        title: const Text('ACADEMY HUB', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [IconButton(onPressed: load, tooltip: 'Refresh', icon: const Icon(Icons.refresh))],
        bottom: const TabBar(isScrollable: true, tabs: [
          Tab(text: 'Learning'), Tab(text: 'Assignments'), Tab(text: 'Doubts'),
          Tab(text: 'Classes'), Tab(text: 'Attendance'), Tab(text: 'Fees'), Tab(text: 'Leaderboard'),
        ]),
      ),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error != null && subjects.isEmpty && assignments.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!)))
          : TabBarView(children: [
              learningTab(), assignmentsTab(), doubtsTab(), classesTab(),
              attendanceTab(), feesTab(), leaderboardTab(),
            ]),
    ),
  );
}
