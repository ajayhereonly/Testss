import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LiveInteractionsPanel extends StatefulWidget {
  const LiveInteractionsPanel({
    super.key,
    required this.testId,
    required this.questionId,
    this.reactionsEnabled = true,
    this.giftsEnabled = true,
    this.chatEnabled = true,
  });

  final String testId;
  final String questionId;
  final bool reactionsEnabled;
  final bool giftsEnabled;
  final bool chatEnabled;

  @override
  State<LiveInteractionsPanel> createState() => _LiveInteractionsPanelState();
}

class _LiveInteractionsPanelState extends State<LiveInteractionsPanel> {
  final client = Supabase.instance.client;
  final Set<String> _seen = {};
  final List<AudioPlayer> _players = [];
  List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> _giftAssets = [];
  Map<String, String> _reactionSoundPaths = {};
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;
  bool _sending = false;
  bool _initialSnapshotReceived = false;

  static const reactions = <Map<String, String>>[
    {'key': 'clap', 'emoji': '👏', 'label': 'Clap'},
    {'key': 'fire', 'emoji': '🔥', 'label': 'Fire'},
    {'key': 'cool', 'emoji': '😎', 'label': 'Cool'},
    {'key': 'explosion', 'emoji': '🤯', 'label': 'Explosion'},
    {'key': 'death_meme', 'emoji': '💀', 'label': 'Funny meme'},
    {'key': 'loud_laughter', 'emoji': '🤣', 'label': 'Laughter'},
    {'key': 'thumbs_up', 'emoji': '👍', 'label': 'Like'},
  ];

  @override
  void initState() {
    super.initState();
    _loadAssets();
    _subscribe();
  }

  Future<void> _loadAssets() async {
    try {
      final data = await Future.wait<dynamic>([
        client.from('live_gift_assets').select()
            .eq('is_active', true).order('sort_order'),
        client.from('live_reaction_sounds').select('reaction_key,sound_path'),
      ]);
      if (!mounted) return;
      setState(() {
        _giftAssets = List<Map<String, dynamic>>.from(data[0]);
        _reactionSoundPaths = {
          for (final row in data[1])
            row['reaction_key'].toString(): row['sound_path'].toString(),
        };
      });
    } catch (e) {
      debugPrint('Gift assets could not be loaded: $e');
    }
  }

  Map<String, dynamic>? _giftById(String id) {
    for (final gift in _giftAssets) {
      if (gift['id'].toString() == id) return gift;
    }
    return null;
  }

  Map<String, String>? _reactionByKey(String key) {
    for (final reaction in reactions) {
      if (reaction['key'] == key) return reaction;
    }
    return null;
  }

  Future<void> _playSound(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    try {
      final url = client.storage.from('live-gifts').getPublicUrl(path);
      final player = AudioPlayer();
      _players.add(player);
      player.onPlayerComplete.listen((_) {
        _players.remove(player);
        player.dispose();
      });
      await player.play(UrlSource(url));
    } catch (e) {
      debugPrint('Live sound could not play: $e');
    }
  }

  void _handleIncomingEvent(Map<String, dynamic> event) {
    final type = event['event_type'];
    final key = (event['event_key'] ?? '').toString();
    if (type == 'gift') {
      _playSound(_giftById(key)?['sound_path']?.toString());
    } else if (type == 'reaction') {
      _playSound(_reactionSoundPaths[key]);
    }
  }

