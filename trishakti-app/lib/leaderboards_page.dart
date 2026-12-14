import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TestLeaderboardsPage extends StatefulWidget {
  const TestLeaderboardsPage({super.key, required this.testId, required this.testTitle, this.isLive = false});
  final String testId;
  final String testTitle;
  final bool isLive;

  @override
  State<TestLeaderboardsPage> createState() => _TestLeaderboardsPageState();
}

class _TestLeaderboardsPageState extends State<TestLeaderboardsPage>
    with SingleTickerProviderStateMixin {
  final SupabaseClient db = Supabase.instance.client;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> firstAttempt = [];
  List<Map<String, dynamic>> bestAttempt = [];
  final Map<String, Map<String, dynamic>> reviews = {};
  final Set<String> loadingReviews = {};
  final Map<String, String> reviewErrors = {};
  late final TabController tabs;

  String? get currentUserId => db.auth.currentUser?.id;
  bool get isTeacher {
    final metadata = db.auth.currentUser?.appMetadata ?? {};
    return metadata['role'] == 'teacher' || metadata['app_role'] == 'teacher';
  }

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: widget.isLive ? 1 : 2, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  String _reviewKey(Map<String, dynamic> row) =>
      '${row['student_id']}_${row['attempt_number'] ?? 1}';

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final response = await db.rpc(
        'get_test_leaderboards',
        params: {'p_test_id': widget.testId},
      );
      if (response is! Map) throw Exception('Unexpected leaderboard response.');
      firstAttempt = (response['first_attempt'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      bestAttempt = (response['best_attempt'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      reviews.clear();
      loadingReviews.clear();
      reviewErrors.clear();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadReview(Map<String, dynamic> row) async {
    final key = _reviewKey(row);
    if (reviews.containsKey(key) || loadingReviews.contains(key)) return;
    if (!isTeacher && row['student_id']?.toString() != currentUserId) return;

    setState(() {
      loadingReviews.add(key);
      reviewErrors.remove(key);
    });
    try {
      final response = await db.rpc('get_test_attempt_review', params: {
        'p_test_id': widget.testId,
        'p_student_id': row['student_id'],
        'p_attempt_number': int.tryParse((row['attempt_number'] ?? 1).toString()) ?? 1,
      });
      if (response is! Map) throw Exception('Unexpected answer-sheet response.');
      reviews[key] = Map<String, dynamic>.from(response);
    } catch (e) {
      reviewErrors[key] = e.toString();
    } finally {
      if (mounted) setState(() => loadingReviews.remove(key));
    }
  }

  Widget _questionReviewCard(Map<String, dynamic> question) {
    final rawOptions = question['options'];
    final options = rawOptions is List ? rawOptions : <dynamic>[];
    final selected = int.tryParse((question['selected_option'] ?? '').toString());
    final correct = int.tryParse((question['correct_option'] ?? '').toString());
    final status = (question['status'] ?? 'unverified').toString();
    final statusColor = status == 'correct'
        ? const Color(0xFF23834A)
        : status == 'wrong'
            ? const Color(0xFFBE3C3C)
            : const Color(0xFF777777);

    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE7E9F0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(
            'Question ${question['question_number'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w900),
          )),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(status.toUpperCase(), style: TextStyle(
              color: statusColor, fontSize: 10, fontWeight: FontWeight.w900,
            )),
          ),
        ]),
        const SizedBox(height: 7),
        Text((question['prompt'] ?? '').toString(),
          style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
        const SizedBox(height: 9),
        for (var i = 0; i < options.length; i++) Builder(builder: (context) {
          final isCorrect = correct != null && i == correct;
          final isSelected = selected != null && i == selected;
          final color = isCorrect
              ? const Color(0xFF23834A)
              : isSelected
                  ? const Color(0xFFBE3C3C)
                  : const Color(0xFFE7E9F0);
          final background = isCorrect
              ? const Color(0xFFE8F5EC)
              : isSelected
                  ? const Color(0xFFFFEEEE)
                  : const Color(0xFFFAFAFC);
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: color),
            ),
            child: Row(children: [
              Text('${String.fromCharCode(65 + i)}. ',
                style: const TextStyle(fontWeight: FontWeight.w900)),
              Expanded(child: Text(options[i].toString())),
              if (isCorrect) const Icon(Icons.check_circle, color: Color(0xFF23834A), size: 18)
              else if (isSelected) const Icon(Icons.cancel, color: Color(0xFFBE3C3C), size: 18),
            ]),
          );
        }),
        if ((question['explanation'] ?? '').toString().trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('Explanation: ${question['explanation']}',
            style: const TextStyle(color: Colors.black54, height: 1.35)),
        ],
      ]),
    );
  }

  Widget _reviewContent(Map<String, dynamic> row) {
    final key = _reviewKey(row);
    if (loadingReviews.contains(key)) {
      return const Padding(
        padding: EdgeInsets.all(22),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (reviewErrors.containsKey(key)) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text('Could not load answer sheet: ${reviewErrors[key]}',
          style: const TextStyle(color: Colors.red)),
      );
    }
    final review = reviews[key];
    if (review == null) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: Text('Expand to load the submitted answer sheet.'),
      );
    }
    final questions = (review['questions'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          '${review['student_first_name'] ?? 'Student'} · Attempt ${review['attempt_number'] ?? 1} · '
          '${review['correct_count'] ?? 0} correct · ${review['wrong_count'] ?? 0} wrong · '
          '${review['unanswered_count'] ?? 0} skipped',
          style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF5146A8)),
        ),
        for (final question in questions) _questionReviewCard(question),
      ]),
    );
  }

  Widget _rankedCard(Map<String, dynamic> row, {required bool best}) {
    final rank = int.tryParse((row['rank'] ?? 0).toString()) ?? 0;
    final score = num.tryParse((row['score'] ?? 0).toString()) ?? 0;
    final name = (row['first_name'] ?? 'Student').toString();
    final studentId = row['student_id']?.toString();
    final canView = isTeacher || currentUserId != null;
    final color = rank == 1 ? const Color(0xFFFFD166)
        : rank == 2 ? const Color(0xFFC7D2E2)
        : rank == 3 ? const Color(0xFFE7B18B)
        : const Color(0xFFEDE9FE);
    final summary = 'Attempt ${row['attempt_number'] ?? 1} · '
        '${row['correct_count'] ?? 0} correct · '
        '${row['wrong_count'] ?? 0} wrong · '
        '${row['unanswered_count'] ?? 0} skipped';

    if (!canView) {
      return Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: Color(0xFFE8EAF1)),
        ),
        child: ListTile(
          leading: CircleAvatar(backgroundColor: color,
            child: Text(rank.toString(), style: const TextStyle(fontWeight: FontWeight.w900))),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('$summary\nSubmit the test to unlock answer-sheet details.'),
          isThreeLine: true,
          trailing: Text(score.toStringAsFixed(2),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
      );
    }

    final key = _reviewKey(row);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: rank <= 3
          ? const Color(0xFFE1D8FF) : const Color(0xFFE8EAF1)),
      ),
      child: ExpansionTile(
        key: PageStorageKey("${best ? 'best' : 'first'}-$key"),
        leading: CircleAvatar(backgroundColor: color,
          child: Text(rank.toString(), style: const TextStyle(fontWeight: FontWeight.w900))),
        title: Row(children: [
          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w800))),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(score.toStringAsFixed(2),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const Text('MARKS', style: TextStyle(
              fontSize: 9, letterSpacing: 1, color: Colors.black45,
              fontWeight: FontWeight.w700)),
          ]),
        ]),
        subtitle: Text(summary),
        onExpansionChanged: (expanded) {
          if (expanded) _loadReview(row);
        },
        children: [_reviewContent(row)],
      ),
    );
  }

  Widget leaderboard(List<Map<String, dynamic>> rows, {required bool best}) {
    if (rows.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('No submitted results are available yet.',
          style: const TextStyle(color: Colors.black54)),
      ));
    }
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF202A5A), Color(0xFF6553B9)],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(best ? 'BEST SCORE RANKING' : 'OFFICIAL FIRST ATTEMPT',
              style: const TextStyle(color: Colors.white70, fontSize: 11,
                fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            const SizedBox(height: 7),
            Text('${rows.length} students ranked',
              style: const TextStyle(color: Colors.white, fontSize: 20,
                fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(best
              ? 'Each student is ranked by their highest score from up to two attempts.'
              : 'This ranking is locked to each student’s first submitted attempt.',
              style: const TextStyle(color: Colors.white70, height: 1.35)),
          ]),
        ),
        const SizedBox(height: 12),
        for (final row in rows) _rankedCard(row, best: best),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: Text(widget.testTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      bottom: TabBar(
        controller: tabs,
        labelColor: const Color(0xFF5146A8),
        unselectedLabelColor: Colors.black54,
        indicatorColor: const Color(0xFF5146A8),
        tabs: widget.isLive
          ? const [Tab(text: 'Official First Attempt')]
          : const [
              Tab(text: 'First Attempt'),
              Tab(text: 'Best Score'),
            ],
      ),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load leaderboard: $error',
              textAlign: TextAlign.center)))
        : TabBarView(
            controller: tabs,
            children: widget.isLive
              ? [leaderboard(firstAttempt, best: false)]
              : [
                  leaderboard(firstAttempt, best: false),
                  leaderboard(bestAttempt, best: true),
                ],
          ),
  );
}
