import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TeacherAcademyPage extends StatefulWidget {
  const TeacherAcademyPage({super.key});
  @override
  State<TeacherAcademyPage> createState() => _TeacherAcademyPageState();
}

class _TeacherAcademyPageState extends State<TeacherAcademyPage> {
  final SupabaseClient db = Supabase.instance.client;
  bool loading = true;
  Map<String, List<Map<String, dynamic>>> data = {};

  String get teacherId => db.auth.currentUser!.id;
  List<Map<String, dynamic>> get subjects => data['academy_subjects'] ?? [];
  List<Map<String, dynamic>> get courses => data['academy_courses'] ?? [];
  List<Map<String, dynamic>> get chapters => data['academy_chapters'] ?? [];
  List<Map<String, dynamic>> get materials => data['study_materials'] ?? [];
  List<Map<String, dynamic>> get batches => data['academy_batches'] ?? [];
  List<Map<String, dynamic>> get assignments => data['academy_assignments'] ?? [];
  List<Map<String, dynamic>> get submissions => data['assignment_submissions'] ?? [];
  List<Map<String, dynamic>> get classes => data['academy_live_classes'] ?? [];
  List<Map<String, dynamic>> get announcements => data['academy_announcements'] ?? [];
  List<Map<String, dynamic>> get doubts => data['student_doubts'] ?? [];
  List<Map<String, dynamic>> get attendance => data['academy_attendance'] ?? [];
  List<Map<String, dynamic>> get fees => data['academy_fee_records'] ?? [];

  @override
  void initState() { super.initState(); load(); }

  String val(dynamic value, [String fallback = '—']) {
    final text = (value ?? '').toString().trim();
    return text.isEmpty ? fallback : text;
  }

