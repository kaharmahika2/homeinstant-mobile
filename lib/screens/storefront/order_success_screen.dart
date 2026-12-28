import 'package:material_ui/material_ui.dart';
import '../../models/order.dart';
import 'order_tracking_screen.dart';

/// Order placed confirmation screen.
class OrderSuccessScreen extends StatelessWidget {
  final Order order;
  const OrderSuccessScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 90,
                  height: 90,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle,
                      color: Color(0xFF15803D), size: 56),
                ),
                const SizedBox(height: 20),
                const Text('Order Placed!',
                    style: TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  'Order #${order.id.substring(0, 8).toUpperCase()} • '
                  '₹${order.total.toStringAsFixed(0)}',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Delivery to',
                            style:
                                TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(order.addressLabel,
                            style: const TextStyle(fontSize: 13)),
                        Text(order.address,
                            style: TextStyle(
                                fontSize: 12.5,
                                color: Theme.of(context).hintColor)),
                        const Divider(height: 20),
                        Text('Payment: ${order.paymentMethod}',
                            style: const TextStyle(fontSize: 12.5)),
                        Text(
                            'ETA: ~${order.items.length * 4 + 6} mins',
                            style: const TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              OrderTrackingScreen(order: order)),
                    ),
                    child: const Text('Track Order'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.popUntil(context, (r) => r.isFirst),
                    child: const Text('Continue Shopping'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
