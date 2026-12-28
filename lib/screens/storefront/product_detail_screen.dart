import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/product_card.dart';

/// Rich product detail: gallery, variants, offers, ingredients,
/// nutrition table, how-to-use, storage, similar products (FBT),
/// and the mandatory data-accuracy disclaimer.
class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _galleryIndex = 0;
  ProductVariant? _selectedVariant;

  Product get _p => widget.product;

  double get _effectivePrice =>
      _selectedVariant?.price ?? _p.price;
  int get _effectiveStock =>
      _selectedVariant?.stock ?? _p.stock;
  String get _effectiveUnit =>
      _selectedVariant?.label ?? _p.unit;

  List<String> get _gallery {
    final urls = <String>[
      if (_p.image.isNotEmpty) _p.image,
      ..._p.imageUrls.where((u) => u.isNotEmpty && u != _p.image),
    ];
    return urls.isEmpty ? [''] : urls;
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final wishlist = context.watch<WishlistProvider>();
    final auth = context.watch<AuthProvider>();
    final wished = wishlist.contains(_p.id);
    final qty = cart.getItemQty(_p.id);
    final outOfStock = _effectiveStock <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: Icon(wished ? Icons.favorite : Icons.favorite_border,
                color: wished ? Colors.redAccent : null),
            onPressed: auth.isLoggedIn
                ? () => wishlist.toggle(_p.id)
                : () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Login to save to wishlist'))),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('₹${_effectivePrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D))),
                    Text('${_p.brand} • $_effectiveUnit',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context).hintColor)),
                  ],
                ),
              ),
              if (outOfStock)
                const Text('Out of stock',
                    style: TextStyle(color: Color(0xFFDC2626)))
              else if (qty == 0)
                FilledButton.icon(
                  onPressed: () => cart.addToCart(_p),
                  icon: const Icon(Icons.add_shopping_cart, size: 18),
                  label: const Text('ADD'),
                )
              else
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _stepBtn(Icons.remove,
                          () => cart.decrementItem(_p.id)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('$qty',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF15803D))),
                      ),
                      _stepBtn(Icons.add, () => cart.addToCart(_p)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Gallery
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 1.1,
              child: _gallery[_galleryIndex].isNotEmpty
                  ? Image.network(_gallery[_galleryIndex],
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _imgFallback(context))
                  : _imgFallback(context),
            ),
          ),
          if (_gallery.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                height: 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _gallery.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => setState(() => _galleryIndex = i),
                    child: Container(
                      width: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: i == _galleryIndex
                              ? AppColors.brand
                              : Theme.of(context).dividerColor,
                          width: i == _galleryIndex ? 2 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.network(_gallery[i],
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _imgFallback(context)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),

          // Title + brand + rating + stock
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(_p.name,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              if (_p.mrp > _effectivePrice)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${((_p.mrp - _effectivePrice) / _p.mrp * 100).round()}% OFF',
                    style: const TextStyle(
                        color: Color(0xFFB91C1C),
                        fontSize: 11,
                        fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${_p.brand} • $_effectiveUnit • ${_p.category}',
              style: TextStyle(
                  fontSize: 12.5, color: Theme.of(context).hintColor)),
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.star, color: Color(0xFFF59E0B), size: 18),
            const SizedBox(width: 4),
            Text(_p.rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (_p.ratingCount > 0)
              Text(' (${_p.ratingCount})',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).hintColor)),
            const Spacer(),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _effectiveStock <= 5
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _effectiveStock <= 0
                    ? 'Out of stock'
                    : _effectiveStock <= 5
                        ? 'Only $_effectiveStock left'
                        : '$_effectiveStock in stock',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _effectiveStock <= 5
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF15803D),
                ),
              ),
            ),
          ]),
          if (_p.deliveryMins > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Icon(Icons.delivery_dining_outlined,
                    size: 15, color: Theme.of(context).hintColor),
                const SizedBox(width: 5),
                Text('Delivery in ~${_p.deliveryMins} mins',
                    style: TextStyle(
                        fontSize: 12, color: Theme.of(context).hintColor)),
              ]),
            ),

          // Variants
          if (_p.variants.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Pack size',
                style:
                    TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in _p.variants)
                  ChoiceChip(
                    label: Text(
                        '₹${v.price.toStringAsFixed(0)} • ${v.label}'),
                    selected: _selectedVariant?.id == v.id,
                    onSelected: (_) =>
                        setState(() => _selectedVariant = v),
                  ),
              ],
            ),
          ],

          // Offers
          if (_p.offerTitles.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Offers',
                style:
                    TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            ..._p.offerTitles.map(_offerTile),
          ],

          // Short description
          if (_p.shortDescription.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(_p.shortDescription,
                style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: Theme.of(context).hintColor)),
          ],

          // Highlights
          if (_p.highlights.isNotEmpty)
            _sectionCard('Why shop this', [
              for (final h in _p.highlights) _bullet(h),
            ]),

          // Ingredients
          if (_p.ingredients.isNotEmpty)
            _sectionCard('Ingredients', [
              Text(_p.ingredients.join(', '),
                  style: const TextStyle(fontSize: 13, height: 1.5)),
            ]),

          // Nutrition
          if (_p.nutrition.isNotEmpty)
            _sectionCard('Nutrition (per 100 g unless stated)', [
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1.4),
                },
                children: [
                  TableRow(children: [
                    _cell('Nutrient', bold: true),
                    _cell('Amount', bold: true),
                  ]),
                  for (final n in _p.nutrition)
                    TableRow(children: [
                      _cell(n.nutrient),
                      _cell('${n.value} ${n.unit} ${n.per}'
                          .replaceAll('per 100 g', '')
                          .trim()),
                    ]),
                ],
              ),
            ]),

          // How to use / storage
          if (_p.howToUse.isNotEmpty)
            _sectionCard('How to use', [Text(_p.howToUse, style: _body)]),
          if (_p.storageInstructions.isNotEmpty)
            _sectionCard('Storage', [Text(_p.storageInstructions, style: _body)]),

          // Meta info
          _sectionCard('Product info', [
            _metaRow('Brand', _p.brand),
            _metaRow('Manufacturer', _p.manufacturer),
            _metaRow('Country of origin', _p.countryOfOrigin),
            _metaRow('Shelf life', _p.shelfLife),
            _metaRow('Dietary', _p.dietaryInfo),
            if (_p.allergens.isNotEmpty)
              _metaRow('Allergens', _p.allergens.join(', ')),
            if (_p.warnings.isNotEmpty)
              _metaRow('Warnings', _p.warnings.join(' • ')),
          ]),

          // Disclaimer
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${_p.disclaimer.isNotEmpty ? '${_p.disclaimer}\n\n' : ''}'
              'Disclaimer: Product information (ingredients, nutrition, '
              'usage and storage) is provided for guidance and may vary '
              'by batch. Always check the label on the pack. Images are '
              'for representation only.',
              style: TextStyle(fontSize: 11, height: 1.4),
            ),
          ),

          // Similar products (FBT-style)
          _SimilarProducts(product: _p),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  TextStyle get _body => const TextStyle(fontSize: 13, height: 1.5);

  Widget _offerTile(String t) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Row(children: [
          const Icon(Icons.local_offer_outlined,
              size: 16, color: Color(0xFF15803D)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(t,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D))),
          ),
        ]),
      );

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle_outline,
              size: 15, color: Color(0xFF15803D)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
        ]),
      );

  Widget _cell(String t, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Text(t,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
      );

  Widget _metaRow(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 130,
            child: Text(k,
                style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).hintColor)),
          ),
          Expanded(
            child: Text(v.isEmpty ? '—' : v,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _sectionCard(String title, List<Widget> children) => Card(
        margin: const EdgeInsets.only(top: 14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );

  Widget _imgFallback(BuildContext context) => Container(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
        child: const Icon(Icons.shopping_basket_outlined, size: 64),
      );

  Widget _stepBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Icon(icon, size: 18, color: const Color(0xFF15803D)),
        ),
      );
}

/// "Frequently bought together" style row of same-category products.
class _SimilarProducts extends StatelessWidget {
  final Product product;
  const _SimilarProducts({required this.product});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final similar = provider.products
        .where((p) => p.id != product.id && p.category == product.category)
        .take(6)
        .toList();
    if (similar.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 20, bottom: 10),
          child: Text('Frequently bought together',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        SizedBox(
          height: 230,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: similar.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(
              width: 130,
              child: ProductCard(
                product: similar[i],
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          ProductDetailScreen(product: similar[i])),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
