/// Category — Firestore `categories` collection.
class Category {
  final String id;
  final String name;
  final String imageUrl;
  final String description;
  final bool isActive;
  final int displayOrder;

  const Category({
    this.id = '',
    required this.name,
    this.imageUrl = '',
    this.description = '',
    this.isActive = true,
    this.displayOrder = 0,
  });

  factory Category.fromJson(Map<String, dynamic> j, [String? docId]) =>
      Category(
        id: docId ?? (j['id']?.toString() ?? ''),
        name: j['name']?.toString() ?? '',
        imageUrl: j['imageUrl']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        isActive: j['isActive'] as bool? ?? true,
        displayOrder: (j['displayOrder'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'imageUrl': imageUrl,
        'description': description,
        'isActive': isActive,
        'displayOrder': displayOrder,
      };
}
