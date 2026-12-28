import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/coupon.dart';
import '../services/firebase_service.dart';

/// Active coupons from Firestore.
class CouponProvider extends ChangeNotifier {
  StreamSubscription? _sub;
  List<Coupon> _coupons = [];
  bool _started = false;

  List<Coupon> get coupons => _coupons;

  void start() {
    if (_started || !FirebaseService.instance.ready) return;
    _started = true;
    _sub = FirebaseService.instance.couponsStream().listen((list) {
      _coupons = list;
      notifyListeners();
    });
  }

  Future<Coupon?> validateCode(String code) =>
      FirebaseService.instance.couponByCode(code);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
