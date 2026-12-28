/// App user profile — Firestore `users/{uid}` document.
/// `role` is server-controlled; admins manage it via the admin panel.
/// Legacy `user` role is treated as `customer`.
class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String profileImage;
  final String role; // 'customer' | 'admin' | 'store_manager' | 'delivery_partner'
  final bool isActive;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.profileImage = '',
    this.role = 'customer',
    this.isActive = true,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  bool get isStoreManager => role == 'store_manager';
  bool get isDeliveryPartner => role == 'delivery_partner';
  bool get isCustomer => role == 'customer' || role == 'user';
  bool get isStaff => isAdmin || isStoreManager || isDeliveryPartner;

  /// Normalizes legacy role values ('user' → 'customer').
  static String normalizeRole(String? r) {
    final v = (r ?? 'customer').trim();
    return v == 'user' ? 'customer' : v;
  }

  factory AppUser.fromJson(Map<String, dynamic> j, String uid) => AppUser(
        uid: uid,
        fullName: j['fullName']?.toString() ??
            j['name']?.toString() ??
            '',
        email: j['email']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        profileImage: j['profileImage']?.toString() ?? '',
        role: normalizeRole(j['role']?.toString()),
        isActive: j['isActive'] is bool ? j['isActive'] as bool : true,
        createdAt: _parseTs(j['createdAt']),
      );

  static DateTime? _parseTs(dynamic v) {
    if (v == null) return null;
    if (v is String) return DateTime.tryParse(v);
    try {
      final d = v.toDate();
      return d is DateTime ? d : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'profileImage': profileImage,
        'role': role,
        'isActive': isActive,
      };
}
