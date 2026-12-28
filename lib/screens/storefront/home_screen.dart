import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/storage/storage_service.dart';
import '../../models/category.dart';
import '../../models/product.dart';
import '../../providers/product_provider.dart';
import '../../services/firebase_service.dart';
import '../../widgets/async_states.dart';
import '../../widgets/product_card.dart';
import 'catalog_screen.dart';
import 'product_detail_screen.dart';

/// Home tab: location bar, search bar, promo carousel, categories,
/// and product sections (Best Sellers / Trending / Deals / Under ₹99).
class HomeScreen extends StatefulWidget {
  final VoidCallback onGoSearch;
  final VoidCallback onGoCategory;
  const HomeScreen(
      {super.key, required this.onGoSearch, required this.onGoCategory});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _location = 'Deliver to Home';
  int _promoIndex = 0;

  @override
  void initState() {
    super.initState();
    StorageService.instance.location.then((l) {
      if (mounted && l.isNotEmpty) setState(() => _location = l);
      // First run with default label → try GPS once.
      if (l.isEmpty || l == 'Deliver to Home') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _detectLocation();
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().start(
          firebaseReady: FirebaseService.instance.ready);
    });
  }

  Future<void> _detectLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _snack('Turn on location services to detect your address');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _snack('Location permission denied');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      // Reverse-geocode to a readable locality.
      String label = '${pos.latitude.toStringAsFixed(3)}, '
          '${pos.longitude.toStringAsFixed(3)}';
      try {
        final marks = await geo.Geocoding().placemarkFromCoordinates(
            pos.latitude, pos.longitude);
        if (marks.isNotEmpty) {
          final m = marks.first;
          String pick(String? v) =>
              (v != null && v.trim().isNotEmpty) ? v.trim() : '';
          final parts = <String>[
            pick(m.locality),
            pick(m.subAdministrativeArea),
            pick(m.administrativeArea),
          ].where((s) => s.isNotEmpty).toList();
          if (parts.isNotEmpty) label = parts.join(', ');
        }
      } catch (_) {/* keep coordinates fallback */}
      await StorageService.instance.setLocation(label);
      if (mounted) setState(() => _location = label);
    } catch (e) {
      _snack('Could not detect location: $e');
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _editLocation() async {
    final ctrl = TextEditingController(text: _location);
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Delivery location',
                style:
                    TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.pop(ctx);
                _detectLocation();
              },
              icon: const Icon(Icons.my_location),
              label: const Text('Use current location'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Or type an area',
                hintText: 'e.g. Indiranagar, Bengaluru',
                prefixIcon: Icon(Icons.edit_location_alt_outlined),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null && result.isNotEmpty) {
      await StorageService.instance.setLocation(result);
      setState(() => _location = result);
    }
  }

  void _openProduct(Product p) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)),
    );
  }

  void _openCategory(Category c) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CatalogScreen(
              categoryName: c.name, title: c.name)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async =>
              context.read<ProductProvider>().refresh(),
          child: CustomScrollView(
            slivers: [
              // Header: location + search
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: _editLocation,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  color: AppColors.brand, size: 20),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text('Deliver to',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Theme.of(context)
                                                .hintColor)),
                                    Text(
                                      _location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.keyboard_arrow_down,
                                  size: 20),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: widget.onGoSearch,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Theme.of(context).dividerColor),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.search,
                                  color: Theme.of(context).hintColor),
                              const SizedBox(width: 10),
                              Text('Search "atta", "milk", "chips"...',
                                  style: TextStyle(
                                      color: Theme.of(context).hintColor,
                                      fontSize: 14)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Promo carousel
              SliverToBoxAdapter(child: _PromoCarousel(
                  index: _promoIndex,
                  onChanged: (i) => setState(() => _promoIndex = i))),

              // Categories row
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 96,
                  child: products.categories.isEmpty
                      ? const SizedBox.shrink()
                      : ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: products.categories.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, i) =>
                              _CategoryChip(category: products.categories[i],
                                  onTap: () => _openCategory(products.categories[i])),
                        ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 12)),

              if (products.loading)
                const SliverFillRemaining(
                    child: LoadingView(message: 'Loading products...'))
              else if (products.error != null)
                SliverFillRemaining(
                    child: ErrorView(
                        message: products.error!,
                        onRetry: () => products.refresh()))
              else ...[
                _section('Best Sellers', products.bestSellers, _openProduct),
                _section('Trending Now', products.trending, _openProduct),
                _section('Deals of the Day', products.dealsOfTheDay,
                    _openProduct),
                _section('Under ₹99', products.under99, _openProduct),
                _section('New Arrivals',
                    products.newArrivals.take(10).toList(), _openProduct),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(
      String title, List<Product> items, void Function(Product) onTap) {
    if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          SizedBox(
            height: 250,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(
                width: 140,
                child: ProductCard(
                    product: items[i], onTap: () => onTap(items[i])),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;
  const _CategoryChip({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_iconFor(category.name),
                color: AppColors.brand, size: 26),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 64,
            child: Text(
              category.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, height: 1.15),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String name) => switch (name) {
        'Fruits & Vegetables' => Icons.eco_outlined,
        'Dairy & Bakery' => Icons.egg_outlined,
        'Staples & Cooking' => Icons.rice_bowl_outlined,
        'Snacks & Beverages' => Icons.local_cafe_outlined,
        'Personal Care' => Icons.spa_outlined,
        'Home & Cleaning' => Icons.cleaning_services_outlined,
        _ => Icons.category_outlined,
      };
}

class _PromoCarousel extends StatefulWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const _PromoCarousel({required this.index, required this.onChanged});

  @override
  State<_PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<_PromoCarousel> {
  final _controller = PageController(viewportFraction: 0.92);

  static const _promos = [
    ('⚡', '10-minute delivery', 'Order now, get it superfast'),
    ('🏷️', 'WELCOME15 — 15% OFF', 'On orders above ₹199'),
    ('🛒', 'Deals of the Day', 'Up to 50% off fresh picks'),
    ('🎁', 'Buy 1 Get 1', 'On selected snacks & dairy'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 110,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: widget.onChanged,
            itemCount: _promos.length,
            itemBuilder: (_, i) {
              final (emoji, title, sub) = _promos[i];
              return Container(
                margin: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 8),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF15803D), Color(0xFF22C55E)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 44)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(title,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(sub,
                              style: TextStyle(
                                  color: Colors.white
                                      .withValues(alpha: 0.9),
                                  fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _promos.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == widget.index ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == widget.index
                    ? AppColors.brand
                    : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
