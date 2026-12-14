import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TestLeaderboardsPage extends StatefulWidget {
  const TestLeaderboardsPage({super.key, required this.testId, required this.testTitle});
  final String testId;
  final String testTitle;

  @override
  State<TestLeaderboardsPage> createState() => _TestLeaderboardsPageState();
}

class _TestLeaderboardsPageState extends State<TestLeaderboardsPage>
    with SingleTickerProviderStateMixin {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> firstAttempt = [];
  List<Map<String, dynamic>> bestAttempt = [];
  late final TabController tabs;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this);
    load();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final response = await Supabase.instance.client.rpc(
        'get_test_leaderboards',
        params: {'p_test_id': widget.testId},
      );
      if (response is! Map) throw Exception('Unexpected leaderboard response.');
      firstAttempt = (response['first_attempt'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      bestAttempt = (response['best_attempt'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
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
        for (final row in rows) Builder(builder: (context) {
          final rank = int.tryParse((row['rank'] ?? 0).toString()) ?? 0;
          final score = num.tryParse((row['score'] ?? 0).toString()) ?? 0;
          final name = (row['first_name'] ?? 'Student').toString();
          final color = rank == 1 ? const Color(0xFFFFD166)
              : rank == 2 ? const Color(0xFFC7D2E2)
              : rank == 3 ? const Color(0xFFE7B18B)
              : const Color(0xFFEDE9FE);
          return Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: rank <= 3
                ? const Color(0xFFE1D8FF) : const Color(0xFFE8EAF1)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(children: [
                Container(
                  width: 42, height: 42, alignment: Alignment.center,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  child: Text(rank.toString(),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 3),
                    Text('Attempt ${row['attempt_number'] ?? 1} · '
                      '${row['correct_count'] ?? 0} correct · '
                      '${row['wrong_count'] ?? 0} wrong · '
                      '${row['unanswered_count'] ?? 0} skipped',
                      style: const TextStyle(color: Colors.black54, fontSize: 11)),
                  ],
                )),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(score.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  const Text('MARKS', style: TextStyle(
                    fontSize: 9, letterSpacing: 1, color: Colors.black45,
                    fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          );
        }),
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
        tabs: const [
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
            children: [
              leaderboard(firstAttempt, best: false),
              leaderboard(bestAttempt, best: true),
            ],
          ),
  );
}
