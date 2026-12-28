import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../services/firebase_service.dart';
import '../../widgets/async_states.dart';
import '../../widgets/order_stepper.dart';
import 'order_tracking_screen.dart';

/// My Orders: Active / Past tabs, live status stepper, reorder,
/// cancel, and tap-through to order tracking.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _cancel(Order o) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel order?'),
        content: const Text('This order will be marked as cancelled.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep')),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final ok = await context.read<OrderProvider>().cancelOrder(o.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(ok ? 'Order cancelled' : 'Could not cancel order')));
      }
    }
  }

  Future<void> _reorder(Order o) async {
    final added =
        await context.read<OrderProvider>().reorder(o);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(added > 0
            ? '$added item(s) added back to cart'
            : 'Those items are currently out of stock')));
  }

  /// Customer review: rate each delivered item (1–5 stars).
  Future<void> _rateItems(Order o) async {
    final ratings = <String, int>{
      for (final i in o.items) i.productId: 5,
    };
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Rate your items'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final i in o.items.where((x) => x.productId.isNotEmpty))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(i.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var s = 1; s <= 5; s++)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 20,
                            icon: Icon(
                              s <= (ratings[i.productId] ?? 5)
                                  ? Icons.star
                                  : Icons.star_border,
                              color: const Color(0xFFF59E0B),
                            ),
                            onPressed: () =>
                                setD(() => ratings[i.productId] = s),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Skip')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (submitted != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final name =
        auth.profile?.fullName ?? auth.user?.displayName ?? '';
    try {
      for (final entry in ratings.entries) {
        await FirebaseService.instance.submitReview(
          uid: auth.user!.uid,
          userName: name,
          productId: entry.key,
          rating: entry.value,
          orderId: o.id,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Thanks for your review!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Review failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        bottom: TabBar(
          controller: _tab,
          tabs: [
            Tab(text: 'Active (${provider.activeOrders.length})'),
            Tab(text: 'Past (${provider.pastOrders.length})'),
          ],
        ),
      ),
      body: provider.loading && provider.orders.isEmpty
          ? const LoadingView(message: 'Loading orders...')
          : provider.orders.isEmpty
              ? EmptyView(
                  icon: Icons.receipt_long_outlined,
                  message: 'No orders yet',
                  actionLabel: 'Start shopping',
                  onAction: () => Navigator.pop(context),
                )
              : TabBarView(
                  controller: _tab,
                  children: [
                    _list(provider.activeOrders, emptyMsg: 'No active orders'),
                    _list(provider.pastOrders, emptyMsg: 'No past orders'),
                  ],
                ),
    );
  }

  Widget _list(List<Order> orders, {required String emptyMsg}) {
    if (orders.isEmpty) {
      return Center(
          child: Text(emptyMsg,
              style: TextStyle(color: Theme.of(context).hintColor)));
    }
    return RefreshIndicator(
      onRefresh: () async {},
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _orderCard(orders[i]),
      ),
    );
  }

  Widget _orderCard(Order o) {
    // Watch provider so status updates refresh this card live.
    final fresh = context
        .watch<OrderProvider>()
        .orders
        .where((x) => x.id == o.id)
        .firstOrNull ??
        o;
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => OrderTrackingScreen(order: fresh)),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'Order #${fresh.id.length > 8 ? fresh.id.substring(fresh.id.length - 8) : fresh.id}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                Text(
                  fresh.createdAt != null
                      ? DateFormat('d MMM, h:mm a')
                          .format(fresh.createdAt!.toLocal())
                      : '',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor),
                ),
              ]),
              const SizedBox(height: 4),
              Text(
                '${fresh.items.length} item(s) • ₹${fresh.total.toStringAsFixed(0)} • ${fresh.paymentMethod}',
                style: TextStyle(
                    fontSize: 12, color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: fresh.items
                    .take(4)
                    .map((i) => Chip(
                          label: Text('${i.quantity}× ${i.name}',
                              style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ))
                    .toList(),
              ),
              const SizedBox(height: 10),
              OrderStepper(status: fresh.status),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Text(
                    fresh.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).hintColor),
                  ),
                ),
                if (fresh.status == 'delivered')
                  TextButton.icon(
                    onPressed: () => _rateItems(fresh),
                    icon: const Icon(Icons.star_outline, size: 16),
                    label: const Text('Rate'),
                  ),
                if (fresh.isActive)
                  TextButton.icon(
                    onPressed: () => _reorder(fresh),
                    icon: const Icon(Icons.replay_outlined, size: 16),
                    label: const Text('Reorder'),
                  ),
                if (fresh.canCancel)
                  TextButton.icon(
                    onPressed: () => _cancel(fresh),
                    icon: const Icon(Icons.cancel_outlined,
                        size: 16, color: Color(0xFFDC2626)),
                    label: const Text('Cancel',
                        style: TextStyle(color: Color(0xFFDC2626))),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
