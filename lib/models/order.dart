/// Order model — maps to the Firestore `orders` collection.
/// Status keys are snake_case (`placed`, `confirmed`, …); see
/// `AppConstants.orderStatusLabel` for display labels.
class OrderItem {
  final String productId;
  final String name;
  final String unit;
  final String image;
  final double price;
  final int quantity;

  const OrderItem({
    this.productId = '',
    required this.name,
    this.unit = '',
    this.image = '',
    required this.price,
    required this.quantity,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        productId: json['productId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        unit: json['unit']?.toString() ?? '',
        image: json['image']?.toString() ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'unit': unit,
        'image': image,
        'price': price,
        'quantity': quantity,
      };
}

/// One entry in the order's status history / audit trail.
class StatusEvent {
  final String status;
  final String byUid;
  final String byRole;
  final DateTime? at;

  const StatusEvent({
    required this.status,
    this.byUid = '',
    this.byRole = '',
    this.at,
  });

  factory StatusEvent.fromJson(Map<String, dynamic> j) => StatusEvent(
        status: j['status']?.toString() ?? '',
        byUid: j['byUid']?.toString() ?? j['by']?.toString() ?? '',
        byRole: j['byRole']?.toString() ?? '',
        at: Order._parseDate(j['at'] ?? j['createdAt']),
      );

  Map<String, dynamic> toJson() => {
        'status': status,
        'byUid': byUid,
        'byRole': byRole,
        'at': at?.toIso8601String(),
      };
}

class Order {
  final String id;
  final String userId; // customer uid (legacy field name kept)
  final String customerId; // same value, doc-schema name
  final String userName;
  final String userEmail;
  final String userPhone;
  final List<OrderItem> items;
  final double itemTotal;
  final double deliveryFee;
  final double platformFee;
  final double handlingFee;
  final double discount;
  final double total;
  final String couponCode;
  final String address;
  final String addressLabel;
  final String deliveryInstructions;
  final String paymentMethod; // COD / Mock UPI / Mock Card / Mock Wallet
  final String paymentStatus; // pending | paid | cod_pending
  final String status;
  final String storeManagerId;
  final String deliveryPartnerId;
  final String deliveryPartnerName;
  final List<StatusEvent> statusHistory;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Order({
    required this.id,
    this.userId = '',
    this.customerId = '',
    this.userName = '',
    this.userEmail = '',
    this.userPhone = '',
    this.items = const [],
    this.itemTotal = 0,
    this.deliveryFee = 0,
    this.platformFee = 0,
    this.handlingFee = 0,
    this.discount = 0,
    this.total = 0,
    this.couponCode = '',
    this.address = '',
    this.addressLabel = '',
    this.deliveryInstructions = '',
    this.paymentMethod = 'COD',
    this.paymentStatus = 'pending',
    this.status = 'placed',
    this.storeManagerId = '',
    this.deliveryPartnerId = '',
    this.deliveryPartnerName = '',
    this.statusHistory = const [],
    this.createdAt,
    this.updatedAt,
  });

  /// Normalizes legacy display-string statuses to snake_case keys.
  static String normalizeStatus(String? s) {
    switch (s) {
      case 'Order Placed':
        return 'placed';
      case 'Confirmed':
        return 'confirmed';
      case 'Packing':
        return 'packing';
      case 'Out for Delivery':
        return 'on_the_way';
      case 'Delivered':
        return 'delivered';
      case 'Cancelled':
        return 'cancelled';
      default:
        return (s == null || s.isEmpty) ? 'placed' : s;
    }
  }

  factory Order.fromJson(Map<String, dynamic> json, [String? docId]) {
    final uid = json['userId']?.toString() ?? json['customerId']?.toString() ?? '';
    return Order(
      id: docId ?? (json['id']?.toString() ?? ''),
      userId: uid,
      customerId: json['customerId']?.toString() ?? uid,
      userName: json['userName']?.toString() ?? '',
      userEmail: json['userEmail']?.toString() ?? '',
      userPhone: json['userPhone']?.toString() ?? '',
      items: (json['items'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(OrderItem.fromJson)
              .toList() ??
          const [],
      itemTotal: (json['itemTotal'] as num?)?.toDouble() ?? 0,
      deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ?? 0,
      platformFee: (json['platformFee'] as num?)?.toDouble() ?? 0,
      handlingFee: (json['handlingFee'] as num?)?.toDouble() ?? 0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      couponCode: json['couponCode']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      addressLabel: json['addressLabel']?.toString() ?? '',
      deliveryInstructions:
          json['deliveryInstructions']?.toString() ?? '',
      paymentMethod: json['paymentMethod']?.toString() ?? 'COD',
      paymentStatus: json['paymentStatus']?.toString() ??
          ((json['paymentMethod']?.toString() ?? '') == 'COD'
              ? 'cod_pending'
              : 'pending'),
      status: normalizeStatus(json['status']?.toString()),
      storeManagerId: json['storeManagerId']?.toString() ?? '',
      deliveryPartnerId: json['deliveryPartnerId']?.toString() ?? '',
      deliveryPartnerName:
          json['deliveryPartnerName']?.toString() ?? '',
      statusHistory: (json['statusHistory'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(StatusEvent.fromJson)
              .toList() ??
          const [],
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  static DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    if (v is String) return DateTime.tryParse(v);
    try {
      final dynamic ts = v;
      final d = ts.toDate();
      return d is DateTime ? d : null;
    } catch (_) {
      return null;
    }
  }

  /// Index into the 6-stage tracking list, or -1 if cancelled.
  int get statusIndex {
    if (status == 'cancelled') return -1;
    return orderStatusesIndex.indexOf(status);
  }

  static const orderStatusesIndex = [
    'placed',
    'confirmed',
    'packing',
    'ready_for_pickup',
    'on_the_way',
    'delivered',
  ];

  bool get isActive => status != 'cancelled' && status != 'delivered';

  /// Customer may cancel only before the order leaves the store.
  bool get canCancel => status == 'placed' || status == 'confirmed';

  /// Next status in the standard flow (null when terminal/cancelled).
  String? get nextStatus {
    const stages = orderStatusesIndex;
    final i = stages.indexOf(status);
    return i >= 0 && i < stages.length - 1 ? stages[i + 1] : null;
  }

  /// Store-manager actionable next step (stops at handover → on_the_way
  /// requires a delivery partner assignment).
  String? get storeNextStatus {
    switch (status) {
      case 'placed':
        return 'confirmed';
      case 'confirmed':
        return 'packing';
      case 'packing':
        return 'ready_for_pickup';
      case 'ready_for_pickup':
        return deliveryPartnerId.isEmpty ? null : 'on_the_way';
      default:
        return null;
    }
  }

  bool get needsPartner => status == 'ready_for_pickup' && deliveryPartnerId.isEmpty;
}
