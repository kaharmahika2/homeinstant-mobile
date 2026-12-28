import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/firebase_service.dart';
import 'auth_provider.dart';

/// In-app notifications for the signed-in user.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider(this.auth) {
    auth.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final AuthProvider auth;
  StreamSubscription? _sub;
  List<Map<String, dynamic>> _items = [];

  List<Map<String, dynamic>> get items => _items;
  int get unreadCount => _items.where((n) => n['read'] != true).length;

  void _onAuthChanged() {
    _sub?.cancel();
    _items = [];
    final uid = auth.user?.uid;
    if (uid == null) return;
    _sub = FirebaseService.instance.notificationsStream(uid).listen((list) {
      _items = list;
      notifyListeners();
    }, onError: (e) {
      debugPrint('notificationsStream error: $e');
    });
  }

  Future<void> markRead(String id) =>
      FirebaseService.instance.markNotificationRead(id);

  @override
  void dispose() {
    _sub?.cancel();
    auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
