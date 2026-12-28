import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/order.dart';
import '../services/firebase_service.dart';
import 'auth_provider.dart';
import 'cart_provider.dart';

/// Streams the current user's orders from Firestore.
class OrderProvider extends ChangeNotifier {
  OrderProvider(this.auth, this.cart) {
    auth.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final AuthProvider auth;
  final CartProvider cart;
  StreamSubscription? _sub;
  List<Order> _orders = [];
  bool _loading = true;
  String? _error;
  bool _placing = false;

  List<Order> get orders => _orders;
  bool get loading => _loading;
  String? get error => _error;
  bool get placing => _placing;

  List<Order> get activeOrders => _orders.where((o) => o.isActive).toList();
  List<Order> get pastOrders => _orders.where((o) => !o.isActive).toList();

  void _onAuthChanged() {
    _sub?.cancel();
    final uid = auth.user?.uid;
    if (uid == null) {
      _orders = [];
      _loading = false;
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    _sub = FirebaseService.instance.myOrdersStream(uid).listen(
      (list) {
        _orders = list;
        _loading = false;
        _error = null;
        notifyListeners();
      },
      onError: (e) {
        _loading = false;
        _error = e.toString();
        notifyListeners();
      },
    );
  }

  /// Places an order with the full billing breakdown from the cart.
  Future<Order?> placeOrder({
    required String address,
    required String addressLabel,
    required String deliveryInstructions,
    required String paymentMethod,
  }) async {
    final u = auth.user;
    if (u == null || cart.items.isEmpty) return null;
    _placing = true;
    _error = null;
    notifyListeners();
    try {
      final order = await FirebaseService.instance.placeOrder(
        uid: u.uid,
        name: auth.profile?.fullName ?? u.displayName ?? '',
        email: u.email ?? '',
        phone: auth.profile?.phone ?? '',
        items: cart.orderItems(),
        itemTotal: cart.itemTotal,
        deliveryFee: cart.deliveryFee,
        platformFee: cart.platformFee,
        handlingFee: cart.handlingFee,
        discount: cart.couponDiscount,
        couponCode: cart.appliedCoupon?.code ?? '',
        address: address,
        addressLabel: addressLabel,
        deliveryInstructions: deliveryInstructions,
        paymentMethod: paymentMethod,
      );
      cart.clearCart();
      _placing = false;
      notifyListeners();
      return order;
    } catch (e) {
      _error = e.toString();
      _placing = false;
      notifyListeners();
      return null;
    }
  }

  /// Re-add all items from a past order to the cart.
  Future<int> reorder(Order order) async {
    var added = 0;
    for (final item in order.items) {
      if (item.productId.isEmpty) continue;
      final p = await FirebaseService.instance.productById(item.productId);
      if (p == null || p.stock <= 0) continue;
      for (var i = 0; i < item.quantity; i++) {
        if (cart.getItemQty(p.id) >= p.stock) break;
        cart.addToCart(p);
        added++;
      }
    }
    return added;
  }

  /// Customer cancels their own order (placed/confirmed only).
  Future<bool> cancelOrder(String orderId) async {
    final u = auth.user;
    if (u == null) return false;
    try {
      await FirebaseService.instance.cancelOrder(orderId,
          actorUid: u.uid,
          actorRole: auth.profile?.role ?? 'customer');
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