  @override
  void didUpdateWidget(covariant LiveInteractionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.testId != widget.testId || oldWidget.questionId != widget.questionId) {
      _subscription?.cancel();
      _seen.clear();
      _events = [];
      _initialSnapshotReceived = false;
      _loadAssets();
      _subscribe();
    }
  }

  void _subscribe() {
    _subscription = client
        .from('live_test_events')
        .stream(primaryKey: ['id'])
        .eq('test_id', widget.testId)
        .eq('question_id', widget.questionId)
        .order('created_at')
        .listen((rows) {
      if (!mounted) return;
      final recent = rows.length > 8 ? rows.sublist(rows.length - 8) : rows;
      for (final row in recent) {
        final id = (row['id'] ?? '').toString();
        if (id.isNotEmpty && _seen.add(id) && _initialSnapshotReceived) {
          _handleIncomingEvent(Map<String, dynamic>.from(row));
        }
      }
      _initialSnapshotReceived = true;
      setState(() => _events = recent.map((e) => Map<String, dynamic>.from(e)).toList());
    }, onError: (error) {
      debugPrint('Live event subscription failed: $error');
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    for (final player in _players) {
      player.dispose();
    }
    super.dispose();
  }

  Future<void> _send({
    required String type,
    String? key,
    String? message,
  }) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await client.from('live_test_events').insert({
        'test_id': widget.testId,
        'question_id': widget.questionId,
        'student_id': client.auth.currentUser!.id,
        'event_type': type,
        'event_key': key,
        'message': message,
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send live update: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openGifts() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Send a Gift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 12),
            if (_giftAssets.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No GIF gifts have been uploaded by the teacher yet.'),
              ),
            for (final gift in _giftAssets)
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    client.storage.from('live-gifts').getPublicUrl(gift['gif_path'].toString()),
                    width: 48, height: 48, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => CircleAvatar(
                      child: Text((gift['emoji'] ?? '🎁').toString())),
                  ),
                ),
                title: Text(gift['title']!.toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(gift['sound_path'] == null ? 'GIF' : 'GIF + sound'),
                trailing: const Icon(Icons.card_giftcard_outlined),
                onTap: () {
                  Navigator.pop(ctx);
                  _send(type: 'gift', key: gift['id'].toString());
                },
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _openChat() async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Question Chat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLength: 240,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(
              hintText: 'Write a message for everyone...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(ctx);
                _send(type: 'chat', message: text);
              },
              icon: const Icon(Icons.send),
              label: const Text('Send to everyone'),
            ),
          ),
        ]),
      ),
    );
    controller.dispose();
  }

  Map<String, String>? _findItem(List<Map<String, String>> items, String key) {
    for (final item in items) {
      if (item['key'] == key) return item;
    }
    return null;
  }

  String _eventLabel(Map<String, dynamic> event) {
    final type = event['event_type'];
    final key = (event['event_key'] ?? '').toString();
    if (type == 'chat') return event['message']?.toString() ?? '';
    if (type == 'gift') {
      final gift = _giftById(key);
      return '${gift?['emoji'] ?? '🎁'} ${gift?['title'] ?? 'Gift'}';
    }
    final reaction = _findItem(reactions, key);
    return '${reaction?['emoji'] ?? '✨'} ${reaction?['label'] ?? 'Reaction'}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE8EAF1))),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_events.isNotEmpty)
          SizedBox(
            height: 66,
            child: ClipRect(
              child: Stack(
                children: [
                  for (var i = 0; i < _events.length && i < 5; i++)
                    Builder(builder: (context) {
                      final event = _events[_events.length - 1 - i];
                      final type = event['event_type'];
                      final key = (event['event_key'] ?? '').toString();
                      final gift = type == 'gift' ? _giftById(key) : null;
                      final reaction = type == 'reaction' ? _reactionByKey(key) : null;
                      final gifUrl = gift == null ? null : client.storage.from('live-gifts')
                          .getPublicUrl(gift['gif_path'].toString());
                      return Positioned(
                        left: 8 + (i % 2) * 95.0,
                        bottom: 0,
                        child: _FloatingLiveBubble(
                          key: ValueKey(event['id']),
                          name: (event['sender_first_name'] ?? 'Student').toString(),
                          text: _eventLabel(event),
                          isChat: type == 'chat',
                          imageUrl: gifUrl,
                          emoji: reaction?['emoji'] ?? (gift == null ? null : (gift['emoji'] ?? '🎁').toString()),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Row(children: [
            if (widget.reactionsEnabled)
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final reaction in reactions)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: reaction['label'],
                        onPressed: _sending ? null : () => _send(type: 'reaction', key: reaction['key']),
                        icon: Text(reaction['emoji']!, style: const TextStyle(fontSize: 22)),
                      ),
                  ]),
                ),
              )
            else
              const Spacer(),
            if (widget.giftsEnabled)
              IconButton(
                tooltip: 'Send a gift',
                onPressed: _sending ? null : _openGifts,
                icon: const Icon(Icons.card_giftcard_outlined, color: Color(0xFF5146A8)),
              ),
            if (widget.chatEnabled)
              IconButton(
                tooltip: 'Write a message',
                onPressed: _sending ? null : _openChat,
                icon: const Icon(Icons.more_horiz_rounded, color: Color(0xFF5146A8)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _FloatingLiveBubble extends StatefulWidget {
  const _FloatingLiveBubble({
    super.key,
    required this.name,
    required this.text,
    required this.isChat,
    this.imageUrl,
    this.emoji,
  });
  final String name;
  final String text;
  final bool isChat;
  final String? imageUrl;
  final String? emoji;

  @override
  State<_FloatingLiveBubble> createState() => _FloatingLiveBubbleState();
}

class _FloatingLiveBubbleState extends State<_FloatingLiveBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 4200),
  )..forward();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) {
      final t = controller.value;
      return Opacity(
        opacity: (1 - t).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, -54 * t),
          child: child,
        ),
      );
    },
    child: Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: widget.isChat ? const Color(0xFF272F66) : const Color(0xFFEDE9FE),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (widget.imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(widget.imageUrl!, width: 42, height: 42,
              fit: BoxFit.cover, errorBuilder: (_, __, ___) =>
                Text(widget.emoji ?? '🎁', style: const TextStyle(fontSize: 23))),
          )
        else if (widget.emoji != null)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Text(widget.emoji!, style: const TextStyle(fontSize: 20)),
          ),
        Flexible(child: Text(
          widget.isChat ? '${widget.name}: ${widget.text}' : '${widget.name} · ${widget.text}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: widget.isChat ? Colors.white : const Color(0xFF272F66),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        )),
      ]),
    ),
  );
}

