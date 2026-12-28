import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeinstant/models/product.dart';
import 'package:homeinstant/models/coupon.dart';
import 'package:homeinstant/providers/auth_provider.dart';
import 'package:homeinstant/providers/cart_provider.dart';
import 'package:homeinstant/core/constants/app_constants.dart';

Product _product({
  String id = 'p1',
  double price = 100,
  double mrp = 0,
  int stock = 50,
}) =>
    Product(
      id: id,
      name: 'Test Item $id',
      category: 'Staples & Cooking',
      price: price,
      mrp: mrp,
      stock: stock,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Install the in-memory prefs mock ONCE. Calling setMockInitialValues per
  // test would reset the SharedPreferences singleton while StorageService
  // keeps its cached instance — writes would land in a stale store.
  SharedPreferences.setMockInitialValues({});

  late AuthProvider auth;
  late CartProvider cart;

  setUp(() async {
    // The prefs instance is cached across tests — clear persisted cart
    // state so each test starts empty.
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    auth = AuthProvider();
    cart = CartProvider(auth);
    // Wait for the async prefs load inside CartProvider.
    for (var i = 0; i < 100 && !cart.loaded; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });

  tearDown(() async {
    // Flush any in-flight cart writes, then wipe persisted state so the
    // next test's CartProvider._load starts empty.
    await cart.idle;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    cart.dispose();
    auth.dispose();
  });

  group('CartProvider mutations', () {
    test('addToCart creates a line with qty 1', () {
      cart.addToCart(_product());
      expect(cart.items.length, 1);
      expect(cart.items.first.quantity, 1);
      expect(cart.itemCount, 1);
    });

    test('addToCart same product increments quantity', () {
      final p = _product();
      cart.addToCart(p);
      cart.addToCart(p);
      cart.addToCart(p);
      expect(cart.items.length, 1);
      expect(cart.items.first.quantity, 3);
      expect(cart.itemCount, 3);
    });

    test('addToCart never exceeds stock', () {
      final p = _product(stock: 2);
      cart.addToCart(p);
      cart.addToCart(p);
      cart.addToCart(p); // should be rejected
      expect(cart.items.first.quantity, 2);
    });

    test('different products create separate lines', () {
      cart.addToCart(_product(id: 'a'));
      cart.addToCart(_product(id: 'b', price: 50));
      expect(cart.items.length, 2);
    });

    test('decrementItem removes line at zero', () {
      final p = _product();
      cart.addToCart(p);
      cart.decrementItem(p.id);
      expect(cart.items, isEmpty);
    });

    test('removeItem and clearCart empty the cart', () {
      final p = _product();
      cart.addToCart(p);
      cart.removeItem(p.id);
      expect(cart.items, isEmpty);
      cart.addToCart(p);
      cart.clearCart();
      expect(cart.items, isEmpty);
    });

    test('getItemQty sums across lines', () {
      final p = _product();
      cart.addToCart(p);
      cart.addToCart(p);
      expect(cart.getItemQty(p.id), 2);
      expect(cart.getItemQty('nope'), 0);
    });
  });

  group('CartProvider bill math', () {
    test('itemTotal sums price * qty', () {
      cart.addToCart(_product(id: 'a', price: 100));
      cart.addToCart(_product(id: 'a', price: 100));
      cart.addToCart(_product(id: 'b', price: 50));
      expect(cart.itemTotal, 250);
    });

    test('delivery fee is ₹40 below free-delivery threshold', () {
      cart.addToCart(_product(price: 100));
      expect(cart.itemTotal, 100);
      expect(cart.deliveryFee,
          AppConstants.deliveryFeeBelowThreshold);
      // 100 + 40 delivery + 2 platform + 5 handling
      expect(cart.grandTotal, 147);
    });

    test('delivery is FREE at/above ₹199', () {
      cart.addToCart(_product(price: 250));
      expect(cart.deliveryFee, 0);
      // 250 + 0 delivery + 2 platform + 5 handling
      expect(cart.grandTotal, 257);
    });

    test('coupon discount reduces grand total', () {
      cart.addToCart(_product(price: 300));
      final err = cart.applyCoupon(Coupon(
        code: 'TEST50',
        discountType: 'flat',
        discountValue: 50,
        minimumOrderValue: 199,
      ));
      expect(err, isNull);
      expect(cart.couponDiscount, 50);
      expect(cart.grandTotal, 300 + 2 + 5 - 50);
    });

    test('freeDeliveryGap reports amount needed', () {
      cart.addToCart(_product(price: 150));
      expect(cart.freeDeliveryGap,
          AppConstants.freeDeliveryThreshold - 150);
      cart.addToCart(_product(id: 'b', price: 100));
      expect(cart.freeDeliveryGap, 0);
    });

    test('totalSavings = MRP - selling price', () {
      cart.addToCart(_product(price: 80, mrp: 100));
      expect(cart.totalSavings, 20);
      expect(cart.mrpTotal, 100);
    });

    test('orderItems maps cart lines for Firestore', () {
      final p = _product(id: 'p9', price: 120);
      cart.addToCart(p);
      cart.addToCart(p);
      final items = cart.orderItems();
      expect(items.length, 1);
      expect(items.first.productId, 'p9');
      expect(items.first.quantity, 2);
      expect(items.first.price, 120);
    });

    test('empty cart has zero totals and no delivery fee', () {
      expect(cart.itemTotal, 0);
      expect(cart.deliveryFee, 0);
      expect(cart.grandTotal, 0);
      expect(cart.itemCount, 0);
    });
  });
}
