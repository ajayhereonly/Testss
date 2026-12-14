import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GiftLibraryPage extends StatefulWidget {
  const GiftLibraryPage({super.key});
  @override
  State<GiftLibraryPage> createState() => _GiftLibraryPageState();
}

class _GiftLibraryPageState extends State<GiftLibraryPage> {
  final client = Supabase.instance.client;
  bool loading = true;
  bool saving = false;
  List<Map<String, dynamic>> gifts = [];
  Map<String, String> reactionSounds = {};

  static const reactionRows = <Map<String, String>>[
    {'key': 'clap', 'emoji': '👏', 'label': 'Clapping'},
    {'key': 'fire', 'emoji': '🔥', 'label': 'Fire Effect'},
    {'key': 'cool', 'emoji': '😎', 'label': 'Cool Meme'},
    {'key': 'explosion', 'emoji': '🤯', 'label': 'Explosion'},
    {'key': 'death_meme', 'emoji': '💀', 'label': 'Funny Death Meme'},
    {'key': 'loud_laughter', 'emoji': '🤣', 'label': 'Loud Laughter'},
    {'key': 'thumbs_up', 'emoji': '👍', 'label': 'Thumbs Up'},
  ];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      final rows = await Future.wait<dynamic>([
        client.from('live_gift_assets').select().eq('is_active', true).order('sort_order'),
        client.from('live_reaction_sounds').select('reaction_key,sound_path'),
      ]);
      gifts = List<Map<String, dynamic>>.from(rows[0]);
      reactionSounds = {
        for (final row in rows[1])
          row['reaction_key'].toString(): row['sound_path'].toString(),
      };
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load gift library: $e')),
      );
    }
    if (mounted) setState(() => loading = false);
  }

  Future<PlatformFile?> _pickFile({
    required List<String> extensions,
  }) async {
    final selected = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    return selected.isEmpty ? null : selected.first;
  }

  String _safeFileName(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '-')
      .replaceAll(RegExp(r'-+'), '-');

  Future<String> _uploadBytes({
    required Uint8List bytes,
    required String path,
    required String contentType,
  }) async {
    await client.storage.from('live-gifts').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return path;
  }

  Future<void> addGift() async {
    final titleController = TextEditingController();
    final emojiController = TextEditingController(text: '🎁');
    PlatformFile? gifFile;
    PlatformFile? soundFile;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Add GIF Gift'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: titleController,
            onChanged: (_) => setDialog(() {}),
            decoration: const InputDecoration(labelText: 'Gift name'),
          ),
          const SizedBox(height: 10),
          TextField(controller: emojiController,
            decoration: const InputDecoration(labelText: 'Emoji fallback')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await _pickFile(extensions: ['gif']);
              if (picked != null) setDialog(() => gifFile = picked);
            },
            icon: const Icon(Icons.gif_box_outlined),
            label: Text(gifFile?.name ?? 'Choose GIF file'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await _pickFile(extensions: ['mp3']);
              if (picked != null) setDialog(() => soundFile = picked);
            },
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(soundFile?.name ?? 'Choose MP3 sound (optional)'),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('GIF and sound are shown/played together when a student sends this gift.',
              style: TextStyle(fontSize: 11, color: Colors.black54)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: gifFile != null && titleController.text.trim().isNotEmpty
              ? () => Navigator.pop(ctx, true) : null,
            child: const Text('Add Gift'),
          ),
        ],
      )),
    );
    if (proceed != true || gifFile == null) {
      titleController.dispose();
      emojiController.dispose();
      return;
    }

    if (mounted) setState(() => saving = true);
    try {
      final stamp = DateTime.now().microsecondsSinceEpoch.toString();
      final base = 'gifts/${stamp}_${_safeFileName(titleController.text)}';
      final gifBytes = await gifFile!.readAsBytes();
      final gifPath = await _uploadBytes(
        bytes: gifBytes,
        path: '$base.gif',
        contentType: 'image/gif',
      );
      String? soundPath;
      if (soundFile != null) {
        final soundBytes = await soundFile!.readAsBytes();
        soundPath = await _uploadBytes(
          bytes: soundBytes,
          path: '$base.mp3',
          contentType: 'audio/mpeg',
        );
      }
      await client.from('live_gift_assets').insert({
        'title': titleController.text.trim(),
        'emoji': emojiController.text.trim().isEmpty ? '🎁' : emojiController.text.trim(),
        'gif_path': gifPath,
        'sound_path': soundPath,
        'created_by': client.auth.currentUser!.id,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gift added to the live library.')),
      );
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gift upload failed: $e')),
      );
    } finally {
      titleController.dispose();
      emojiController.dispose();
      if (mounted) setState(() => saving = false);
    }
  }


  Future<void> importGiftPack() async {
    final selected = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gif', 'mp3'],
      allowMultiple: true,
    );
    if (selected.isEmpty) return;

    final gifFiles = selected.where((file) =>
      (file.extension ?? '').toLowerCase() == 'gif').toList();
    final soundFiles = <String, PlatformFile>{
      for (final file in selected.where((file) =>
        (file.extension ?? '').toLowerCase() == 'mp3'))
        file.name.replaceFirst(RegExp(r'\\.[^.]+
    final file = await _pickFile(extensions: ['mp3']);
    if (file == null) return;
    if (mounted) setState(() => saving = true);
    try {
      final path = 'reaction-sounds/$key-${DateTime.now().microsecondsSinceEpoch}.mp3';
      await _uploadBytes(
        bytes: await file.readAsBytes(),
        path: path,
        contentType: 'audio/mpeg',
      );
      await client.from('live_reaction_sounds').upsert({
        'reaction_key': key,
        'sound_path': path,
        'updated_by': client.auth.currentUser!.id,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label sound saved.')),
      );
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sound upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> deactivateGift(Map<String, dynamic> gift) async {
    try {
      await client.from('live_gift_assets')
        .update({'is_active': false}).eq('id', gift['id']);
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove gift: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: const Text('LIVE GIF & SOUND LIBRARY'),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: saving ? null : addGift,
      icon: saving
        ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Icon(Icons.add),
      label: const Text('Add GIF Gift'),
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          OutlinedButton.icon(
            onPressed: saving ? null : importGiftPack,
            icon: const Icon(Icons.library_add_outlined),
            label: const Text('Import GIF + MP3 Gift Pack'),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Extract the gift ZIP on your device, then select all matching .gif and .mp3 files together. Each pair becomes one live gift.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          const Text('GIF GIFTS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          if (gifts.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No gifts uploaded yet. Add a GIF and its matching MP3 sound.'),
            )),
          for (final gift in gifts) Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  client.storage.from('live-gifts').getPublicUrl(gift['gif_path'].toString()),
                  width: 56, height: 56, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => CircleAvatar(
                    child: Text((gift['emoji'] ?? '🎁').toString())),
                ),
              ),
              title: Text((gift['title'] ?? 'Gift').toString(),
                style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(gift['sound_path'] == null ? 'GIF · no sound' : 'GIF + MP3 sound'),
              trailing: IconButton(
                tooltip: 'Remove gift',
                onPressed: () => deactivateGift(gift),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ),
          ),
          const Divider(height: 30),
          const Text('REACTION SOUNDS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          const Text('Upload the exact meme/effect sound you want for each reaction. Until uploaded, that reaction remains silent.',
            style: TextStyle(color: Colors.black54, fontSize: 12)),
          const SizedBox(height: 8),
          for (final item in reactionRows) ListTile(
            leading: Text(item['emoji']!, style: const TextStyle(fontSize: 26)),
            title: Text(item['label']!, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(reactionSounds.containsKey(item['key']) ? 'Sound uploaded' : 'No sound uploaded yet'),
            trailing: OutlinedButton(
              onPressed: saving ? null : () => uploadReactionSound(item['key']!, item['label']!),
              child: Text(reactionSounds.containsKey(item['key']) ? 'Replace' : 'Upload MP3'),
            ),
          ),
        ]),
  );
}
), '').toLowerCase(): file,
    };
    if (gifFiles.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select the GIF files and their matching MP3 files.')),
      );
      return;
    }

    if (mounted) setState(() => saving = true);
    var imported = 0;
    var skipped = 0;
    try {
      final existingRows = await client.from('live_gift_assets').select('title');
      final existingTitles = <String>{
        for (final row in existingRows)
          (row['title'] ?? '').toString().trim().toLowerCase(),
      };

      for (final gif in gifFiles) {
        final baseName = gif.name.replaceFirst(RegExp(r'\\.[^.]+
    final file = await _pickFile(extensions: ['mp3']);
    if (file == null) return;
    if (mounted) setState(() => saving = true);
    try {
      final path = 'reaction-sounds/$key-${DateTime.now().microsecondsSinceEpoch}.mp3';
      await _uploadBytes(
        bytes: await file.readAsBytes(),
        path: path,
        contentType: 'audio/mpeg',
      );
      await client.from('live_reaction_sounds').upsert({
        'reaction_key': key,
        'sound_path': path,
        'updated_by': client.auth.currentUser!.id,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label sound saved.')),
      );
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sound upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> deactivateGift(Map<String, dynamic> gift) async {
    try {
      await client.from('live_gift_assets')
        .update({'is_active': false}).eq('id', gift['id']);
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove gift: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: const Text('LIVE GIF & SOUND LIBRARY'),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: saving ? null : addGift,
      icon: saving
        ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Icon(Icons.add),
      label: const Text('Add GIF Gift'),
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          const Text('GIF GIFTS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          if (gifts.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No gifts uploaded yet. Add a GIF and its matching MP3 sound.'),
            )),
          for (final gift in gifts) Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  client.storage.from('live-gifts').getPublicUrl(gift['gif_path'].toString()),
                  width: 56, height: 56, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => CircleAvatar(
                    child: Text((gift['emoji'] ?? '🎁').toString())),
                ),
              ),
              title: Text((gift['title'] ?? 'Gift').toString(),
                style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(gift['sound_path'] == null ? 'GIF · no sound' : 'GIF + MP3 sound'),
              trailing: IconButton(
                tooltip: 'Remove gift',
                onPressed: () => deactivateGift(gift),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ),
          ),
          const Divider(height: 30),
          const Text('REACTION SOUNDS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          const Text('Upload the exact meme/effect sound you want for each reaction. Until uploaded, that reaction remains silent.',
            style: TextStyle(color: Colors.black54, fontSize: 12)),
          const SizedBox(height: 8),
          for (final item in reactionRows) ListTile(
            leading: Text(item['emoji']!, style: const TextStyle(fontSize: 26)),
            title: Text(item['label']!, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(reactionSounds.containsKey(item['key']) ? 'Sound uploaded' : 'No sound uploaded yet'),
            trailing: OutlinedButton(
              onPressed: saving ? null : () => uploadReactionSound(item['key']!, item['label']!),
              child: Text(reactionSounds.containsKey(item['key']) ? 'Replace' : 'Upload MP3'),
            ),
          ),
        ]),
  );
}
), '');
        final title = baseName
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .split(' ')
          .where((word) => word.isNotEmpty)
          .map((word) => word[0].toUpperCase() + word.substring(1))
          .join(' ');
        if (existingTitles.contains(title.toLowerCase())) {
          skipped++;
          continue;
        }

        final stamp = DateTime.now().microsecondsSinceEpoch.toString();
        final base = 'gifts/imported_${stamp}_${_safeFileName(baseName)}';
        final gifPath = await _uploadBytes(
          bytes: await gif.readAsBytes(),
          path: '$base.gif',
          contentType: 'image/gif',
        );

        String? soundPath;
        final sound = soundFiles[baseName.toLowerCase()];
        if (sound != null) {
          soundPath = await _uploadBytes(
            bytes: await sound.readAsBytes(),
            path: '$base.mp3',
            contentType: 'audio/mpeg',
          );
        }

        await client.from('live_gift_assets').insert({
          'title': title.isEmpty ? 'Live Gift' : title,
          'emoji': '🎁',
          'gif_path': gifPath,
          'sound_path': soundPath,
          'created_by': client.auth.currentUser!.id,
          'sort_order': gifts.length + imported,
        });
        imported++;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            'Imported $imported gift(s). ${skipped > 0 ? 'Skipped $skipped duplicate(s).' : ''}'
          )),
        );
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gift pack import failed: $e')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> uploadReactionSound(String key, String label) async {
    final file = await _pickFile(extensions: ['mp3']);
    if (file == null) return;
    if (mounted) setState(() => saving = true);
    try {
      final path = 'reaction-sounds/$key-${DateTime.now().microsecondsSinceEpoch}.mp3';
      await _uploadBytes(
        bytes: await file.readAsBytes(),
        path: path,
        contentType: 'audio/mpeg',
      );
      await client.from('live_reaction_sounds').upsert({
        'reaction_key': key,
        'sound_path': path,
        'updated_by': client.auth.currentUser!.id,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label sound saved.')),
      );
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sound upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> deactivateGift(Map<String, dynamic> gift) async {
    try {
      await client.from('live_gift_assets')
        .update({'is_active': false}).eq('id', gift['id']);
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove gift: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F6FB),
    appBar: AppBar(
      title: const Text('LIVE GIF & SOUND LIBRARY'),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: saving ? null : addGift,
      icon: saving
        ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
        : const Icon(Icons.add),
      label: const Text('Add GIF Gift'),
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          const Text('GIF GIFTS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          if (gifts.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No gifts uploaded yet. Add a GIF and its matching MP3 sound.'),
            )),
          for (final gift in gifts) Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  client.storage.from('live-gifts').getPublicUrl(gift['gif_path'].toString()),
                  width: 56, height: 56, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => CircleAvatar(
                    child: Text((gift['emoji'] ?? '🎁').toString())),
                ),
              ),
              title: Text((gift['title'] ?? 'Gift').toString(),
                style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(gift['sound_path'] == null ? 'GIF · no sound' : 'GIF + MP3 sound'),
              trailing: IconButton(
                tooltip: 'Remove gift',
                onPressed: () => deactivateGift(gift),
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ),
          ),
          const Divider(height: 30),
          const Text('REACTION SOUNDS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 8),
          const Text('Upload the exact meme/effect sound you want for each reaction. Until uploaded, that reaction remains silent.',
            style: TextStyle(color: Colors.black54, fontSize: 12)),
          const SizedBox(height: 8),
          for (final item in reactionRows) ListTile(
            leading: Text(item['emoji']!, style: const TextStyle(fontSize: 26)),
            title: Text(item['label']!, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(reactionSounds.containsKey(item['key']) ? 'Sound uploaded' : 'No sound uploaded yet'),
            trailing: OutlinedButton(
              onPressed: saving ? null : () => uploadReactionSound(item['key']!, item['label']!),
              child: Text(reactionSounds.containsKey(item['key']) ? 'Replace' : 'Upload MP3'),
            ),
          ),
        ]),
  );
}
