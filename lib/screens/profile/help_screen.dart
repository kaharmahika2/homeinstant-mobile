import 'package:material_ui/material_ui.dart';

/// Help & Support — FAQ + contact actions.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = [
    ('How fast is delivery?',
        'Most orders arrive in 10–30 minutes from your nearest dark store.'),
    ('What payment methods are supported?',
        'Cash on Delivery, UPI, cards and wallets. This demo uses mock payments only.'),
    ('How do I track my order?',
        'Go to Profile → My Orders and tap any order to see live status: Placed → Confirmed → Packing → Out for Delivery → Delivered.'),
    ('Can I cancel an order?',
        'Yes — cancel any time before it goes "Out for Delivery" from My Orders.'),
    ('How do coupons work?',
        'Apply a code in the cart. WELCOME15 gives 15% off (max ₹75) on orders above ₹199.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFFDCFCE7),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Need help?',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  SizedBox(height: 6),
                  Text(
                    'Our support team is available 24×7 for order, payment and account issues.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final (q, a) in _faqs)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                title: Text(q,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                childrenPadding:
                    const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Text(a,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Theme.of(context).hintColor)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
