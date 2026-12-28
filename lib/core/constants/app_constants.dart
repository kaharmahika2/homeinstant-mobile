import 'package:material_ui/material_ui.dart';

/// Brand palette — clean e-commerce look, emerald accent.
class AppColors {
  AppColors._();

  // Light mode
  static const lightBackground = Color(0xFFF8FAFC);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightPrimaryText = Color(0xFF0F172A);
  static const lightMutedText = Color(0xFF64748B);

  // Dark mode (sleek dark slate)
  static const darkBackground = Color(0xFF0B1220);
  static const darkCard = Color(0xFF111A2E);
  static const darkBorder = Color(0xFF1E293B);
  static const darkPrimaryText = Color(0xFFF1F5F9);
  static const darkMutedText = Color(0xFF94A3B8);

  // Brand accent (emerald green)
  static const brand = Color(0xFF15803D);
  static const brandLight = Color(0xFF22C55E);
  static const brandSoft = Color(0xFFDCFCE7);

  static const amber = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);
}

class AppConstants {
  AppConstants._();

  static const String appName = 'HomeInstant';

  /// Categories used across the storefront and Firestore seed data.
  static const List<String> categories = [
    'All',
    'Fruits & Vegetables',
    'Dairy & Bakery',
    'Snacks & Beverages',
    'Staples & Cooking',
    'Home & Cleaning',
    'Personal Care',
  ];

  static const double freeDeliveryThreshold = 199;
  static const double deliveryFeeBelowThreshold = 40;

  /// Firestore collections.
  static const String usersCollection = 'users';
  static const String productsCollection = 'products';
  static const String categoriesCollection = 'categories';
  static const String ordersCollection = 'orders';
  static const String addressesCollection = 'addresses';
  static const String couponsCollection = 'coupons';
  static const String notificationsCollection = 'notifications';
  static const String cartsCollection = 'carts';
  static const String wishlistCollection = 'wishlists';
  static const String reviewsCollection = 'reviews';
  static const String auditLogsCollection = 'auditLogs';

  /// RBAC roles — stored on `users/{uid}.role` (mirrored to Firebase
  /// Custom Claims when Cloud Functions are deployed).
  static const String roleCustomer = 'customer';
  static const String roleAdmin = 'admin';
  static const String roleStoreManager = 'store_manager';
  static const String roleDeliveryPartner = 'delivery_partner';
  static const List<String> roles = [
    roleCustomer,
    roleAdmin,
    roleStoreManager,
    roleDeliveryPartner,
  ];

  /// Order lifecycle (snake_case keys; labels via [AppConstants.orderStatusLabel]).
  /// placed → confirmed → packing → ready_for_pickup → on_the_way → delivered
  static const List<String> orderStatuses = [
    'placed',
    'confirmed',
    'packing',
    'ready_for_pickup',
    'on_the_way',
    'delivered',
  ];
  static const String cancelledStatus = 'cancelled';

  /// Human-readable labels for order statuses (incl. legacy values).
  static String orderStatusLabel(String s) => switch (s) {
        'placed' => 'Order Placed',
        'confirmed' => 'Confirmed',
        'packing' => 'Packing',
        'ready_for_pickup' => 'Ready for Pickup',
        'on_the_way' => 'Out for Delivery',
        'delivered' => 'Delivered',
        'cancelled' || 'Cancelled' => 'Cancelled',
        'Order Placed' => 'Order Placed',
        'Out for Delivery' => 'Out for Delivery',
        _ => s,
      };

  /// Billing constants.
  static const double platformFee = 2;
  static const double handlingFee = 5;
}

Color statusColor(String status) {
  switch (status) {
    case 'placed':
    case 'Order Placed':
      return AppColors.brand;
    case 'confirmed':
    case 'Confirmed':
      return AppColors.amber;
    case 'packing':
    case 'Packing':
      return const Color(0xFF7C3AED);
    case 'ready_for_pickup':
      return const Color(0xFF0891B2);
    case 'on_the_way':
    case 'Out for Delivery':
      return const Color(0xFF2563EB);
    case 'delivered':
    case 'Delivered':
      return const Color(0xFF16A34A);
    case 'cancelled':
    case 'Cancelled':
      return AppColors.danger;
    default:
      return AppColors.lightMutedText;
  }
}
