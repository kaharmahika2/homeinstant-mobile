import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../models/product.dart';
import 'product_editor_sheet.dart';

/// Read-only product info sheet shown when staff tap a product.
/// Offers an "Edit" button that opens the full [ProductEditorSheet].
class ProductInfoView extends StatelessWidget {
  final Product product;
  const ProductInfoView({super.key, required this.product});

  static Future<void> show(BuildContext context, Product p) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProductInfoView(product: p),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final saved = await ProductEditorSheet.show(context, product: product);
    if (saved == true && context.mounted) {
      Navigator.pop(context); // close info sheet → list refreshes via stream
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = product;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (p.image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: p.image,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) =>
                    const Icon(Icons.image, size: 48),
              ),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  Text('${p.brand} • ${p.category} • ${p.unit}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).hintColor)),
                ],
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('₹${p.price.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              if (p.mrp > p.price)
                Text('MRP ₹${p.mrp.toStringAsFixed(0)}',
                    style: const TextStyle(
                        fontSize: 12,
                        decoration: TextDecoration.lineThrough,
                        color: Colors.grey)),
            ]),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            _badge('Stock: ${p.stock}',
                p.stock <= 5 ? Colors.red : const Color(0xFF15803D)),
            if (p.isAvailable)
              _badge('Available', const Color(0xFF15803D))
            else
              _badge('Unavailable', Colors.grey),
            if (p.isFeatured) _badge('Featured', Colors.blue),
            if (p.isTrending) _badge('Trending', Colors.orange),
            if (p.isBestSeller) _badge('Best seller', Colors.purple),
          ]),
          const SizedBox(height: 14),

          if (p.highlights.isNotEmpty)
            _block('Why shop this',
                p.highlights.map((h) => '• $h').join('\n')),
          if (p.ingredients.isNotEmpty)
            _block('Ingredients', p.ingredients.join(', ')),
          if (p.nutrition.isNotEmpty)
            _block(
                'Nutrition (per 100 g)',
                p.nutrition
                    .map((n) =>
                        '${n.nutrient}: ${n.value} ${n.unit}'.trim())
                    .join('\n')),
          if (p.howToUse.isNotEmpty)
            _block('How to use', p.howToUse),
          if (p.storageInstructions.isNotEmpty)
            _block('Storage', p.storageInstructions),
          if (p.description.isNotEmpty)
            _block('Product info', p.description),
          _block('Details', [
            if (p.manufacturer.isNotEmpty)
              'Manufacturer: ${p.manufacturer}',
            if (p.countryOfOrigin.isNotEmpty)
              'Origin: ${p.countryOfOrigin}',
            if (p.shelfLife.isNotEmpty) 'Shelf life: ${p.shelfLife}',
            if (p.dietaryInfo.isNotEmpty)
              'Dietary: ${p.dietaryInfo}',
            if (p.allergens.isNotEmpty)
              'Allergens: ${p.allergens.join(', ')}',
            if (p.warnings.isNotEmpty)
              'Warnings: ${p.warnings.join(' • ')}',
          ].join('\n')),
          if (p.disclaimer.isNotEmpty)
            _block('Disclaimer', p.disclaimer),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit this product'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: color)),
      );

  Widget _block(String title, String body) {
    if (body.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 3),
          Text(body,
              style: const TextStyle(
                  fontSize: 12.5, height: 1.45)),
        ],
      ),
    );
  }
}
