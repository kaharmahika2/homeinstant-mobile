import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/firebase_service.dart';
import 'auth_provider.dart';

/// Wishlist: set of product IDs per user, streamed from Firestore.
class WishlistProvider extends ChangeNotifier {
  WishlistProvider(this.auth) {
    auth.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final AuthProvider auth;
  StreamSubscription? _sub;
  Set<String> _ids = {};

  Set<String> get ids => _ids;
  bool contains(String productId) => _ids.contains(productId);

  void _onAuthChanged() {
    _sub?.cancel();
    _ids = {};
    final uid = auth.user?.uid;
    if (uid == null) return;
    _sub = FirebaseService.instance.wishlistStream(uid).listen((list) {
      _ids = list.toSet();
      notifyListeners();
    }, onError: (e) {
      debugPrint('wishlistStream error: $e');
    });
  }

  Future<void> toggle(String productId) async {
    final uid = auth.user?.uid;
    if (uid == null) return;
    await FirebaseService.instance.toggleWishlist(uid, productId);
  }

  @override
  void dispose() {
    _sub?.cancel();
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
