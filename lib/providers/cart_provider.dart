import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/cart_item.dart';
import '../models/coupon.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../core/constants/app_constants.dart';
import '../core/storage/storage_service.dart';
import '../services/firebase_service.dart';
import 'auth_provider.dart';

/// Cart state: local shared_preferences cache + Firestore sync per user.
/// Totals mirror a quick-commerce bill:
///   itemTotal + deliveryFee + platformFee + handlingFee − coupon discount.
class CartProvider extends ChangeNotifier {
  final AuthProvider auth;
  CartProvider(this.auth) {
    auth.addListener(_onAuthChanged);
    _load();
  }

  Map<String, List<CartItem>> _cartMap = {};
  bool _loaded = false;
  Coupon? _appliedCoupon;
  Timer? _syncDebounce;

  List<CartItem> get items =>
      _cartMap[auth.user?.uid ?? 'guest'] ?? const [];
  bool get loaded => _loaded;
  Coupon? get appliedCoupon => _appliedCoupon;

  void _onAuthChanged() {
    _appliedCoupon = null;
    _syncToFirestore();
    notifyListeners();
  }

  Future<void> _load() async {
    final raw = await StorageService.instance.cartMapRaw;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _cartMap = decoded.map((key, value) => MapEntry(
              key,
              (value as List)
                  .whereType<Map<String, dynamic>>()
                  .map(CartItem.fromJson)
                  .toList(),
            ));
      } catch (_) {
        _cartMap = {};
      }
    }
    _loaded = true;
    notifyListeners();
    _syncFromFirestore();
  }

  /// Pull the Firestore cart (source of truth when logged in).
  Future<void> _syncFromFirestore() async {
    final uid = auth.user?.uid;
    if (uid == null || !FirebaseService.instance.ready) return;
    try {
      final doc = await FirebaseService.instance.db
          .collection(AppConstants.cartsCollection)
          .doc(uid)
          .get();
      final raw = doc.data()?['items'];
      if (raw is List) {
        final remote = raw
            .whereType<Map>()
            .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (remote.isNotEmpty || items.isEmpty) {
          _cartMap[uid] = remote;
          notifyListeners();
        }
      }
    } catch (_) {/* offline — keep local */}
  }

  /// Debounced Firestore write so rapid +/- taps don't spam writes.
  void _syncToFirestore() {
    final uid = auth.user?.uid;
    if (uid == null || !FirebaseService.instance.ready) return;
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 600), () {
      FirebaseService.instance.saveCart(uid, items).catchError((_) {});
    });
  }

  /// Serializes cart writes so rapid mutations can't interleave, and lets
  /// tests await [idle] to know persistence has fully flushed.
  Future<void> _persistQueue = Future.value();

  /// Completes when all queued cart writes have finished.
  Future<void> get idle => _persistQueue;

  Future<void> _persist() {
    final encoded = jsonEncode(_cartMap.map(
      (k, v) => MapEntry(k, v.map((i) => i.toJson()).toList()),
    ));
    _persistQueue = _persistQueue.then(
      (_) => StorageService.instance.setCartMapRaw(encoded),
    );
    _syncToFirestore();
    return _persistQueue;
  }

  // ---------- Mutations ----------
  void addToCart(Product product) {
    if (product.stock <= 0) return;
    final key = auth.user?.uid ?? 'guest';
    final list = List<CartItem>.from(_cartMap[key] ?? []);
    final idx = list.indexWhere((i) => i.product.id == product.id);
    if (idx >= 0) {
      final existing = list[idx];
      if (existing.quantity >= product.stock) return;
      list[idx] = existing.copyWith(quantity: existing.quantity + 1);
    } else {
      list.add(CartItem(product: product, quantity: 1));
    }
    _cartMap[key] = list;
    _persist();
    notifyListeners();
  }

  void decrementItem(String productId) {
    final key = auth.user?.uid ?? 'guest';
    final list = List<CartItem>.from(_cartMap[key] ?? []);
    final idx = list.indexWhere((i) => i.product.id == productId);
    if (idx < 0) return;
    final next = list[idx].quantity - 1;
    if (next <= 0) {
      list.removeAt(idx);
    } else {
      list[idx] = list[idx].copyWith(quantity: next);
    }
    _cartMap[key] = list;
    _persist();
    notifyListeners();
  }

  void removeItem(String productId) {
    final key = auth.user?.uid ?? 'guest';
    final list = List<CartItem>.from(_cartMap[key] ?? [])
      ..removeWhere((i) => i.product.id == productId);
    _cartMap[key] = list;
    _persist();
    notifyListeners();
  }

  void clearCart() {
    _cartMap[auth.user?.uid ?? 'guest'] = [];
    _appliedCoupon = null;
    _persist();
    notifyListeners();
  }

  // ---------- Coupon ----------
  String? applyCoupon(Coupon coupon) {
    final err = coupon.validate(itemTotal);
    if (err != null) return err;
    _appliedCoupon = coupon;
    notifyListeners();
    return null;
  }

  void removeCoupon() {
    _appliedCoupon = null;
    notifyListeners();
  }

  int getItemQty(String productId) => items
      .where((i) => i.product.id == productId)
      .fold(0, (s, i) => s + i.quantity);

  // ---------- Totals ----------
  int get itemCount => items.fold(0, (s, i) => s + i.quantity);

  double get itemTotal =>
      items.fold(0.0, (s, i) => s + i.product.price * i.quantity);

  double get mrpTotal =>
      items.fold(0.0, (s, i) => s + i.product.mrp * i.quantity);

  double get totalSavings => (mrpTotal - itemTotal).clamp(0.0, double.infinity);

  double get deliveryFee => itemTotal == 0
      ? 0
      : itemTotal >= AppConstants.freeDeliveryThreshold
          ? 0
          : AppConstants.deliveryFeeBelowThreshold;

  double get platformFee =>
      itemTotal == 0 ? 0 : AppConstants.platformFee;

  double get handlingFee =>
      itemTotal == 0 ? 0 : AppConstants.handlingFee;

  double get couponDiscount =>
      _appliedCoupon?.discountFor(itemTotal) ?? 0;

  double get freeDeliveryGap =>
      (AppConstants.freeDeliveryThreshold - itemTotal)
          .clamp(0.0, double.infinity);

  double get grandTotal =>
      (itemTotal + deliveryFee + platformFee + handlingFee - couponDiscount)
          .clamp(0.0, double.infinity);

  /// Order payload for Firestore.
  List<OrderItem> orderItems() => items
      .map((i) => OrderItem(
            productId: i.product.id,
            name: i.product.name,
            unit: i.product.unit,
            image: i.product.image,
            price: i.product.price,
            quantity: i.quantity,
          ))
      .toList();

  @override
  void dispose() {
    _syncDebounce?.cancel();
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
