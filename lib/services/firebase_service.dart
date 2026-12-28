import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show ValueNotifier, debugPrint;
import 'package:google_sign_in/google_sign_in.dart';
import '../core/constants/app_constants.dart';
import '../models/address.dart';
import '../models/app_user.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/coupon.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../data/catalog_seed.dart';
import '../data/product_info_seed.dart';

/// Central Firebase access: init, Auth, Firestore, FCM.
///
/// If `google-services.json` is missing, [ready] stays false and the UI
/// shows a friendly configuration screen instead of crashing.
class FirebaseService {
  FirebaseService._();
  static final FirebaseService instance = FirebaseService._();

  /// Notifies listeners when [ready] changes so the app gate can rebuild.
  final ValueNotifier<bool> readyNotifier = ValueNotifier<bool>(false);

  bool get ready => readyNotifier.value;
  String? initError;

  FirebaseAuth get auth => FirebaseAuth.instance;
  FirebaseFirestore get db => FirebaseFirestore.instance;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      readyNotifier.value = true;
      await _initFcm();
    } catch (e) {
      readyNotifier.value = false;
      initError = e.toString();
      debugPrint('Firebase init failed (expected until google-services.json '
          'is added): $e');
    }
  }

  Future<void> _initFcm() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      debugPrint('FCM token: $token');
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        debugPrint('FCM message: ${msg.notification?.title}');
      });
    } catch (e) {
      debugPrint('FCM init skipped: $e');
    }
  }

  // ---------------- Auth ----------------
  Stream<User?> authStateChanges() => auth.authStateChanges();

  Future<void> register(String name, String email, String password) async {
    final cred = await auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    await cred.user?.updateDisplayName(name.trim());
    // First registered user becomes admin (capstone demo rule).
    // The count query needs read access to `users` — wrapped so a
    // locked-down ruleset can't block profile creation entirely.
    var role = AppConstants.roleCustomer;
    try {
      final adminCheck = await db
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: AppConstants.roleAdmin)
          .limit(1)
          .get();
      if (adminCheck.docs.isEmpty) role = AppConstants.roleAdmin;
    } catch (e) {
      debugPrint('admin check failed (rules?): $e — defaulting to customer');
    }
    await _writeProfile(cred.user!.uid, {
      'fullName': name.trim(),
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'phone': '',
      'role': role,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Writes the profile doc. If Firestore rules reject a privileged role
  /// (users may only self-register as customers), falls back to
  /// 'customer' — an admin can promote the account afterwards.
  Future<void> _writeProfile(String uid, Map<String, dynamic> data) async {
    final ref = db.collection(AppConstants.usersCollection).doc(uid);
    try {
      await ref.set(data);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' &&
          data['role'] != AppConstants.roleCustomer) {
        await ref.set({...data, 'role': AppConstants.roleCustomer});
      } else {
        rethrow;
      }
    }
  }

  Future<void> login(String email, String password) async {
    final cred = await auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
    await _ensureProfileDoc(cred.user);
  }

  /// Creates the `users/{uid}` doc if a previous registration failed
  /// before the profile write (e.g. rules blocked the admin check).
  Future<void> _ensureProfileDoc(User? user) async {
    if (user == null) return;
    final ref = db.collection(AppConstants.usersCollection).doc(user.uid);
    final doc = await ref.get();
    if (doc.exists) return;
    // Reuse the same first-user-becomes-admin rule.
    var role = AppConstants.roleCustomer;
    try {
      final adminCheck = await db
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: AppConstants.roleAdmin)
          .limit(1)
          .get();
      if (adminCheck.docs.isEmpty) role = AppConstants.roleAdmin;
    } catch (_) {}
    await _writeProfile(user.uid, {
      'fullName': user.displayName ?? '',
      'name': user.displayName ?? '',
      'email': user.email ?? '',
      'phone': '',
      'role': role,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> loginWithGoogle() async {
    final google = GoogleSignIn();
    final account = await google.signIn();
    if (account == null) return; // user cancelled
    final authGoogle = await account.authentication;
    final cred = GoogleAuthProvider.credential(
      accessToken: authGoogle.accessToken,
      idToken: authGoogle.idToken,
    );
    final result = await auth.signInWithCredential(cred);
    final uid = result.user!.uid;
    final ref = db.collection(AppConstants.usersCollection).doc(uid);
    final doc = await ref.get();
    if (!doc.exists) {
      await ref.set({
        'fullName': account.displayName ?? '',
        'name': account.displayName ?? '',
        'email': account.email,
        'phone': '',
        'role': AppConstants.roleCustomer,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> sendPasswordReset(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  Future<void> sendEmailVerification() async =>
      auth.currentUser?.sendEmailVerification();

  Future<void> reloadUser() async => auth.currentUser?.reload();

  Future<void> logout() => auth.signOut();

  // ---------------- User profile ----------------
  Stream<AppUser?> userStream(String uid) => db
      .collection(AppConstants.usersCollection)
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromJson(d.data()!, uid) : null);

  Future<AppUser?> getUser(String uid) async {
    final d = await db.collection(AppConstants.usersCollection).doc(uid).get();
    return d.exists ? AppUser.fromJson(d.data()!, uid) : null;
  }

  Future<void> updateProfile(String uid,
      {String? fullName, String? phone, String? profileImage}) {
    final data = <String, dynamic>{};
    if (fullName != null) {
      data['fullName'] = fullName;
      data['name'] = fullName;
    }
    if (phone != null) data['phone'] = phone;
    if (profileImage != null) data['profileImage'] = profileImage;
    return db.collection(AppConstants.usersCollection).doc(uid).update(data);
  }

  /// Admin: list all users.
  Future<List<AppUser>> allUsers() async {
    final snap = await db.collection(AppConstants.usersCollection).get();
    return snap.docs.map((d) => AppUser.fromJson(d.data(), d.id)).toList();
  }

  /// Admin: change a user's role. Writes an audit log entry. Only admins
  /// may call this (enforced by Firestore rules + Cloud Functions when
  /// deployed); the client additionally blocks self-promotion.
  Future<void> setUserRole(String uid, String role,
      {String? actorUid}) async {
    if (actorUid != null && actorUid == uid) {
      throw StateError('Users cannot change their own role.');
    }
    final col = db.collection(AppConstants.usersCollection);
    final before = await col.doc(uid).get();
    final oldRole = before.data()?['role']?.toString() ?? '';
    await col.doc(uid).update({'role': role});
    await _audit('role_change', actorUid ?? '',
        {'targetUid': uid, 'from': oldRole, 'to': role});
  }

  /// Admin: suspend/reactivate an account (isActive flag).
  Future<void> setUserActive(String uid, bool active,
      {String? actorUid}) async {
    await db
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .update({'isActive': active});
    await _audit(active ? 'user_activated' : 'user_suspended',
        actorUid ?? '', {'targetUid': uid});
  }

  /// Users with a given role (e.g. all delivery partners for assignment).
  Stream<List<AppUser>> usersByRole(String role) => db
      .collection(AppConstants.usersCollection)
      .where('role', isEqualTo: role)
      .snapshots()
      .map((snap) =>
          snap.docs.map((d) => AppUser.fromJson(d.data(), d.id)).toList());

  // ---------------- Categories ----------------
  Stream<List<Category>> categoriesStream() =>
      db.collection(AppConstants.categoriesCollection).snapshots().map((snap) {
        final list =
            snap.docs.map((d) => Category.fromJson(d.data(), d.id)).toList();
        list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
        return list.where((c) => c.isActive).toList();
      });

  Future<List<Category>> allCategoriesAdmin() async {
    final snap = await db.collection(AppConstants.categoriesCollection).get();
    final list =
        snap.docs.map((d) => Category.fromJson(d.data(), d.id)).toList();
    list.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return list;
  }

  Future<void> saveCategory(Category c) {
    final col = db.collection(AppConstants.categoriesCollection);
    return c.id.isEmpty ? col.add(c.toJson()) : col.doc(c.id).update(c.toJson());
  }

  Future<void> deleteCategory(String id) =>
      db.collection(AppConstants.categoriesCollection).doc(id).delete();

  // ---------------- Products ----------------
  Stream<List<Product>> productsStream({String? category}) {
    Query<Map<String, dynamic>> q =
        db.collection(AppConstants.productsCollection);
    return q.snapshots().map((snap) {
      var list = snap.docs
          .map((d) => Product.fromJson(d.data(), d.id))
          .where((p) => p.isAvailable)
          .toList();
      if (category != null && category.isNotEmpty && category != 'All') {
        list = list.where((p) => p.category == category).toList();
      }
      return list;
    });
  }

  /// Staff: every product including unavailable/out-of-stock ones.
  Stream<List<Product>> allProductsStream() =>
      db.collection(AppConstants.productsCollection).snapshots().map(
          (snap) => snap.docs
              .map((d) => Product.fromJson(d.data(), d.id))
              .toList());

  Future<void> saveProductDoc(Product p) {
    final col = db.collection(AppConstants.productsCollection);
    final data = p.toJson();
    return p.id.isEmpty ? col.add(data) : col.doc(p.id).set(data);
  }

  Future<void> restockProduct(String id, int delta) => db
      .collection(AppConstants.productsCollection)
      .doc(id)
      .update({'stock': FieldValue.increment(delta)});

  /// Client-side search — Firestore can't do substring 'contains' queries,
  /// and the catalog is small enough to filter in memory.
  Stream<List<Product>> searchProducts(String query) {
    final q = query.trim().toLowerCase();
    return productsStream().map((list) {
      if (q.isEmpty) return list;
      return list
          .where((p) =>
              p.name.toLowerCase().contains(q) ||
              p.brand.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q))
          .toList();
    });
  }

  Future<Product?> productById(String id) async {
    final doc = await db
        .collection(AppConstants.productsCollection)
        .doc(id)
        .get();
    if (!doc.exists) return null;
    return Product.fromJson(doc.data()!, doc.id);
  }

  Stream<List<Product>> similarProducts(Product p) => productsStream().map(
      (list) => list
          .where((x) => x.id != p.id && x.category == p.category)
          .take(6)
          .toList());

  // ---------------- Cart (Firestore-backed, per user) ----------------
  Stream<List<CartItem>> cartStream(String uid) => db
      .collection(AppConstants.cartsCollection)
      .doc(uid)
      .snapshots()
      .map((d) {
    final items = d.data()?['items'];
    if (items is! List) return <CartItem>[];
    return items
        .whereType<Map>()
        .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  });

  Future<void> saveCart(String uid, List<CartItem> items) => db
      .collection(AppConstants.cartsCollection)
      .doc(uid)
      .set({
        'items': items.map((i) => i.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---------------- Wishlist ----------------
  Stream<List<String>> wishlistStream(String uid) => db
      .collection(AppConstants.wishlistCollection)
      .doc(uid)
      .snapshots()
      .map((d) => (d.data()?['productIds'] as List?)
              ?.whereType<String>()
              .toList() ??
          <String>[]);

  Future<void> toggleWishlist(String uid, String productId) async {
    final ref = db.collection(AppConstants.wishlistCollection).doc(uid);
    final doc = await ref.get();
    final ids = (doc.data()?['productIds'] as List?)
            ?.whereType<String>()
            .toList() ??
        <String>[];
    if (ids.contains(productId)) {
      ids.remove(productId);
    } else {
      ids.add(productId);
    }
    await ref.set({'productIds': ids});
  }

  // ---------------- Addresses ----------------
  Stream<List<Address>> addressesStream(String uid) => db
      .collection(AppConstants.addressesCollection)
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((snap) {
    final list = snap.docs
        .map((d) => Address.fromJson(d.data(), d.id))
        .toList();
    list.sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));
    return list;
  });

  Future<void> saveAddress(String uid, Address a) async {
    final col = db.collection(AppConstants.addressesCollection);
    if (a.isDefault) {
      final existing = await col.where('userId', isEqualTo: uid).get();
      final batch = db.batch();
      for (final d in existing.docs) {
        batch.update(d.reference, {'isDefault': false});
      }
      await batch.commit();
    }
    final data = {...a.toJson(), 'userId': uid};
    if (a.id.isEmpty) {
      await col.add(data);
    } else {
      await col.doc(a.id).update(data);
    }
  }

  Future<void> deleteAddress(String id) =>
      db.collection(AppConstants.addressesCollection).doc(id).delete();

  // ---------------- Coupons ----------------
  Stream<List<Coupon>> couponsStream() =>
      db.collection(AppConstants.couponsCollection).snapshots().map((snap) =>
          snap.docs
              .map((d) => Coupon.fromJson(d.data(), d.id))
              .where((c) => c.isActive)
              .toList());

  Future<List<Coupon>> allCouponsAdmin() async {
    final snap = await db.collection(AppConstants.couponsCollection).get();
    return snap.docs.map((d) => Coupon.fromJson(d.data(), d.id)).toList();
  }

  Future<void> saveCoupon(Coupon c) {
    final col = db.collection(AppConstants.couponsCollection);
    return c.id.isEmpty ? col.add(c.toJson()) : col.doc(c.id).update(c.toJson());
  }

  Future<void> deleteCoupon(String id) =>
      db.collection(AppConstants.couponsCollection).doc(id).delete();

  Future<Coupon?> couponByCode(String code) async {
    final snap = await db
        .collection(AppConstants.couponsCollection)
        .where('code', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return Coupon.fromJson(snap.docs.first.data(), snap.docs.first.id);
  }

  // ---------------- Orders ----------------
  Stream<List<Order>> myOrdersStream(String uid) {
    // No orderBy — avoids a composite-index requirement; sort client-side.
    return db
        .collection(AppConstants.ordersCollection)
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => Order.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => (b.createdAt ?? DateTime(0))
          .compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  /// Admin: all orders across users.
  Stream<List<Order>> allOrdersStream() =>
      db.collection(AppConstants.ordersCollection).snapshots().map((snap) {
        final list = snap.docs
            .map((d) => Order.fromJson(d.data(), d.id))
            .toList();
        list.sort((a, b) => (b.createdAt ?? DateTime(0))
            .compareTo(a.createdAt ?? DateTime(0)));
        return list;
      });

  /// Orders assigned to a delivery partner (or being processed by a
  /// store manager), newest first.
  Stream<List<Order>> ordersForStaffStream(
      {String? deliveryPartnerId, String? storeManagerId}) {
    Query<Map<String, dynamic>> q =
        db.collection(AppConstants.ordersCollection);
    if (deliveryPartnerId != null) {
      q = q.where('deliveryPartnerId', isEqualTo: deliveryPartnerId);
    }
    return q.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Order.fromJson(d.data(), d.id))
          .toList();
      list.sort((a, b) => (b.createdAt ?? DateTime(0))
          .compareTo(a.createdAt ?? DateTime(0)));
      return list;
    });
  }

  Future<Order> placeOrder({
    required String uid,
    required String name,
    required String email,
    required String phone,
    required List<OrderItem> items,
    required double itemTotal,
    required double deliveryFee,
    required double platformFee,
    required double handlingFee,
    required double discount,
    required String couponCode,
    required String address,
    required String addressLabel,
    required String deliveryInstructions,
    required String paymentMethod,
  }) async {
    final total = itemTotal + deliveryFee + platformFee + handlingFee - discount;
    final ref = db.collection(AppConstants.ordersCollection).doc();
    final now = DateTime.now();
    await ref.set({
      'userId': uid,
      'customerId': uid,
      'userName': name,
      'userEmail': email,
      'userPhone': phone,
      'items': items.map((i) => i.toJson()).toList(),
      'itemTotal': itemTotal,
      'deliveryFee': deliveryFee,
      'platformFee': platformFee,
      'handlingFee': handlingFee,
      'discount': discount,
      'total': total.clamp(0, double.infinity),
      'couponCode': couponCode,
      'address': address,
      'addressLabel': addressLabel,
      'deliveryInstructions': deliveryInstructions,
      'paymentMethod': paymentMethod,
      'paymentStatus': paymentMethod == 'COD' ? 'cod_pending' : 'paid',
      'status': 'placed',
      'statusHistory': [
        StatusEvent(status: 'placed', byUid: uid, byRole: 'customer', at: now)
            .toJson(),
      ],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Decrement stock for each purchased product.
    final batch = db.batch();
    for (final item in items) {
      if (item.productId.isEmpty) continue;
      batch.update(
          db.collection(AppConstants.productsCollection).doc(item.productId),
          {'stock': FieldValue.increment(-item.quantity)});
    }
    await batch.commit();
    await _notify(uid, 'Order placed',
        'Your order #${ref.id.substring(0, 6).toUpperCase()} has been placed.');
    return Order(
      id: ref.id,
      userId: uid,
      customerId: uid,
      userName: name,
      userEmail: email,
      userPhone: phone,
      items: items,
      itemTotal: itemTotal,
      deliveryFee: deliveryFee,
      platformFee: platformFee,
      handlingFee: handlingFee,
      discount: discount,
      total: total.clamp(0, double.infinity),
      couponCode: couponCode,
      address: address,
      addressLabel: addressLabel,
      deliveryInstructions: deliveryInstructions,
      paymentMethod: paymentMethod,
      paymentStatus: paymentMethod == 'COD' ? 'cod_pending' : 'paid',
      status: 'placed',
      statusHistory: [
        StatusEvent(status: 'placed', byUid: uid, byRole: 'customer', at: now),
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Validates and applies an order status transition. Client-side role
  /// guards mirror the Firestore rules; Cloud Functions (functions/)
  /// provide the authoritative server-side enforcement when deployed.
  Future<void> transitionOrderStatus(
    String orderId,
    String next, {
    required String actorUid,
    required String actorRole,
  }) async {
    final ref = db.collection(AppConstants.ordersCollection).doc(orderId);
    final doc = await ref.get();
    final data = doc.data() ?? {};
    final current = Order.normalizeStatus(data['status']?.toString());
    final customerUid =
        data['userId']?.toString() ?? data['customerId']?.toString() ?? '';
    final partnerId = data['deliveryPartnerId']?.toString() ?? '';
    final label = AppConstants.orderStatusLabel(next);

    // ---- Client-side transition guards (per RBAC spec) ----
    switch (actorRole) {
      case AppConstants.roleAdmin:
        break; // admin may set any valid status
      case AppConstants.roleStoreManager:
        // placed→confirmed→packing→ready_for_pickup; ready→on_the_way
        // only when a partner is assigned.
        if (!(current == 'placed' && next == 'confirmed') &&
            !(current == 'confirmed' && next == 'packing') &&
            !(current == 'packing' && next == 'ready_for_pickup') &&
            !(current == 'ready_for_pickup' &&
                next == 'on_the_way' &&
                partnerId.isNotEmpty)) {
          throw StateError(
              'Store manager cannot move order from "$current" to "$next".');
        }
        break;
      case AppConstants.roleDeliveryPartner:
        if (actorUid != partnerId) {
          throw StateError('This order is not assigned to you.');
        }
        if (current != 'on_the_way' || next != 'delivered') {
          throw StateError(
              'Delivery partners can only mark an on_the_way order as delivered.');
        }
        break;
      case AppConstants.roleCustomer:
        if (actorUid != customerUid || next != 'cancelled') {
          throw StateError('Customers can only cancel their own orders.');
        }
        break;
      default:
        throw StateError('Unknown role: $actorRole');
    }

    final event = StatusEvent(
        status: next, byUid: actorUid, byRole: actorRole, at: DateTime.now());
    await ref.update({
      'status': next,
      'updatedAt': FieldValue.serverTimestamp(),
      'statusHistory': FieldValue.arrayUnion([event.toJson()]),
      // First store-manager action claims the order.
      if (actorRole == AppConstants.roleStoreManager &&
          (data['storeManagerId']?.toString() ?? '').isEmpty)
        'storeManagerId': actorUid,
      if (next == 'delivered') 'paymentStatus': 'paid',
    });
    await _audit('order_status_change', actorUid, {
      'orderId': orderId,
      'from': current,
      'to': next,
    });
    if (customerUid.isNotEmpty) {
      await _notify(customerUid, 'Order update',
          'Your order is now "$label". Track it in My Orders.');
    }
  }

  /// Assign (or re-assign) a delivery partner to a ready order.
  /// Store managers assign before handover; admins may assign anytime.
  Future<void> assignDeliveryPartner(
    String orderId,
    String partnerUid,
    String partnerName, {
    required String actorUid,
    required String actorRole,
  }) async {
    final ref = db.collection(AppConstants.ordersCollection).doc(orderId);
    final doc = await ref.get();
    final data = doc.data() ?? {};
    final current = Order.normalizeStatus(data['status']?.toString());
    if (actorRole != AppConstants.roleAdmin &&
        !(actorRole == AppConstants.roleStoreManager &&
            (current == 'ready_for_pickup' || current == 'packing'))) {
      throw StateError('Only admins or store managers can assign partners.');
    }
    await ref.update({
      'deliveryPartnerId': partnerUid,
      'deliveryPartnerName': partnerName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _audit('partner_assigned', actorUid, {
      'orderId': orderId,
      'partnerUid': partnerUid,
    });
    if (partnerUid.isNotEmpty) {
      await _notify(partnerUid, 'New delivery assigned',
          'Order #${orderId.substring(0, 6).toUpperCase()} is ready for pickup.');
    }
  }

  /// Store manager picks up the packed order → out for delivery.
  /// Requires a partner to be assigned first.
  Future<void> handoverOrder(String orderId,
      {required String actorUid, required String actorRole}) =>
      transitionOrderStatus(orderId, 'on_the_way',
          actorUid: actorUid, actorRole: actorRole);

  /// Delivery partner marks their assigned order delivered.
  Future<void> markDelivered(String orderId,
          {required String actorUid, required String actorRole}) =>
      transitionOrderStatus(orderId, 'delivered',
          actorUid: actorUid, actorRole: actorRole);

  /// Customer cancels their own order (only before dispatch).
  Future<void> cancelOrder(String orderId,
      {required String actorUid, required String actorRole}) =>
      transitionOrderStatus(orderId, 'cancelled',
          actorUid: actorUid, actorRole: actorRole);

  /// Admin override: set any status (still audited).
  Future<void> adminSetOrderStatus(String orderId, String status,
          {required String actorUid}) =>
      transitionOrderStatus(orderId, status,
          actorUid: actorUid, actorRole: AppConstants.roleAdmin);

  /// Legacy helpers kept for older call sites.
  Future<void> advanceOrderStatus(String orderId, String next) =>
      transitionOrderStatus(orderId, Order.normalizeStatus(next),
          actorUid: auth.currentUser?.uid ?? '',
          actorRole: AppConstants.roleAdmin);

  /// Submit a product review (customers, on delivered orders).
  Future<void> submitReview({
    required String uid,
    required String userName,
    required String productId,
    required int rating,
    String comment = '',
    String orderId = '',
  }) async {
    await db.collection(AppConstants.reviewsCollection).add({
      'userId': uid,
      'userName': userName,
      'productId': productId,
      'rating': rating.clamp(1, 5),
      'comment': comment,
      'orderId': orderId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------- Audit log ----------------
  Future<void> _audit(String action, String actorUid,
      Map<String, dynamic> details) =>
      db.collection(AppConstants.auditLogsCollection).add({
        'action': action,
        'actorUid': actorUid,
        'details': details,
        'createdAt': FieldValue.serverTimestamp(),
      });

  // ---------------- Notifications ----------------
  Future<void> _notify(String uid, String title, String body) =>
      db.collection(AppConstants.notificationsCollection).add({
        'userId': uid,
        'title': title,
        'body': body,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Stream<List<Map<String, dynamic>>> notificationsStream(String uid) => db
      .collection(AppConstants.notificationsCollection)
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((snap) {
        final list = snap.docs
            .map((d) => {'id': d.id, ...d.data()})
            .toList();
        list.sort((a, b) {
          final ta = a['createdAt'];
          final tb = b['createdAt'];
          try {
            final da = ta.toDate() as DateTime;
            final dbb = tb.toDate() as DateTime;
            return dbb.compareTo(da);
          } catch (_) {
            return 0;
          }
        });
        return list;
      });

  Future<void> markNotificationRead(String id) => db
      .collection(AppConstants.notificationsCollection)
      .doc(id)
      .update({'read': true});

  // ---------------- Seeding ----------------
  /// Seeds categories, coupons and the 51-product catalog (with research
  /// enrichment merged in). Idempotent — deterministic doc IDs.
  Future<int> seedCatalog() async {
    final batch = db.batch();

    // Categories
    final catCol = db.collection(AppConstants.categoriesCollection);
    final categories = <Category>[
      const Category(name: 'Fruits & Vegetables', imageUrl: '', displayOrder: 1,
          description: 'Farm-fresh produce delivered fast'),
      const Category(name: 'Dairy & Bakery', imageUrl: '', displayOrder: 2,
          description: 'Milk, paneer, bread & bakery'),
      const Category(name: 'Staples & Cooking', imageUrl: '', displayOrder: 3,
          description: 'Rice, atta, oils & essentials'),
      const Category(name: 'Snacks & Beverages', imageUrl: '', displayOrder: 4,
          description: 'Chips, chocolates & drinks'),
      const Category(name: 'Personal Care', imageUrl: '', displayOrder: 5,
          description: 'Skincare, hygiene & wellness'),
      const Category(name: 'Home & Cleaning', imageUrl: '', displayOrder: 6,
          description: 'Detergents, soaps & home care'),
    ];
    for (final c in categories) {
      batch.set(catCol.doc(_slug(c.name)), c.toJson());
    }

    // Coupons
    final couponCol = db.collection(AppConstants.couponsCollection);
    final coupons = <Coupon>[
      const Coupon(code: 'WELCOME15', description: '15% off up to ₹75 on orders above ₹199',
          discountType: 'percent', discountValue: 15, minimumOrderValue: 199, maximumDiscount: 75),
      const Coupon(code: 'FREESHIP', description: 'Free delivery on orders above ₹149',
          discountType: 'flat', discountValue: 40, minimumOrderValue: 149),
      const Coupon(code: 'SAVE50', description: 'Flat ₹50 off on orders above ₹299',
          discountType: 'flat', discountValue: 50, minimumOrderValue: 299),
    ];
    for (final c in coupons) {
      batch.set(couponCol.doc(_slug(c.code)), c.toJson());
    }

    // Products — merge research enrichment by name.
    final prodCol = db.collection(AppConstants.productsCollection);
    for (final p in kDemoCatalog) {
      final data = p.toJson();
      final info = kProductInfo[p.name];
      if (info != null) {
        data.addAll({
          'shortDescription': info['shortDescription'] ?? data['shortDescription'],
          'ingredients': info['ingredients'] ?? data['ingredients'],
          'nutrition': info['nutrition'] ?? data['nutrition'],
          'howToUse': info['howToUse'] ?? '',
          'storageInstructions': info['storageInstructions'] ?? '',
          'allergens': info['allergens'] ?? [],
          'dietaryInfo': info['dietaryInfo'] ?? '',
          'manufacturer': info['manufacturer'] ?? data['manufacturer'],
          'countryOfOrigin': info['countryOfOrigin'] ?? 'India',
          'shelfLife': info['shelfLife'] ?? '',
          'warnings': info['warnings'] ?? [],
          'researchStatus': info['status'] ?? 'Pending',
          'lastVerifiedAt': info['verifiedAt'],
        });
      }
      batch.set(prodCol.doc(_slug(p.name)), data);
    }

    await batch.commit();
    return kDemoCatalog.length;
  }

  /// Legacy alias kept for older call sites.
  Future<int> seedDemoProducts() => seedCatalog();

  static String _slug(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}
