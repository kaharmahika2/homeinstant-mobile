import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/async_states.dart';

/// In-app notifications list (Firestore `notifications`).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notifs = context.watch<NotificationProvider>();
    final auth = context.watch<AuthProvider>();

    if (auth.user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const EmptyView(
            icon: Icons.notifications_off_outlined,
            message: 'Login to see notifications'),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: notifs.items.isEmpty
          ? const EmptyView(
              icon: Icons.notifications_none,
              message: 'No notifications yet')
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: notifs.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final n = notifs.items[i];
                final read = n['read'] == true;
                final ts = n['createdAt'];
                String date = '';
                try {
                  date = DateFormat('d MMM, h:mm a')
                      .format((ts.toDate() as DateTime).toLocal());
                } catch (_) {}
                return Card(
                  color: read
                      ? null
                      : Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.3),
                  child: ListTile(
                    leading: Icon(
                      read
                          ? Icons.notifications_none
                          : Icons.notifications_active_outlined,
                      color: read
                          ? Theme.of(context).hintColor
                          : const Color(0xFF15803D),
                    ),
                    title: Text(n['title']?.toString() ?? '',
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${n['body'] ?? ''}${date.isNotEmpty ? '\n$date' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: date.isNotEmpty,
                    onTap: () => context
                        .read<NotificationProvider>()
                        .markRead(n['id']?.toString() ?? ''),
                  ),
                );
              },
            ),
    );
  }
}