class LiveTestMonitorPage extends StatefulWidget {
  const LiveTestMonitorPage({super.key, required this.test});
  final Map<String, dynamic> test;

  @override
  State<LiveTestMonitorPage> createState() => _LiveTestMonitorPageState();
}

class _LiveTestMonitorPageState extends State<LiveTestMonitorPage> {
  final client = Supabase.instance.client;
  bool loading = true;
  List<Map<String, dynamic>> questions = [];
  Map<String, String> studentNames = {};

  Stream<List<Map<String, dynamic>>> get attemptsStream => client
      .from('test_attempts')
      .stream(primaryKey: ['id'])
      .eq('test_id', widget.test['id'].toString())
      .order('started_at');

  Stream<List<Map<String, dynamic>>> get eventsStream => client
      .from('live_test_events')
      .stream(primaryKey: ['id'])
      .eq('test_id', widget.test['id'].toString())
      .order('created_at');

  @override
  void initState() {
    super.initState();
    loadStaticData();
  }

  Future<void> loadStaticData() async {
    setState(() => loading = true);
    try {
      final results = await Future.wait<dynamic>([
        client.from('test_questions').select('id,question_number,prompt,options')
            .eq('test_id', widget.test['id']).order('question_number'),
        client.from('Students').select('user_id,full_name'),
      ]);
      questions = List<Map<String, dynamic>>.from(results[0]);
      studentNames = {
        for (final row in results[1])
          row['user_id'].toString(): (row['full_name'] ?? 'Student').toString().trim().split(' ').first,
      };
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load live monitor: $e')),
      );
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: Text('LIVE · ${widget.test['title'] ?? 'Test'}',
        maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [IconButton(onPressed: loadStaticData, icon: const Icon(Icons.refresh))],
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : StreamBuilder<List<Map<String, dynamic>>>(
          stream: attemptsStream,
          builder: (context, snapshot) {
            final attempts = snapshot.data ?? const <Map<String, dynamic>>[];
            final joined = attempts.length;
            final active = attempts.where((a) => a['submitted_at'] == null).length;
            final submitted = joined - active;
            return ListView(padding: const EdgeInsets.all(14), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF202A5A), borderRadius: BorderRadius.circular(18)),
                child: Row(children: [
                  Expanded(child: _LiveCount(label: 'Joined', value: joined)),
                  Expanded(child: _LiveCount(label: 'Answering', value: active)),
                  Expanded(child: _LiveCount(label: 'Submitted', value: submitted)),
                ]),
              ),
              const SizedBox(height: 14),
              if (snapshot.hasError)
                Text('Live answer stream error: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red)),
              for (final question in questions) Builder(builder: (context) {
                final questionId = question['id'].toString();
                final options = question['options'] is List
                    ? List<dynamic>.from(question['options']) : <dynamic>[];
                final groups = List.generate(4, (_) => <String>[]);
                var unanswered = 0;
                for (final attempt in attempts) {
                  final answers = attempt['answers'];
                  final picked = answers is Map ? answers[questionId] : null;
                  final index = int.tryParse((picked ?? '').toString());
                  if (index == null || index < 0 || index > 3) {
                    unanswered++;
                  } else {
                    final name = studentNames[attempt['student_id'].toString()] ?? 'Student';
                    groups[index].add(name);
                  }
                }
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE5E7EF))),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('QUESTION ${question['question_number']}',
                        style: const TextStyle(color: Color(0xFF5146A8),
                          fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
                      const SizedBox(height: 7),
                      Text((question['prompt'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35)),
                      const SizedBox(height: 12),
                      for (var i = 0; i < 4; i++) Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F7FB),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${String.fromCharCode(65 + i)}. ${i < options.length ? options[i] : ''} · ${groups[i].length} student(s)',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (groups[i].isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(spacing: 5, runSpacing: 5, children: [
                              for (final name in groups[i])
                                Chip(
                                  label: Text(name, style: const TextStyle(fontSize: 11)),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: i == 2 ? const Color(0xFFE2F3E8) : null,
                                ),
                            ]),
                          ],
                        ]),
                      ),
                      Text('Not answered yet: $unanswered',
                        style: const TextStyle(color: Colors.black54, fontSize: 11)),
                    ]),
                  ),
                );
              }),
              const SizedBox(height: 12),
              const Text('LIVE CHAT & REACTIONS',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              StreamBuilder<List<Map<String, dynamic>>>(
                stream: eventsStream,
                builder: (context, eventsSnapshot) {
                  final events = eventsSnapshot.data ?? const <Map<String, dynamic>>[];
                  final latest = events.reversed.take(20).toList();
                  if (latest.isEmpty) return const Text('No reactions or messages yet.',
                    style: TextStyle(color: Colors.black54));
                  return Column(children: [
                    for (final event in latest) Card(
                      elevation: 0,
                      child: ListTile(
                        dense: true,
                        leading: Icon(event['event_type'] == 'chat'
                          ? Icons.chat_bubble_outline
                          : event['event_type'] == 'gift'
                            ? Icons.card_giftcard : Icons.emoji_emotions_outlined),
                        title: Text((event['sender_first_name'] ?? 'Student').toString()),
                        subtitle: Text(event['event_type'] == 'chat'
                          ? (event['message'] ?? '').toString()
                          : '${event['event_type']}: ${event['event_key'] ?? ''}'),
                      ),
                    ),
                  ]);
                },
              ),
            ]);
          },
        ),
  );
}

class _LiveCount extends StatelessWidget {
  const _LiveCount({required this.label, required this.value});
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value.toString(), style: const TextStyle(
      color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
    Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
  ]);
}
