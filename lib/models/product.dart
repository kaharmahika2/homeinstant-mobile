/// Product model — maps to the Firestore `products` collection.
///
/// Supports the rich quick-commerce schema: variants, offers,
/// ingredients, nutrition, usage/storage info and discovery flags.
class ProductVariant {
  final String id;
  final String label; // e.g. "500 ml", "1 kg", "6 pc"
  final double price;
  final double mrp;
  final int stock;

  const ProductVariant({
    this.id = '',
    required this.label,
    required this.price,
    this.mrp = 0,
    this.stock = 0,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> j) => ProductVariant(
        id: j['id']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        mrp: (j['mrp'] as num?)?.toDouble() ?? 0,
        stock: (j['stock'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'price': price,
        'mrp': mrp,
        'stock': stock,
      };
}

/// A single nutrition row: nutrient -> {value, unit, per}
class NutritionEntry {
  final String nutrient;
  final String value;
  final String unit;
  final String per; // e.g. "per 100 g"

  const NutritionEntry({
    required this.nutrient,
    required this.value,
    this.unit = '',
    this.per = 'per 100 g',
  });

  factory NutritionEntry.fromJson(Map<String, dynamic> j) => NutritionEntry(
        nutrient: j['nutrient']?.toString() ?? '',
        value: j['value']?.toString() ?? '',
        unit: j['unit']?.toString() ?? '',
        per: j['per']?.toString() ?? 'per 100 g',
      );

  Map<String, dynamic> toJson() => {
        'nutrient': nutrient,
        'value': value,
        'unit': unit,
        'per': per,
      };
}

class Product {
  final String id;
  final String name;
  final String brand;
  final String unit;
  final String category;
  final String subcategory;
  final String shortDescription;
  final String description;
  final double price;
  final double mrp;
  final int stock;
  final String image;
  final List<String> imageUrls;
  final double rating;
  final int ratingCount;
  final String boughtCount;
  final List<String> offerTitles;
  final List<ProductVariant> variants;
  final List<String> highlights;
  final List<String> ingredients;
  final List<NutritionEntry> nutrition;
  final String howToUse;
  final String storageInstructions;
  final List<String> allergens;
  final String dietaryInfo;
  final String manufacturer;
  final String countryOfOrigin;
  final String shelfLife;
  final List<String> warnings;
  final String disclaimer;
  final int deliveryMins;
  final bool isAvailable;
  final bool isFeatured;
  final bool isTrending;
  final bool isBestSeller;
  final DateTime? lastVerifiedAt;

  const Product({
    required this.id,
    required this.name,
    this.brand = 'HomeInstant Fresh',
    this.unit = '1 pc',
    required this.category,
    this.subcategory = '',
    this.shortDescription = '',
    this.description = '',
    required this.price,
    this.mrp = 0,
    this.stock = 0,
    this.image = '',
    this.imageUrls = const [],
    this.rating = 4.5,
    this.ratingCount = 0,
    this.boughtCount = '',
    this.offerTitles = const [],
    this.variants = const [],
    this.highlights = const [],
    this.ingredients = const [],
    this.nutrition = const [],
    this.howToUse = '',
    this.storageInstructions = '',
    this.allergens = const [],
    this.dietaryInfo = '',
    this.manufacturer = '',
    this.countryOfOrigin = '',
    this.shelfLife = '',
    this.warnings = const [],
    this.disclaimer = '',
    this.deliveryMins = 10,
    this.isAvailable = true,
    this.isFeatured = false,
    this.isTrending = false,
    this.isBestSeller = false,
    this.lastVerifiedAt,
  });

  factory Product.fromJson(Map<String, dynamic> json, [String? docId]) {
    List<T> parseList<T>(
        dynamic raw, T Function(Map<String, dynamic>) f) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => f(Map<String, dynamic>.from(e)))
          .toList();
    }

    return Product(
      id: docId ?? (json['id']?.toString() ?? ''),
      name: json['name']?.toString() ?? '',
      brand: json['brand']?.toString() ?? 'HomeInstant Fresh',
      unit: json['unit']?.toString() ?? '1 pc',
      category: json['category']?.toString() ?? '',
      subcategory: json['subcategory']?.toString() ?? '',
      shortDescription: json['shortDescription']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ??
          (json['sellingPrice'] as num?)?.toDouble() ??
          0,
      mrp: (json['mrp'] as num?)?.toDouble() ?? 0,
      stock: (json['stock'] as num?)?.toInt() ??
          (json['stockQuantity'] as num?)?.toInt() ??
          0,
      image: json['image']?.toString() ?? '',
      imageUrls: (json['imageUrls'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ??
          (json['numReviews'] as num?)?.toInt() ??
          0,
      boughtCount: json['boughtCount']?.toString() ?? '',
      offerTitles: (json['offerTitles'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      variants: parseList(json['variants'], ProductVariant.fromJson),
      highlights: (json['highlights'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      ingredients: (json['ingredients'] as List?)
              ?.whereType<String>()
              .toList() ??
          (json['ingredients'] is String
              ? [json['ingredients'] as String]
              : const []),
      nutrition:
          parseList(json['nutrition'], NutritionEntry.fromJson),
      howToUse: json['howToUse']?.toString() ?? '',
      storageInstructions: json['storageInstructions']?.toString() ?? '',
      allergens: (json['allergens'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      dietaryInfo: json['dietaryInfo']?.toString() ?? '',
      manufacturer: json['manufacturer']?.toString() ?? '',
      countryOfOrigin: json['countryOfOrigin']?.toString() ?? '',
      shelfLife: json['shelfLife']?.toString() ?? '',
      warnings: (json['warnings'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      disclaimer: json['disclaimer']?.toString() ?? '',
      deliveryMins:
          (json['deliveryMins'] as num?)?.toInt() ?? 10,
      isAvailable: json['isAvailable'] as bool? ??
          (json['stock'] as num? ?? 1) > 0,
      isFeatured: json['isFeatured'] as bool? ?? false,
      isTrending: json['isTrending'] as bool? ?? false,
      isBestSeller: json['isBestSeller'] as bool? ?? false,
      lastVerifiedAt: _parseTs(json['lastVerifiedAt']),
    );
  }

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

  /// Firestore write payload (used by the seed/migration).
  Map<String, dynamic> toJson() => {
        'name': name,
        'brand': brand,
        'unit': unit,
        'category': category,
        'subcategory': subcategory,
        'shortDescription': shortDescription,
        'description': description,
        'price': price,
        'mrp': mrp,
        'stock': stock,
        'image': image,
        'imageUrls': imageUrls,
        'rating': rating,
        'ratingCount': ratingCount,
        'boughtCount': boughtCount,
        'offerTitles': offerTitles,
        'variants': variants.map((v) => v.toJson()).toList(),
        'highlights': highlights,
        'ingredients': ingredients,
        'nutrition': nutrition.map((n) => n.toJson()).toList(),
        'howToUse': howToUse,
        'storageInstructions': storageInstructions,
        'allergens': allergens,
        'dietaryInfo': dietaryInfo,
        'manufacturer': manufacturer,
        'countryOfOrigin': countryOfOrigin,
        'shelfLife': shelfLife,
        'warnings': warnings,
        'disclaimer': disclaimer,
        'deliveryMins': deliveryMins,
        'isAvailable': isAvailable,
        'isFeatured': isFeatured,
        'isTrending': isTrending,
        'isBestSeller': isBestSeller,
      };

  /// Cart snapshot payload (keeps the fields the cart UI needs).
  Map<String, dynamic> toCartJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'unit': unit,
        'category': category,
        'price': price,
        'mrp': mrp,
        'stock': stock,
        'image': image,
        'rating': rating,
      };

  double get discountPct =>
      mrp > price ? ((mrp - price) / mrp * 100).roundToDouble() : 0;

  double get discountAmount => (mrp - price).clamp(0.0, double.infinity);

  bool get hasDetailInfo =>
      ingredients.isNotEmpty ||
      nutrition.isNotEmpty ||
      howToUse.isNotEmpty ||
      storageInstructions.isNotEmpty ||
      allergens.isNotEmpty;
}
