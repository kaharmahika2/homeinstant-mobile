import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/coupon_provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/cart_item.dart';
import '../../widgets/async_states.dart';
import 'checkout_screen.dart';
import 'product_detail_screen.dart';

/// Cart tab: items, free-delivery progress, coupon apply,
/// full billing breakdown, and Proceed to Checkout.
class CartScreen extends StatefulWidget {
  final VoidCallback? onOrderPlaced;
  const CartScreen({super.key, this.onOrderPlaced});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _couponCtrl = TextEditingController();
  bool _applyingCoupon = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CouponProvider>().start();
    });
  }

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = _couponCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() => _applyingCoupon = true);
    final cart = context.read<CartProvider>();
    final coupon = await context.read<CouponProvider>().validateCode(code);
    setState(() => _applyingCoupon = false);
    if (!mounted) return;
    if (coupon == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid coupon code')));
      return;
    }
    final err = cart.applyCoupon(coupon);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err ?? 'Coupon ${coupon.code} applied!')));
    if (err == null) _couponCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();

    if (!cart.loaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart')),
        body: const LoadingView(message: 'Loading cart...'),
      );
    }

    if (cart.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart')),
        body: EmptyView(
          icon: Icons.shopping_cart_outlined,
          message: 'Your cart is empty',
          actionLabel: 'Browse products',
          onAction: () => Navigator.pop(context),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Cart (${cart.itemCount} items)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _freeDeliveryBar(cart),
          const SizedBox(height: 14),
          ...cart.items.map(_cartTile),
          const SizedBox(height: 8),
          _couponCard(cart),
          const SizedBox(height: 10),
          _billCard(cart),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        CheckoutScreen(onOrderPlaced: widget.onOrderPlaced)),
              ),
              icon: const Icon(Icons.lock_outline, size: 18),
              label: Text(
                'Proceed to Checkout • ₹${cart.grandTotal.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Secure checkout • Mock payments for demo',
              style: TextStyle(
                  fontSize: 11.5, color: Theme.of(context).hintColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _couponCard(CartProvider cart) {
    final coupons = context.watch<CouponProvider>().coupons;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.local_offer_outlined,
                  size: 18, color: AppColors.brand),
              const SizedBox(width: 8),
              const Text('Apply Coupon',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              if (cart.appliedCoupon != null) ...[
                const Spacer(),
                ActionChip(
                  label: Text(cart.appliedCoupon!.code),
                  onPressed: cart.removeCoupon,
                  avatar: const Icon(Icons.close, size: 16),
                ),
              ],
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _couponCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'Enter code (e.g. WELCOME15)',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _applyingCoupon ? null : _applyCoupon,
                child: _applyingCoupon
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Apply'),
              ),
            ]),
            if (coupons.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in coupons.take(4))
                    ActionChip(
                      label: Text(
                          '${c.code} • ${c.discountType == 'percent' ? '${c.discountValue.toStringAsFixed(0)}%' : '₹${c.discountValue.toStringAsFixed(0)}'} off',
                          style: const TextStyle(fontSize: 11)),
                      onPressed: () {
                        _couponCtrl.text = c.code;
                        _applyCoupon();
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _freeDeliveryBar(CartProvider cart) {
    final threshold = AppConstants.freeDeliveryThreshold;
    final progress = (cart.itemTotal / threshold).clamp(0.0, 1.0);
    final free = cart.freeDeliveryGap <= 0;
    return Card(
      color: free ? const Color(0xFFF0FDF4) : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(free ? Icons.local_shipping : Icons.lock_clock,
                  size: 18,
                  color: free ? const Color(0xFF15803D) : null),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  free
                      ? 'You unlocked FREE delivery!'
                      : 'Add ₹${cart.freeDeliveryGap.toStringAsFixed(0)} more for FREE delivery',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Theme.of(context).dividerColor,
                valueColor:
                    const AlwaysStoppedAnimation(Color(0xFF15803D)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cartTile(CartItem item) {
    final p = item.product;
    final lineTotal = p.price * item.quantity;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProductDetailScreen(product: p)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 56,
                height: 56,
                child: p.image.isNotEmpty
                    ? Image.network(p.image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_not_supported_outlined))
                    : const Icon(Icons.image_not_supported_outlined),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13.5)),
                  Text('${p.unit} • ₹${p.price.toStringAsFixed(0)} each',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).hintColor)),
                ],
              ),
            ),
            Column(children: [
              Text('₹${lineTotal.toStringAsFixed(0)}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Row(mainAxisSize: MainAxisSize.min, children: [
                _miniBtn(Icons.remove,
                    () => context.read<CartProvider>().decrementItem(p.id)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('${item.quantity}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
                ),
                _miniBtn(Icons.add,
                    () => context.read<CartProvider>().addToCart(p)),
              ]),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _miniBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color:
                Theme.of(context).dividerColor.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 14),
        ),
      );

  Widget _billCard(CartProvider cart) {
    Widget row(String label, String value,
            {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          bold ? FontWeight.w700 : FontWeight.w500,
                      color: color)),
              Text(value,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          bold ? FontWeight.w800 : FontWeight.w600,
                      color: color)),
            ],
          ),
        );

    String money(double v) => '₹${v.toStringAsFixed(0)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          row('Item Total', money(cart.itemTotal)),
          if (cart.totalSavings > 0)
            row('Savings on MRP', '-${money(cart.totalSavings)}',
                color: const Color(0xFF15803D)),
          row(
            'Delivery Fee',
            cart.deliveryFee == 0 ? 'FREE' : money(cart.deliveryFee),
            color:
                cart.deliveryFee == 0 ? const Color(0xFF15803D) : null,
          ),
          row('Platform Fee', money(cart.platformFee)),
          row('Handling Fee', money(cart.handlingFee)),
          if (cart.couponDiscount > 0)
            row('Coupon (${cart.appliedCoupon?.code})',
                '-${money(cart.couponDiscount)}',
                color: const Color(0xFF15803D)),
          const Divider(height: 16),
          row('To Pay', money(cart.grandTotal), bold: true),
        ]),
      ),
    );
  }
}


