import 'dart:async';
import 'package:flutter/foundation.dart'
    show ChangeNotifier;
import '../core/constants/app_constants.dart';
import '../models/app_user.dart';
import '../models/category.dart';
import '../models/coupon.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../services/firebase_service.dart';

/// Admin data + mutations (products, categories, orders, coupons, users).
class AdminProvider extends ChangeNotifier {
  StreamSubscription? _ordersSub;
  List<Order> _orders = [];
  bool _loading = false;
  String? _error;
  bool _started = false;

  List<Order> get orders => _orders;
  bool get loading => _loading;
  String? get error => _error;

  void start() {
    if (_started || !FirebaseService.instance.ready) return;
    _started = true;
    _loading = true;
    _ordersSub = FirebaseService.instance.allOrdersStream().listen((list) {
      _orders = list;
      _loading = false;
      notifyListeners();
    }, onError: (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
    });
  }

  Future<List<AppUser>> users() => FirebaseService.instance.allUsers();

  Future<void> setUserRole(String uid, String role,
          {String? actorUid}) =>
      FirebaseService.instance.setUserRole(uid, role, actorUid: actorUid);

  Future<void> setUserActive(String uid, bool active, {String? actorUid}) =>
      FirebaseService.instance.setUserActive(uid, active, actorUid: actorUid);

  /// Delivery partners available for order assignment.
  Stream<List<AppUser>> deliveryPartners() =>
      FirebaseService.instance
          .usersByRole(AppConstants.roleDeliveryPartner);

  Future<void> saveProduct(Product p) {
    final col = FirebaseService.instance.db.collection('products');
    final data = p.toJson();
    return p.id.isEmpty ? col.add(data) : col.doc(p.id).set(data);
  }

  Future<void> deleteProduct(String id) => FirebaseService.instance.db
      .collection('products')
      .doc(id)
      .delete();

  Future<void> saveCategory(Category c) =>
      FirebaseService.instance.saveCategory(c);

  Future<void> deleteCategory(String id) =>
      FirebaseService.instance.deleteCategory(id);

  Future<void> saveCoupon(Coupon c) =>
      FirebaseService.instance.saveCoupon(c);

  Future<void> deleteCoupon(String id) =>
      FirebaseService.instance.deleteCoupon(id);

  /// Admin: advance an order one step (full oversight).
  Future<bool> advanceOrder(String orderId) async {
    final order = _orders.where((o) => o.id == orderId).firstOrNull;
    final next = order?.nextStatus;
    if (next == null) return false;
    try {
      await FirebaseService.instance.adminSetOrderStatus(orderId, next,
          actorUid: FirebaseService.instance.auth.currentUser?.uid ?? '');
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Admin: assign a delivery partner to an order.
  Future<bool> assignPartner(
      String orderId, String partnerUid, String partnerName) async {
    try {
      await FirebaseService.instance.assignDeliveryPartner(
          orderId, partnerUid, partnerName,
          actorUid: FirebaseService.instance.auth.currentUser?.uid ?? '',
          actorRole: AppConstants.roleAdmin);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> cancelOrder(String orderId) async {
    try {
      await FirebaseService.instance.adminSetOrderStatus(
          orderId, 'cancelled',
          actorUid: FirebaseService.instance.auth.currentUser?.uid ?? '');
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<int> seedCatalog() => FirebaseService.instance.seedCatalog();

  @override
  void dispose() {
    _ordersSub?.cancel();
    super.dispose();
  }
}
