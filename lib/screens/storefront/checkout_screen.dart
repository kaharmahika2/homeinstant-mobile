import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/address.dart';
import '../../providers/address_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/order_provider.dart';
import 'address_form_screen.dart';
import 'order_success_screen.dart';

/// Checkout: saved-address picker, delivery instructions,
/// mock payment method (COD / UPI / Card / Wallet) and Place Order.
class CheckoutScreen extends StatefulWidget {
  final VoidCallback? onOrderPlaced;
  const CheckoutScreen({super.key, this.onOrderPlaced});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Address? _selected;
  final _instructionsCtrl = TextEditingController();
  String _payment = 'COD';
  bool _placing = false;
  bool _autoDetectTried = false;

  static const _payments = [
    ('COD', 'Cash on Delivery', Icons.payments_outlined),
    ('Mock UPI', 'UPI (Mock)', Icons.qr_code_2),
    ('Mock Card', 'Card (Mock)', Icons.credit_card_outlined),
    ('Mock Wallet', 'Wallet (Mock)', Icons.account_balance_wallet_outlined),
  ];

  /// GPS → reverse-geocode → open the address form prefilled so the
  /// user only completes phone/house/PIN and saves.
  Future<void> _detectAndFillAddress() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _snack('Turn on location services first');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _snack('Location permission denied');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      String street = '', city = '', state = '', pin = '';
      try {
        final marks = await geo.Geocoding()
            .placemarkFromCoordinates(pos.latitude, pos.longitude);
        if (marks.isNotEmpty) {
          final m = marks.first;
          String pick(String? v) =>
              (v != null && v.trim().isNotEmpty) ? v.trim() : '';
          street = [
            pick(m.subLocality),
            pick(m.locality),
          ].where((s) => s.isNotEmpty).join(', ');
          city = pick(m.locality).isNotEmpty
              ? pick(m.locality)
              : pick(m.subAdministrativeArea);
          state = pick(m.administrativeArea);
          pin = pick(m.postalCode);
        }
      } catch (_) {/* proceed with blank fields */}

      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final prefill = Address(
        label: 'Home',
        fullName: auth.profile?.fullName ??
            auth.user?.displayName ??
            '',
        street: street,
        city: city,
        state: state,
        pincode: pin,
      );
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => AddressFormScreen(prefill: prefill)),
      );
      if (saved == true && mounted) {
        // Stream will refresh; select the default/newest address.
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) {
          final def = context.read<AddressProvider>().defaultAddress;
          if (def != null) setState(() => _selected = def);
        }
      }
    } catch (e) {
      _snack('Could not detect location: $e');
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  @override
  void dispose() {
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    final address = _selected;
    if (address == null || !address.isComplete) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select or add a delivery address')));
      return;
    }
    final cart = context.read<CartProvider>();
    if (cart.items.isEmpty) return;

    setState(() => _placing = true);

    // Mock payment gateway simulation (skipped for COD).
    if (_payment != 'COD') {
      final paid = await _mockPayment(cart.grandTotal);
      if (!mounted) return;
      if (!paid) {
        setState(() => _placing = false);
        return;
      }
    }

    final order = await context.read<OrderProvider>().placeOrder(
          address: address.oneLine,
          addressLabel: '${address.label} • ${address.fullName}',
          deliveryInstructions: _instructionsCtrl.text.trim(),
          paymentMethod: _payment,
        );

    if (!mounted) return;
    setState(() => _placing = false);

    if (order != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => OrderSuccessScreen(order: order)),
      );
      widget.onOrderPlaced?.call();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not place order. Please retry.')));
    }
  }

  /// Simulates a payment gateway — always succeeds for the demo.
  Future<bool> _mockPayment(double amount) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Mock Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Paying ₹${amount.toStringAsFixed(0)} via $_payment'),
            const SizedBox(height: 16),
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            const Text('Contacting payment gateway...',
                style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
    await Future.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return false;
    Navigator.of(context, rootNavigator: true).pop();
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Payment Successful'),
        content: Text(
            '₹${amount.toStringAsFixed(0)} paid via $_payment (mock).\nProceed to place your order?'),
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
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final addresses = context.watch<AddressProvider>();

    // Preselect default address once loaded.
    if (_selected == null && addresses.defaultAddress != null) {
      _selected = addresses.defaultAddress;
    }

    // No saved address → auto-detect live location once and continue.
    if (!_autoDetectTried &&
        !addresses.loading &&
        addresses.addresses.isEmpty) {
      _autoDetectTried = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _detectAndFillAddress();
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Delivery address
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Delivery Address',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              TextButton.icon(
                onPressed: _detectAndFillAddress,
                icon: const Icon(Icons.my_location, size: 18),
                label: const Text('Detect'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final saved = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AddressFormScreen()),
                  );
                  if (saved == true && mounted) {
                    await Future.delayed(
                        const Duration(milliseconds: 400));
                    final def =
                        context.read<AddressProvider>().defaultAddress;
                    if (def != null) {
                      setState(() => _selected = def);
                    }
                  }
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add New'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (addresses.loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (addresses.addresses.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  const Icon(Icons.location_off_outlined, size: 32),
                  const SizedBox(height: 8),
                  const Text('No saved address'),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _detectAndFillAddress,
                    icon: const Icon(Icons.my_location),
                    label: const Text('Detect my location'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AddressFormScreen()),
                    ),
                    child: const Text('Add manually'),
                  ),
                ]),
              ),
            )
          else
            ...addresses.addresses.map((a) => _addressTile(a)),

          // Delivery instructions
          const SizedBox(height: 20),
          const Text('Delivery Instructions (optional)',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _instructionsCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'e.g. Leave at door, ring bell twice',
              prefixIcon: Icon(Icons.notes_outlined),
            ),
          ),

          // Payment method
          const SizedBox(height: 20),
          const Text('Payment Method',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ..._payments.map((p) => RadioListTile<String>(
                value: p.$1,
                groupValue: _payment,
                onChanged: (v) => setState(() => _payment = v ?? 'COD'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(p.$2,
                    style: const TextStyle(fontSize: 14)),
                subtitle: p.$1 == 'COD'
                    ? const Text('Pay when your order arrives',
                        style: TextStyle(fontSize: 11.5))
                    : const Text('Demo gateway — no real charge',
                        style: TextStyle(fontSize: 11.5)),
                secondary: Icon(p.$3, size: 20),
              )),
          const SizedBox(height: 6),
          Text('Mock payments only — no real money is charged.',
              style: TextStyle(
                  fontSize: 11, color: Theme.of(context).hintColor)),

          // Bill summary (compact)
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                _billRow('Items (${cart.itemCount})',
                    '₹${cart.itemTotal.toStringAsFixed(0)}'),
                _billRow('Delivery',
                    cart.deliveryFee == 0
                        ? 'FREE'
                        : '₹${cart.deliveryFee.toStringAsFixed(0)}'),
                _billRow('Platform fee',
                    '₹${cart.platformFee.toStringAsFixed(0)}'),
                _billRow('Handling fee',
                    '₹${cart.handlingFee.toStringAsFixed(0)}'),
                if (cart.couponDiscount > 0)
                  _billRow('Coupon',
                      '-₹${cart.couponDiscount.toStringAsFixed(0)}'),
                const Divider(height: 16),
                _billRow('Total',
                    '₹${cart.grandTotal.toStringAsFixed(0)}',
                    bold: true),
              ]),
            ),
          ),

          const SizedBox(height: 20),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _placing ? null : _placeOrder,
              icon: _placing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                _placing
                    ? 'Placing order...'
                    : 'Place Order • ₹${cart.grandTotal.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _addressTile(Address a) {
    final selected = _selected?.id == a.id;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.brand : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: () => setState(() => _selected = a),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: selected ? AppColors.brand : Colors.grey,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(a.label,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13.5)),
                    if (a.isDefault) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('DEFAULT',
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF15803D))),
                      ),
                    ],
                  ]),
                  Text('${a.fullName} • ${a.phone}',
                      style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(a.oneLine,
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).hintColor)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AddressFormScreen(existing: a)),
                );
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _billRow(String label, String value, {bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        bold ? FontWeight.w700 : FontWeight.w500)),
            Text(value,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      );
}

