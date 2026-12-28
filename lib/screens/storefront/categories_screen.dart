import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/category.dart';
import '../../models/product.dart';
import '../../providers/product_provider.dart';
import '../../widgets/async_states.dart';
import 'catalog_screen.dart';
import 'product_detail_screen.dart';

/// Categories tab: category grid + popular products below.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  IconData _iconFor(String name) => switch (name) {
        'Fruits & Vegetables' => Icons.eco_outlined,
        'Dairy & Bakery' => Icons.egg_outlined,
        'Staples & Cooking' => Icons.rice_bowl_outlined,
        'Snacks & Beverages' => Icons.local_cafe_outlined,
        'Personal Care' => Icons.spa_outlined,
        'Home & Cleaning' => Icons.cleaning_services_outlined,
        _ => Icons.category_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: provider.loading && provider.categories.isEmpty
          ? const LoadingView(message: 'Loading categories...')
          : RefreshIndicator(
              onRefresh: () async => provider.refresh(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.5,
                    children: [
                      for (final c in provider.categories)
                        _CategoryCard(
                          category: c,
                          icon: _iconFor(c.name),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => CatalogScreen(
                                    categoryName: c.name, title: c.name)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('Popular right now',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.58,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount:
                        provider.frequentlyBought.take(8).length,
                    itemBuilder: (_, i) {
                      final p = provider.frequentlyBought[i];
                      return _MiniProductCard(
                        product: p,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailScreen(product: p)),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final Category category;
  final IconData icon;
  final VoidCallback onTap;
  const _CategoryCard(
      {required this.category, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.brand, size: 24),
              ),
              const Spacer(),
              Text(category.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  const _MiniProductCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: product.image.isNotEmpty
                  ? Image.network(product.image,
                      fit: BoxFit.cover, width: double.infinity,
                      errorBuilder: (_, _, _) => _ph(context))
                  : _ph(context),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  Text('₹${product.price.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ph(BuildContext context) => Container(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
        child: Icon(Icons.shopping_basket_outlined,
            color: Theme.of(context).hintColor),
      );
}
