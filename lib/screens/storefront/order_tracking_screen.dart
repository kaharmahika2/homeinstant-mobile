import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../models/order.dart';
import '../../widgets/order_stepper.dart';

/// Live order tracking: 6-stage stepper + order details + status history.
/// Status updates come from Firestore via the orders stream —
/// the Order object passed in is refreshed by the parent list.
class OrderTrackingScreen extends StatelessWidget {
  final Order order;
  const OrderTrackingScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Order #${order.id.substring(0, 8).toUpperCase()}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Status',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor(order.status)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                            AppConstants.orderStatusLabel(order.status),
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: statusColor(order.status))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  OrderStepper(status: order.status),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Items
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Items',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final i in order.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: i.image.isNotEmpty
                                ? Image.network(i.image,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.image))
                                : const Icon(Icons.image),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('${i.name} × ${i.quantity}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13)),
                        ),
                        Text('₹${(i.price * i.quantity).toStringAsFixed(0)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                      ]),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Delivery + payment
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Delivery',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(order.addressLabel,
                      style: const TextStyle(fontSize: 13)),
                  Text(order.address,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).hintColor)),
                  if (order.deliveryInstructions.isNotEmpty)
                    Text('Note: ${order.deliveryInstructions}',
                        style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: Theme.of(context).hintColor)),
                  const Divider(height: 20),
                  if (order.deliveryPartnerName.isNotEmpty)
                    _row('Delivery partner', order.deliveryPartnerName),
                  _row('Payment', order.paymentMethod),
                  _row('Item total',
                      '₹${order.itemTotal.toStringAsFixed(0)}'),
                  _row('Delivery fee',
                      order.deliveryFee == 0
                          ? 'FREE'
                          : '₹${order.deliveryFee.toStringAsFixed(0)}'),
                  _row('Platform fee',
                      '₹${order.platformFee.toStringAsFixed(0)}'),
                  _row('Handling fee',
                      '₹${order.handlingFee.toStringAsFixed(0)}'),
                  if (order.discount > 0)
                    _row('Discount (${order.couponCode})',
                        '-₹${order.discount.toStringAsFixed(0)}'),
                  const Divider(height: 14),
                  _row('Total paid',
                      '₹${order.total.toStringAsFixed(0)}',
                      bold: true),
                ],
              ),
            ),
          ),
          if (order.statusHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tracking history',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final e in order.statusHistory.reversed)
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Icon(Icons.circle,
                              size: 8,
                              color: statusColor(e.status)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                                AppConstants.orderStatusLabel(e.status),
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                          if (e.byRole.isNotEmpty)
                            Text(e.byRole.replaceAll('_', ' '),
                                style: TextStyle(
                                    fontSize: 10.5,
                                    color: Theme.of(context)
                                        .hintColor)),
                        ]),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        bold ? FontWeight.w700 : FontWeight.w500)),
            Text(v,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      );
}
