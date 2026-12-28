import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../services/firebase_service.dart';

class AuthProvider extends ChangeNotifier {
  fb.User? _user;
  AppUser? _profile;
  bool _loading = false;
  String? _error;
  bool _initialized = false;
  StreamSubscription? _profileSub;

  fb.User? get user => _user;
  AppUser? get profile => _profile;
  bool get isLoggedIn => _user != null;
  bool get isAdmin => _profile?.isAdmin ?? false;
  bool get isStoreManager => _profile?.isStoreManager ?? false;
  bool get isDeliveryPartner => _profile?.isDeliveryPartner ?? false;
  bool get isCustomer => _profile?.isCustomer ?? false;
  bool get isStaff => _profile?.isStaff ?? false;
  bool get isSuspended => _profile != null && !_profile!.isActive;
  bool get emailVerified => _user?.emailVerified ?? false;
  bool get loading => _loading;
  String? get error => _error;
  bool get initialized => _initialized;

  /// Wire Firebase auth state stream. If Firebase isn't configured yet,
  /// attach once init succeeds (readyNotifier fires).
  void init() {
    void attach() {
      FirebaseService.instance.authStateChanges().listen((u) {
        _user = u;
        _initialized = true;
        _watchProfile(u?.uid);
        notifyListeners();
      });
    }

    if (FirebaseService.instance.ready) {
      attach();
    } else {
      void onReady() {
        if (!FirebaseService.instance.ready) return;
        FirebaseService.instance.readyNotifier.removeListener(onReady);
        attach();
      }
      FirebaseService.instance.readyNotifier.addListener(onReady);
    }
  }

  void _watchProfile(String? uid) {
    _profileSub?.cancel();
    _profile = null;
    if (uid == null) return;
    _profileSub = FirebaseService.instance.userStream(uid).listen((p) {
      _profile = p;
      notifyListeners();
    });
  }

  Future<bool> _run(Future<void> Function() action,
      {String? successError}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      _loading = false;
      notifyListeners();
      return true;
    } on fb.FirebaseAuthException catch (e) {
      _error = switch (e.code) {
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Invalid email or password',
        'user-disabled' => 'This account has been disabled',
        'too-many-requests' => 'Too many attempts. Try again later',
        'email-already-in-use' =>
          'An account with this email already exists',
        'weak-password' => 'Password must be at least 6 characters',
        'invalid-email' => 'Enter a valid email address',
        'network-request-failed' => 'No internet connection',
        _ => e.message ?? successError ?? 'Something went wrong',
      };
    } catch (_) {
      _error = 'Something went wrong. Please try again.';
    }
    _loading = false;
    notifyListeners();
    return false;
  }

  Future<bool> login(String email, String password) => _run(
      () => FirebaseService.instance.login(email, password),
      successError: 'Login failed');

  Future<bool> register(String name, String email, String password) => _run(
      () => FirebaseService.instance.register(name, email, password),
      successError: 'Registration failed');

  Future<bool> loginWithGoogle() =>
      _run(() => FirebaseService.instance.loginWithGoogle(),
          successError: 'Google sign-in failed');

  Future<bool> sendPasswordReset(String email) => _run(
      () => FirebaseService.instance.sendPasswordReset(email),
      successError: 'Could not send reset email');

  Future<bool> sendEmailVerification() => _run(
      () => FirebaseService.instance.sendEmailVerification(),
      successError: 'Could not send verification email');

  Future<void> reloadUser() async {
    await FirebaseService.instance.reloadUser();
    await _user?.reload();
    notifyListeners();
  }

  Future<void> updateProfile(
          {String? fullName, String? phone, String? profileImage}) =>
      FirebaseService.instance
          .updateProfile(_user!.uid,
              fullName: fullName, phone: phone, profileImage: profileImage)
          .then((_) => notifyListeners());

  Future<void> logout() async {
    await FirebaseService.instance.logout();
    notifyListeners();
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }
}