  void notify(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red.shade700 : Colors.black87,
    ));
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      const tableNames = [
        'academy_subjects','academy_courses','academy_chapters','study_materials',
        'academy_batches','academy_batch_students','academy_assignments',
        'assignment_submissions','academy_live_classes','academy_announcements',
        'student_doubts','academy_attendance','academy_fee_records','Students',
      ];
      final results = await Future.wait<dynamic>([
        db.from('academy_subjects').select().order('created_at', ascending: false),
        db.from('academy_courses').select().order('created_at', ascending: false),
        db.from('academy_chapters').select().order('created_at', ascending: false),
        db.from('study_materials').select().order('created_at', ascending: false),
        db.from('academy_batches').select().order('created_at', ascending: false),
        db.from('academy_batch_students').select(),
        db.from('academy_assignments').select().order('created_at', ascending: false),
        db.from('assignment_submissions').select().order('submitted_at', ascending: false),
        db.from('academy_live_classes').select().order('starts_at'),
        db.from('academy_announcements').select().order('created_at', ascending: false),
        db.from('student_doubts').select().order('created_at', ascending: false),
        db.from('academy_attendance').select().order('session_date', ascending: false).limit(300),
        db.from('academy_fee_records').select().order('created_at', ascending: false).limit(300),
        db.from('Students').select('user_id,full_name,email,mobile'),
      ]);
      final next = <String, List<Map<String, dynamic>>>{};
      for (var i = 0; i < tableNames.length; i++) {
        next[tableNames[i]] = List<Map<String, dynamic>>.from(results[i] as List);
      }
      data = next;
    } catch (e) {
      notify('Could not load academy management data: ' + e.toString(), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<Map<String, String>?> form(
    String title,
    List<Map<String, Object>> fields,
  ) async {
    final controllers = <String, TextEditingController>{
      for (final field in fields)
        field['key'] as String: TextEditingController(text: (field['initial'] ?? '').toString()),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final field in fields) ...[
                  TextField(
                    controller: controllers[field['key'] as String],
                    maxLines: field['multiline'] == true ? 4 : 1,
                    keyboardType: field['numeric'] == true ? TextInputType.number : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: field['label'] as String,
                      hintText: (field['hint'] ?? '').toString().isEmpty ? null : field['hint'] as String,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) {
      for (final controller in controllers.values) { controller.dispose(); }
      return null;
    }
    final result = <String, String>{
      for (final entry in controllers.entries) entry.key: entry.value.text.trim(),
    };
    for (final controller in controllers.values) { controller.dispose(); }
    return result;
  }

  Future<void> insertRow(String table, Map<String, dynamic> payload, String success) async {
    try {
      await db.from(table).insert(payload);
      notify(success);
      await load();
    } catch (e) {
      notify('Save failed: ' + e.toString(), error: true);
    }
  }

  Future<void> addSubject() async {
    final f = await form('Add subject', [
      {'key':'name','label':'Subject name'},
      {'key':'description','label':'Description','multiline':true},
    ]);
    if (f == null) return;
    if ((f['name'] ?? '').isEmpty) { notify('Subject name is required.', error:true); return; }
    await insertRow('academy_subjects', {
      'name': f['name'], 'description': f['description'] ?? '',
      'sort_order': subjects.length, 'is_published': false, 'created_by': teacherId,
    }, 'Subject created as draft.');
  }

  Future<void> addCourse() async {
    if (subjects.isEmpty) { notify('Create a subject first.', error:true); return; }
    final f = await form('Add course', [
      {'key':'subject_id','label':'Subject ID (copy from Subjects list)'},
      {'key':'title','label':'Course title'},
      {'key':'description','label':'Description','multiline':true},
      {'key':'level','label':'Level (e.g. Beginner / CET / Air Force)'},
    ]);
    if (f == null) return;
    if ((f['title'] ?? '').isEmpty) { notify('Course title is required.', error:true); return; }
    final subjectId = (f['subject_id'] ?? '').isEmpty ? null : f['subject_id'];
    if (subjectId != null && !subjects.any((x) => x['id'].toString() == subjectId)) {
      notify('Subject ID does not match a subject in your list.', error:true); return;
    }
    await insertRow('academy_courses', {
      'subject_id': subjectId, 'title': f['title'], 'description': f['description'] ?? '',
      'level': f['level'] ?? '', 'is_published': false, 'created_by': teacherId,
    }, 'Course created as draft.');
  }

  Future<void> addChapter() async {
    final f = await form('Add chapter', [
      {'key':'course_id','label':'Course ID (copy from Courses list)'},
      {'key':'title','label':'Chapter title'},
      {'key':'description','label':'Description','multiline':true},
    ]);
    if (f == null) return;
    if ((f['course_id'] ?? '').isEmpty || (f['title'] ?? '').isEmpty) {
      notify('Course ID and chapter title are required.', error:true); return;
    }
    if (!courses.any((x) => x['id'].toString() == f['course_id'])) {
      notify('Course ID does not match your courses.', error:true); return;
    }
    await insertRow('academy_chapters', {
      'course_id': f['course_id'], 'title': f['title'], 'description': f['description'] ?? '',
      'sort_order': chapters.length, 'is_published': false, 'created_by': teacherId,
    }, 'Chapter created as draft.');
  }

  Future<void> addMaterial() async {
    final f = await form('Add study material', [
      {'key':'chapter_id','label':'Chapter ID (copy from Chapters list)'},
      {'key':'title','label':'Material title'},
      {'key':'resource_type','label':'Type: note / pdf / video / link'},
      {'key':'description','label':'Description'},
      {'key':'content_url','label':'Content URL (required for PDF / video / link)'},
      {'key':'content_text','label':'Note text (required when type is note)','multiline':true},
    ]);
    if (f == null) return;
    final type = (f['resource_type'] ?? 'note').toLowerCase();
    if ((f['title'] ?? '').isEmpty || !['note','pdf','video','link'].contains(type)) {
      notify('Enter a title and valid resource type: note, pdf, video or link.', error:true); return;
    }
    if ((f['chapter_id'] ?? '').isNotEmpty &&
        !chapters.any((x) => x['id'].toString() == f['chapter_id'])) {
      notify('Chapter ID does not match your chapters.', error:true); return;
    }
    if (type == 'note' && (f['content_text'] ?? '').isEmpty) {
      notify('Note content is required.', error:true); return;
    }
    if (type != 'note' && (f['content_url'] ?? '').isEmpty) {
      notify('A content URL is required for this type.', error:true); return;
    }
    await insertRow('study_materials', {
      'chapter_id': (f['chapter_id'] ?? '').isEmpty ? null : f['chapter_id'],
      'title': f['title'], 'description': f['description'] ?? '', 'resource_type': type,
      'content_url': (f['content_url'] ?? '').isEmpty ? null : f['content_url'],
      'content_text': (f['content_text'] ?? '').isEmpty ? null : f['content_text'],
      'is_published': false, 'sort_order': materials.length, 'created_by': teacherId,
    }, 'Study material created as draft.');
  }

  Future<void> addBatch() async {
    final f = await form('Create batch', [
      {'key':'course_id','label':'Course ID (copy from Courses list)'},
      {'key':'name','label':'Batch name'},
      {'key':'starts_on','label':'Start date (YYYY-MM-DD)'},
      {'key':'ends_on','label':'End date (YYYY-MM-DD)'},
    ]);
    if (f == null) return;
    if ((f['name'] ?? '').isEmpty || (f['course_id'] ?? '').isEmpty) {
      notify('Batch name and course ID are required.', error:true); return;
    }
    if (!courses.any((x) => x['id'].toString() == f['course_id'])) {
      notify('Course ID does not match your courses.', error:true); return;
    }
    await insertRow('academy_batches', {
      'course_id': f['course_id'], 'name': f['name'],
      'starts_on': (f['starts_on'] ?? '').isEmpty ? null : f['starts_on'],
      'ends_on': (f['ends_on'] ?? '').isEmpty ? null : f['ends_on'],
      'is_active': true, 'created_by': teacherId,
    }, 'Batch created.');
  }

  Future<void> assignStudent() async {
    final f = await form('Add student to batch', [
      {'key':'batch_id','label':'Batch ID'},
      {'key':'student_id','label':'Student user ID (UUID)'},
    ]);
    if (f == null) return;
    if (!(batches.any((x) => x['id'].toString() == f['batch_id'])) ||
        !(data['Students'] ?? []).any((x) => x['user_id'].toString() == f['student_id'])) {
      notify('Batch ID or student user ID is not in the loaded lists.', error:true); return;
    }
    await insertRow('academy_batch_students', {
      'batch_id': f['batch_id'], 'student_id': f['student_id'], 'assigned_by': teacherId,
    }, 'Student added to batch.');
  }

  Future<void> addAssignment() async {
    final f = await form('Create assignment', [
      {'key':'title','label':'Assignment title'},
      {'key':'description','label':'Instructions','multiline':true},
      {'key':'batch_id','label':'Optional batch ID'},
      {'key':'chapter_id','label':'Optional chapter ID'},
      {'key':'due_at','label':'Due date/time (ISO format)'},
      {'key':'max_score','label':'Maximum score','initial':'100','numeric':true},
    ]);
    if (f == null) return;
    if ((f['title'] ?? '').isEmpty) { notify('Assignment title is required.', error:true); return; }
    await insertRow('academy_assignments', {
      'title': f['title'], 'description': f['description'] ?? '',
      'batch_id': (f['batch_id'] ?? '').isEmpty ? null : f['batch_id'],
      'chapter_id': (f['chapter_id'] ?? '').isEmpty ? null : f['chapter_id'],
      'due_at': (f['due_at'] ?? '').isEmpty ? null : f['due_at'],
      'max_score': double.tryParse(f['max_score'] ?? '100') ?? 100,
      'is_published': false, 'created_by': teacherId,
    }, 'Assignment created as draft.');
  }

  Future<void> addLiveClass() async {
    final f = await form('Schedule live class', [
      {'key':'title','label':'Class title'},
      {'key':'description','label':'Description'},
      {'key':'batch_id','label':'Optional batch ID'},
      {'key':'meeting_url','label':'HTTPS meeting link'},
      {'key':'starts_at','label':'Start time (ISO format)'},
      {'key':'duration_minutes','label':'Duration in minutes','initial':'60','numeric':true},
    ]);
    if (f == null) return;
    if ((f['title'] ?? '').isEmpty || !(f['meeting_url'] ?? '').startsWith('https://') ||
        DateTime.tryParse(f['starts_at'] ?? '') == null) {
      notify('Enter a title, HTTPS meeting link and valid start date/time.', error:true); return;
    }
    await insertRow('academy_live_classes', {
      'title': f['title'], 'description': f['description'] ?? '',
      'batch_id': (f['batch_id'] ?? '').isEmpty ? null : f['batch_id'],
      'meeting_url': f['meeting_url'], 'starts_at': f['starts_at'],
      'duration_minutes': int.tryParse(f['duration_minutes'] ?? '60') ?? 60,
      'is_published': false, 'created_by': teacherId,
    }, 'Live class saved as draft.');
  }

  Future<void> addAnnouncement() async {
    final f = await form('Create announcement', [
      {'key':'title','label':'Title'},
      {'key':'body','label':'Message','multiline':true},
      {'key':'target_batch_id','label':'Optional batch ID'},
      {'key':'target_student_id','label':'Optional student UUID'},
      {'key':'status','label':'Status: draft or published','initial':'draft'},
    ]);
    if (f == null) return;
    if ((f['title'] ?? '').isEmpty || (f['body'] ?? '').isEmpty) {
      notify('Announcement title and message are required.', error:true); return;
    }
    final status = (f['status'] ?? 'draft').toLowerCase();
    if (!['draft','published'].contains(status)) {
      notify('Status must be draft or published.', error:true); return;
    }
    await insertRow('academy_announcements', {
      'title': f['title'], 'body': f['body'],
      'target_batch_id': (f['target_batch_id'] ?? '').isEmpty ? null : f['target_batch_id'],
      'target_student_id': (f['target_student_id'] ?? '').isEmpty ? null : f['target_student_id'],
      'status': status, 'published_at': status == 'published' ? DateTime.now().toUtc().toIso8601String() : null,
      'created_by': teacherId,
    }, 'Announcement saved.');
  }

  Future<void> answerDoubt(Map<String, dynamic> doubt) async {
    final f = await form('Reply to doubt', [
      {'key':'answer','label':'Your answer','multiline':true},
      {'key':'status','label':'Status: answered or closed','initial':'answered'},
    ]);
    if (f == null || (f['answer'] ?? '').isEmpty) return;
    final status = (f['status'] ?? 'answered').toLowerCase();
    if (!['answered','closed'].contains(status)) {
      notify('Status must be answered or closed.', error:true); return;
    }
    try {
      await db.from('student_doubts').update({
        'answer': f['answer'], 'status': status, 'answered_by': teacherId,
        'answered_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', doubt['id']);
      notify('Doubt response saved.');
      await load();
    } catch (e) { notify('Could not save response: ' + e.toString(), error:true); }
  }

  Future<void> markAttendance() async {
    final f = await form('Mark attendance', [
      {'key':'batch_id','label':'Batch ID'},
      {'key':'student_id','label':'Student user UUID'},
      {'key':'session_date','label':'Date (YYYY-MM-DD)','initial':DateTime.now().toIso8601String().substring(0,10)},
      {'key':'status','label':'Status: present / absent / late / excused','initial':'present'},
      {'key':'remarks','label':'Optional remarks'},
    ]);
    if (f == null) return;
    final status = (f['status'] ?? 'present').toLowerCase();
    if (!['present','absent','late','excused'].contains(status) ||
        !batches.any((x) => x['id'].toString() == f['batch_id']) ||
        !(data['Students'] ?? []).any((x) => x['user_id'].toString() == f['student_id'])) {
      notify('Check batch, student UUID and attendance status.', error:true); return;
    }
    await insertRow('academy_attendance', {
      'batch_id': f['batch_id'], 'student_id': f['student_id'],
      'session_date': f['session_date'], 'status': status,
      'remarks': f['remarks'] ?? '', 'marked_by': teacherId,
    }, 'Attendance marked.');
  }

  Future<void> addFeeRecord() async {
    final f = await form('Record student fee', [
      {'key':'student_id','label':'Student user UUID'},
      {'key':'batch_id','label':'Optional batch ID'},
      {'key':'amount','label':'Amount (INR)','numeric':true},
      {'key':'due_date','label':'Due date (YYYY-MM-DD)'},
      {'key':'status','label':'Status: due / paid / overdue / waived','initial':'due'},
      {'key':'reference','label':'Payment reference (optional)'},
      {'key':'notes','label':'Notes (optional)'},
    ]);
    if (f == null) return;
    final status = (f['status'] ?? 'due').toLowerCase();
    final amount = double.tryParse(f['amount'] ?? '');
    if (!(data['Students'] ?? []).any((x) => x['user_id'].toString() == f['student_id']) ||
        amount == null || amount < 0 ||
        !['due','paid','overdue','waived'].contains(status)) {
      notify('Check student UUID, amount and fee status.', error:true); return;
    }
    await insertRow('academy_fee_records', {
      'student_id': f['student_id'],
      'batch_id': (f['batch_id'] ?? '').isEmpty ? null : f['batch_id'],
      'amount': amount, 'currency': 'INR',
      'due_date': (f['due_date'] ?? '').isEmpty ? null : f['due_date'],
      'paid_at': status == 'paid' ? DateTime.now().toUtc().toIso8601String() : null,
      'status': status, 'reference': f['reference'] ?? '', 'notes': f['notes'] ?? '',
      'recorded_by': teacherId,
    }, 'Fee record saved.');
  }

  Future<void> gradeSubmission(Map<String, dynamic> item) async {
    final f = await form('Grade submission', [
      {'key':'score','label':'Score','initial':val(item['score'], '0'),'numeric':true},
      {'key':'feedback','label':'Feedback','multiline':true},
    ]);
    if (f == null) return;
    try {
      await db.from('assignment_submissions').update({
        'score': double.tryParse(f['score'] ?? '0') ?? 0,
        'feedback': f['feedback'] ?? '', 'status': 'reviewed',
        'graded_by': teacherId, 'graded_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', item['id']);
      notify('Submission graded.');
      await load();
    } catch (e) { notify('Grading failed: ' + e.toString(), error:true); }
  }

  Future<void> togglePublished(String table, Map<String, dynamic> item, String field) async {
    try {
      if (table == 'academy_announcements') {
        final nextStatus = item['status'] == 'published' ? 'archived' : 'published';
        await db.from(table).update({
          'status': nextStatus,
          'published_at': nextStatus == 'published'
              ? DateTime.now().toUtc().toIso8601String()
              : item['published_at'],
        }).eq('id', item['id']);
        notify(nextStatus == 'published' ? 'Announcement published.' : 'Announcement archived.');
      } else {
        final next = item[field] == true ? false : true;
        await db.from(table).update({field: next}).eq('id', item['id']);
        notify(next ? 'Published.' : 'Moved to draft.');
      }
      await load();
    } catch (e) { notify('Update failed: ' + e.toString(), error:true); }
  }

  Widget idLine(Map<String, dynamic> row) => Row(children: [
    Expanded(child: Text(val(row['id']), maxLines: 1, overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 10, color: Colors.black54))),
    IconButton(tooltip:'Copy ID', onPressed: () async {
      await Clipboard.setData(ClipboardData(text: val(row['id'], '')));
      notify('ID copied.');
    }, icon: const Icon(Icons.copy, size: 15)),
  ]);

  Widget itemCard(String title, String subtitle, Map<String, dynamic> row, {List<Widget> actions = const []}) =>
    Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFE5E7EF))),
      child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top:4),
            child: Text(subtitle, style: const TextStyle(fontSize:12,color:Colors.black54))),
          idLine(row),
          if (actions.isNotEmpty) Wrap(spacing:8, children: actions),
        ],
      )),
    );

  Widget actionButton(String label, VoidCallback action) =>
    OutlinedButton(onPressed: action, child: Text(label));

  Widget listTab(List<Widget> children) => RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(14), children: children),
  );

  Widget curriculumTab() => listTab([
    Row(children: [
      Expanded(child: Text('SUBJECTS', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing:1))),
      actionButton('Add subject', addSubject),
    ]),
    if (subjects.isEmpty) const Text('No subjects yet.'),
    for (final x in subjects) itemCard(val(x['name']), val(x['description'], ''), x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('academy_subjects',x,'is_published'))]),
    const Divider(height:26),
    Row(children:[Expanded(child:Text('COURSES',style:const TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Add course',addCourse)]),
    if(courses.isEmpty) const Text('No courses yet.'),
    for(final x in courses) itemCard(val(x['title']),val(x['level'],''),x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('academy_courses',x,'is_published'))]),
    const Divider(height:26),
    Row(children:[Expanded(child:Text('CHAPTERS',style:const TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Add chapter',addChapter)]),
    if(chapters.isEmpty) const Text('No chapters yet.'),
    for(final x in chapters) itemCard(val(x['title']),val(x['description'],''),x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('academy_chapters',x,'is_published'))]),
    const Divider(height:26),
    Row(children:[Expanded(child:Text('STUDY MATERIAL',style:const TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Add material',addMaterial)]),
    if(materials.isEmpty) const Text('No study materials yet.'),
    for(final x in materials) itemCard(val(x['title']),val(x['resource_type']).toUpperCase(),x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('study_materials',x,'is_published'))]),
  ]);

  Widget batchesTab() => listTab([
    Row(children:[const Expanded(child:Text('BATCHES',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Create batch',addBatch),]),
    if(batches.isEmpty) const Text('No batches yet.'),
    for(final x in batches) itemCard(val(x['name']), 'Active: ' + val(x['is_active']), x,
      actions:[actionButton('Assign student',assignStudent)]),
    const Divider(height:20),
    const Text('ENROLMENTS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),
    for(final x in (data['academy_batch_students'] ?? []))
      itemCard('Student: ' + val(x['student_id']), 'Batch: ' + val(x['batch_id']), x),
  ]);

  Widget assignmentsTab() => listTab([
    Row(children:[const Expanded(child:Text('ASSIGNMENTS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Create assignment',addAssignment)]),
    if(assignments.isEmpty) const Text('No assignments yet.'),
    for(final x in assignments) itemCard(val(x['title']), 'Published: ' + val(x['is_published']) + ' · Due: ' + val(x['due_at']), x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('academy_assignments',x,'is_published'))]),
    const Divider(height:22),
    const Text('STUDENT SUBMISSIONS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),
    if(submissions.isEmpty) const Text('No submissions yet.'),
    for(final x in submissions) itemCard('Student: ' + val(x['student_id']), 'Assignment: ' + val(x['assignment_id']) + ' · ' + val(x['status']), x,
      actions:[actionButton('Grade',()=>gradeSubmission(x))]),
  ]);

  Widget classesTab() => listTab([
    Row(children:[const Expanded(child:Text('LIVE CLASSES',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Schedule class',addLiveClass)]),
    if(classes.isEmpty) const Text('No classes yet.'),
    for(final x in classes) itemCard(val(x['title']), val(x['starts_at']) + ' · ' + val(x['meeting_url']), x,
      actions:[actionButton(x['is_published']==true?'Unpublish':'Publish',()=>togglePublished('academy_live_classes',x,'is_published'))]),
    const Divider(height:22),
    Row(children:[const Expanded(child:Text('ANNOUNCEMENTS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('New notice',addAnnouncement)]),
    if(announcements.isEmpty) const Text('No announcements yet.'),
    for(final x in announcements) itemCard(val(x['title']), val(x['status']), x,
      actions:[actionButton(x['status']=='published'?'Archive':'Publish',()=>togglePublished('academy_announcements',x,'status'))]),
  ]);

  Widget doubtsTab() => listTab([
    const Text('STUDENT DOUBTS',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1)),
    if(doubts.isEmpty) const Text('No doubts yet.'),
    for(final x in doubts) itemCard(val(x['title']), val(x['status']).toUpperCase() + ' · Student: ' + val(x['student_id']), x,
      actions:[actionButton('Open / reply',()=>answerDoubt(x))]),
  ]);

  Widget operationsTab() => listTab([
    Row(children:[const Expanded(child:Text('ATTENDANCE',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Mark attendance',markAttendance)]),
    if(attendance.isEmpty) const Text('No attendance entries yet.'),
    for(final x in attendance.take(50)) itemCard(val(x['session_date']) + ' · ' + val(x['status']), 'Student: ' + val(x['student_id']), x),
    const Divider(height:24),
    Row(children:[const Expanded(child:Text('FEES',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1))),actionButton('Record fee',addFeeRecord)]),
    if(fees.isEmpty) const Text('No fee records yet.'),
    for(final x in fees.take(50)) itemCard('₹' + val(x['amount']) + ' · ' + val(x['status']), 'Student: ' + val(x['student_id']) + ' · Due: ' + val(x['due_date']), x),
  ]);

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 6,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('ACADEMY MANAGER',style:TextStyle(fontWeight:FontWeight.w900)),
        actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh),tooltip:'Refresh')],
        bottom: const TabBar(isScrollable:true,tabs:[
          Tab(text:'Curriculum'),Tab(text:'Batches'),Tab(text:'Assignments'),
          Tab(text:'Classes'),Tab(text:'Doubts'),Tab(text:'Operations'),
        ]),
      ),
      body: loading
        ? const Center(child:CircularProgressIndicator())
        : TabBarView(children:[
            curriculumTab(),batchesTab(),assignmentsTab(),classesTab(),doubtsTab(),operationsTab(),
          ]),
    ),
  );
}
