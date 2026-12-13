import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'push_notifications.dart';

class NotificationHistoryPage extends StatefulWidget {
  const NotificationHistoryPage({super.key});

  @override
  State<NotificationHistoryPage> createState() => _NotificationHistoryPageState();
}

class _NotificationHistoryPageState extends State<NotificationHistoryPage> {
  final _client = Supabase.instance.client;
  bool loading = true;
  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      final rows = await _client.from('app_notifications')
          .select('id,title,body,data,created_at,read_at')
          .order('created_at', ascending: false)
          .limit(100);
      items = List<Map<String, dynamic>>.from(rows);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load notifications: $error')),
        );
      }
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> openNotification(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    if (item['read_at'] == null && id != null) {
      await _client.from('app_notifications').update({
        'read_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);
    }

    final data = item['data'] is Map
        ? Map<String, dynamic>.from(item['data'])
        : <String, dynamic>{};
    final testId = data['test_id']?.toString();
    if (testId != null && testId.isNotEmpty) {
      await PushNotifications.setPendingTestId(testId);
      if (mounted) Navigator.pop(context);
    } else {
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('NOTIFICATIONS'),
          actions: [
            IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
          ],
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? const Center(
                    child: Text('No notifications yet. Academy updates will appear here.'),
                  )
                : RefreshIndicator(
                    onRefresh: load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final unread = item['read_at'] == null;
                        final created = DateTime.tryParse(
                          item['created_at']?.toString() ?? '',
                        )?.toLocal();
                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: unread
                                  ? const Color(0xFF8B7CF6)
                                  : const Color(0xFFE5E7EF),
                            ),
                          ),
                          child: ListTile(
                            leading: Icon(
                              unread
                                  ? Icons.notifications_active
                                  : Icons.notifications_none,
                              color: const Color(0xFF5146A8),
                            ),
                            title: Text(
                              item['title']?.toString() ?? 'Trishakti Update',
                              style: TextStyle(
                                fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            subtitle: Text([
                              item['body']?.toString() ?? '',
                              if (created != null) created.toString(),
                            ].where((value) => value.isNotEmpty).join('\n')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => openNotification(item),
                          ),
                        );
                      },
                    ),
                  ),
      );
}
