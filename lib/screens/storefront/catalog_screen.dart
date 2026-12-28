import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/product.dart';
import '../../providers/product_provider.dart';
import '../../widgets/async_states.dart';
import '../../widgets/product_card.dart';
import 'product_detail_screen.dart';

enum _Sort { relevance, priceLow, priceHigh, discount, rating }

/// Catalog screen: products in a category (or search results) with
/// sort + simple filters, 2-column grid.
class CatalogScreen extends StatefulWidget {
  final String categoryName;
  final String title;
  final String? initialQuery;
  const CatalogScreen({
    super.key,
    required this.categoryName,
    required this.title,
    this.initialQuery,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  _Sort _sort = _Sort.relevance;
  bool _inStockOnly = false;
  double? _maxPrice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProductProvider>().search(widget.initialQuery ?? '');
    });
  }

  List<Product> _apply(List<Product> base) {
    var list = List<Product>.of(base);
    if (_inStockOnly) list = list.where((p) => p.stock > 0).toList();
    if (_maxPrice != null) list = list.where((p) => p.price <= _maxPrice!).toList();
    switch (_sort) {
      case _Sort.priceLow:
        list.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceHigh:
        list.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.discount:
        list.sort((a, b) => b.discountPct.compareTo(a.discountPct));
      case _Sort.rating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case _Sort.relevance:
        break;
    }
    return list;
  }

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sort by',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in _Sort.values)
                    ChoiceChip(
                      label: Text(_sortLabel(s)),
                      selected: _sort == s,
                      onSelected: (_) => setSheet(() => _sort = s),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('In stock only'),
                value: _inStockOnly,
                onChanged: (v) => setSheet(() => _inStockOnly = v),
              ),
              const SizedBox(height: 8),
              Text('Max price: ₹${_maxPrice?.toStringAsFixed(0) ?? 'Any'}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Slider(
                value: _maxPrice ?? 1000,
                min: 10,
                max: 1000,
                divisions: 99,
                label: '₹${_maxPrice?.toStringAsFixed(0) ?? 'Any'}',
                onChanged: (v) => setSheet(() => _maxPrice = v >= 990 ? null : v),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    setState(() {});
                    Navigator.pop(ctx);
                  },
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sortLabel(_Sort s) => switch (s) {
        _Sort.relevance => 'Relevance',
        _Sort.priceLow => 'Price: Low to High',
        _Sort.priceHigh => 'Price: High to Low',
        _Sort.discount => 'Biggest Discount',
        _Sort.rating => 'Top Rated',
      };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();

    // Base list: by category or by search query.
    List<Product> base;
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      base = provider.filtered;
    } else if (widget.categoryName == 'All') {
      base = provider.products;
    } else {
      base = provider.products
          .where((p) => p.category == widget.categoryName)
          .toList();
    }
    final list = _apply(base);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: _inStockOnly || _maxPrice != null || _sort != _Sort.relevance,
              smallSize: 8,
              child: const Icon(Icons.tune),
            ),
            onPressed: _openFilters,
          ),
        ],
      ),
      body: provider.loading
          ? const LoadingView(message: 'Loading products...')
          : list.isEmpty
              ? const EmptyView(
                  icon: Icons.inventory_2_outlined,
                  message: 'No products found')
              : RefreshIndicator(
                  onRefresh: () async => provider.refresh(),
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.58,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) => ProductCard(
                      product: list[i],
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                ProductDetailScreen(product: list[i])),
                      ),
                    ),
                  ),
                ),
    );
  }
}
