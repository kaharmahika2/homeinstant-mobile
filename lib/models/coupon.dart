/// Coupon — Firestore `coupons` collection.
class Coupon {
  final String id;
  final String code;
  final String description;
  final String discountType; // 'percent' | 'flat'
  final double discountValue;
  final double minimumOrderValue;
  final double maximumDiscount; // cap for percent coupons
  final bool isActive;

  const Coupon({
    this.id = '',
    required this.code,
    this.description = '',
    this.discountType = 'percent',
    this.discountValue = 0,
    this.minimumOrderValue = 0,
    this.maximumDiscount = 0,
    this.isActive = true,
  });

  factory Coupon.fromJson(Map<String, dynamic> j, [String? docId]) => Coupon(
        id: docId ?? (j['id']?.toString() ?? ''),
        code: j['code']?.toString().toUpperCase() ?? '',
        description: j['description']?.toString() ?? '',
        discountType: j['discountType']?.toString() ?? 'percent',
        discountValue: (j['discountValue'] as num?)?.toDouble() ?? 0,
        minimumOrderValue:
            (j['minimumOrderValue'] as num?)?.toDouble() ?? 0,
        maximumDiscount: (j['maximumDiscount'] as num?)?.toDouble() ?? 0,
        isActive: j['isActive'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'description': description,
        'discountType': discountType,
        'discountValue': discountValue,
        'minimumOrderValue': minimumOrderValue,
        'maximumDiscount': maximumDiscount,
        'isActive': isActive,
      };

  /// Discount amount for a given item subtotal (after delivery logic).
  double discountFor(double itemTotal) {
    if (!isActive || itemTotal < minimumOrderValue) return 0;
    if (discountType == 'flat') {
      return discountValue.clamp(0.0, itemTotal);
    }
    final raw = itemTotal * discountValue / 100;
    final capped = maximumDiscount > 0
        ? raw.clamp(0.0, maximumDiscount)
        : raw;
    return capped.clamp(0.0, itemTotal);
  }

  String? validate(double itemTotal) {
    if (!isActive) return 'This coupon is no longer active';
    if (itemTotal < minimumOrderValue) {
      return 'Add ₹${minimumOrderValue.toStringAsFixed(0)} more to use $code';
    }
    return null;
  }
}
