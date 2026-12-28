import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/address.dart';
import '../services/firebase_service.dart';
import 'auth_provider.dart';

/// Saved delivery addresses per user.
class AddressProvider extends ChangeNotifier {
  AddressProvider(this.auth) {
    auth.addListener(_onAuthChanged);
    _onAuthChanged(); // subscribe immediately if already logged in
  }

  final AuthProvider auth;
  StreamSubscription? _sub;
  List<Address> _addresses = [];
  bool _loading = true;

  List<Address> get addresses => _addresses;
  bool get loading => _loading;
  Address? get defaultAddress =>
      _addresses.where((a) => a.isDefault).firstOrNull ??
      (_addresses.isNotEmpty ? _addresses.first : null);

  void _onAuthChanged() {
    _sub?.cancel();
    _addresses = [];
    final uid = auth.user?.uid;
    if (uid == null) {
      _loading = false;
      notifyListeners();
      return;
    }
    _loading = true;
    _sub = FirebaseService.instance.addressesStream(uid).listen((list) {
      _addresses = list;
      _loading = false;
      notifyListeners();
    }, onError: (e) {
      debugPrint('addressesStream error: $e');
      _loading = false;
      notifyListeners();
    });
  }

  Future<void> save(Address a) =>
      FirebaseService.instance.saveAddress(auth.user!.uid, a);

  Future<void> remove(String id) =>
      FirebaseService.instance.deleteAddress(id);

  @override
  void dispose() {
    _sub?.cancel();
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
