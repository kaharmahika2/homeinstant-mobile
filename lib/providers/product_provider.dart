import 'dart:async';
import 'package:flutter/foundation.dart'
    show ChangeNotifier;
import '../models/category.dart';
import '../models/product.dart';
import '../services/firebase_service.dart';

/// Streams the product catalog + categories from Firestore.
/// Search/category filtering happens client-side (catalog is small).
class ProductProvider extends ChangeNotifier {
  List<Product> _products = [];
  List<Category> _categories = [];
  bool _loading = true;
  String? _error;
  String _search = '';
  StreamSubscription? _sub;
  StreamSubscription? _catSub;
  bool _autoSeeded = false;

  List<Product> get products => _products;
  List<Category> get categories => _categories;
  bool get loading => _loading;
  String? get error => _error;

  List<Product> get filtered {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products
        .where((p) =>
            p.name.toLowerCase().contains(q) ||
            p.brand.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q))
        .toList();
  }

  // ---- Home sections ----
  List<Product> get bestSellers =>
      _products.where((p) => p.isBestSeller).take(10).toList();
  List<Product> get trending =>
      _products.where((p) => p.isTrending).take(10).toList();
  List<Product> get dealsOfTheDay => _products
      .where((p) => p.discountPct >= 20)
      .toList()
    ..sort((a, b) => b.discountPct.compareTo(a.discountPct));
  List<Product> get under99 =>
      _products.where((p) => p.price < 99).take(10).toList();
  List<Product> get newArrivals => List.of(_products)
    ..sort((a, b) => (b.lastVerifiedAt ?? DateTime(0))
        .compareTo(a.lastVerifiedAt ?? DateTime(0)));
  List<Product> get frequentlyBought =>
      _products.where((p) => p.ratingCount > 100).take(10).toList();

  void start({required bool firebaseReady}) {
    _sub?.cancel();
    _catSub?.cancel();
    if (!firebaseReady) {
      _loading = false;
      _error = 'Firebase is not configured yet.';
      notifyListeners();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    _sub = FirebaseService.instance.productsStream().listen(
      (list) {
        _products = list;
        _loading = false;
        _error = null;
        notifyListeners();
        _maybeAutoSeed(list);
      },
      onError: (e) {
        _loading = false;
        _error = e.toString();
        notifyListeners();
      },
    );
    _catSub = FirebaseService.instance.categoriesStream().listen((list) {
      _categories = list;
      notifyListeners();
    });
  }

  void search(String query) {
    _search = query;
    notifyListeners();
  }

  /// First run with an empty catalog → seed categories + coupons +
  /// the 51-product demo catalog automatically.
  void _maybeAutoSeed(List<Product> list) {
    if (_autoSeeded || list.isNotEmpty) return;
    _autoSeeded = true;
    FirebaseService.instance.seedCatalog().then((_) {
      refresh();
    }).catchError((_) {
      _autoSeeded = false;
    });
  }

  /// Restart the Firestore listener (pull-to-refresh, seeding).
  void refresh() => start(firebaseReady: FirebaseService.instance.ready);

  @override
  void dispose() {
    _sub?.cancel();
    _catSub?.cancel();
    super.dispose();
  }
}
