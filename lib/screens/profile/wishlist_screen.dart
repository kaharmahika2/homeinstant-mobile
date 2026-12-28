import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/async_states.dart';
import '../../widgets/product_card.dart';
import '../storefront/product_detail_screen.dart';

/// Wishlist: products saved by the user (Firestore `wishlists/{uid}`).
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wishlist = context.watch<WishlistProvider>();
    final products = context.watch<ProductProvider>();

    final saved = products.products
        .where((p) => wishlist.contains(p.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist')),
      body: wishlist.ids.isEmpty
          ? const EmptyView(
              icon: Icons.favorite_border,
              message: 'Nothing saved yet',
              actionLabel: 'Browse products',
            )
          : products.loading
              ? const LoadingView(message: 'Loading...')
              : saved.isEmpty
                  ? const EmptyView(
                      icon: Icons.favorite_border,
                      message: 'Saved items are no longer available')
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.58,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: saved.length,
                      itemBuilder: (_, i) => ProductCard(
                        product: saved[i],
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailScreen(product: saved[i])),
                        ),
                      ),
                    ),
    );
  }
}
