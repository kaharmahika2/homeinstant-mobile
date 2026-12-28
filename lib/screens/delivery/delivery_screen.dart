import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../services/firebase_service.dart';
import '../../widgets/async_states.dart';
import '../storefront/order_tracking_screen.dart';

/// Delivery Partner workspace: sees ONLY orders assigned to them.
/// Can view delivery details and mark an on_the_way order as delivered.
/// Cannot modify products, prices, stock, offers or other orders.
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final uid = auth.user?.uid ?? '';
    final name = auth.profile?.fullName ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Deliveries',
                style: TextStyle(fontSize: 18)),
            Text(name,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).hintColor)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => auth.logout(),
          ),
        ],
      ),
      body: uid.isEmpty
          ? const LoadingView(message: 'Loading…')
          : StreamBuilder<List<Order>>(
              stream: FirebaseService.instance
                  .ordersForStaffStream(deliveryPartnerId: uid),
              builder: (context, snap) {
                if (snap.hasError) {
                  return ErrorView(
                      message: snap.error.toString(),
                      onRetry: () => setState(() {}));
                }
                if (!snap.hasData) {
                  return const LoadingView(
                      message: 'Loading deliveries…');
                }
                final orders = snap.data!;
                // Only orders that concern this partner: assigned to them
                // and not yet delivered/cancelled (plus recently delivered
                // for reference at the bottom).
                final active = orders
                    .where((o) =>
                        o.deliveryPartnerId == uid && o.isActive)
                    .toList();
                final done = orders
                    .where((o) =>
                        o.deliveryPartnerId == uid && !o.isActive)
                    .toList();

                if (active.isEmpty && done.isEmpty) {
                  return const EmptyView(
                    icon: Icons.delivery_dining_outlined,
                    message:
                        'No deliveries assigned yet.\nNew orders appear here once a store manager hands them over.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {},
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final o in active) _deliveryCard(o),
                      if (done.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Completed',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800)),
                        ),
                        for (final o in done.take(10))
                          _deliveryCard(o, completed: true),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _deliveryCard(Order o, {bool completed = false}) {
    final canDeliver = o.status == 'on_the_way';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  'Order #${o.id.length > 8 ? o.id.substring(o.id.length - 8) : o.id}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      statusColor(o.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                    AppConstants.orderStatusLabel(o.status),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: statusColor(o.status))),
              ),
            ]),
            const SizedBox(height: 10),
            _row(Icons.person_outline, 'Customer', o.userName),
            _row(Icons.phone_outlined, 'Phone',
                o.userPhone.isEmpty ? '—' : o.userPhone),
            _row(Icons.location_on_outlined, 'Address', o.address),
            _row(Icons.shopping_bag_outlined, 'Items',
                '${o.items.length} item(s) • ₹${o.total.toStringAsFixed(0)}'),
            if (o.deliveryInstructions.isNotEmpty)
              _row(Icons.sticky_note_2_outlined, 'Instructions',
                  o.deliveryInstructions),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            OrderTrackingScreen(order: o)),
                  ),
                  icon: const Icon(Icons.route_outlined, size: 16),
                  label: const Text('Track order'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: canDeliver
                        ? const Color(0xFF16A34A)
                        : Colors.grey,
                  ),
                  onPressed: canDeliver && !completed
                      ? () => _markDelivered(o)
                      : null,
                  icon: const Icon(Icons.check_circle_outline,
                      size: 16),
                  label: Text(completed
                      ? 'Delivered ✓'
                      : canDeliver
                          ? 'Mark Delivered'
                          : 'Not out yet'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Theme.of(context).hintColor),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: Text(label,
                style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).hintColor)),
          ),
          Expanded(
            child: Text(value.isEmpty ? '—' : value,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _markDelivered(Order o) async {
    final auth = context.read<AuthProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as delivered?'),
        content: Text(
            'Confirm order #${o.id.length > 8 ? o.id.substring(o.id.length - 8) : o.id} '
            'was delivered to ${o.userName}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await FirebaseService.instance.markDelivered(
        o.id,
        actorUid: auth.user!.uid,
        actorRole: AppConstants.roleDeliveryPartner,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }
}
