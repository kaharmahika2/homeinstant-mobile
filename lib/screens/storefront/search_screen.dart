import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/storage/storage_service.dart';
import '../../models/product.dart';
import '../../providers/product_provider.dart';
import '../../widgets/product_card.dart';
import 'catalog_screen.dart';
import 'product_detail_screen.dart';

/// Search tab: debounced Firestore-backed search, suggestions,
/// recent searches and popular categories.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<String> _recent = [];
  List<Product> _results = [];
  bool _searching = false;

  static const _popular = ['Milk', 'Atta', 'Rice', 'Chips', 'Paneer', 'Dettol'];

  @override
  void initState() {
    super.initState();
    StorageService.instance.recentSearches
        .then((r) => mounted ? setState(() => _recent = r) : null);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() => _searching = v.trim().isNotEmpty);
      context.read<ProductProvider>().search(v);
      if (v.trim().isNotEmpty) {
        // Results come from provider.filtered — read after notify.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _results =
                context.read<ProductProvider>().filtered);
          }
        });
      } else {
        setState(() => _results = []);
      }
    });
  }

  void _submit(String q) async {
    if (q.trim().isEmpty) return;
    await StorageService.instance.addRecentSearch(q.trim());
    setState(() {
      _recent = [q.trim(), ..._recent.where((r) => r != q.trim())];
      if (_recent.length > 8) _recent = _recent.sublist(0, 8);
    });
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CatalogScreen(
              categoryName: 'All', title: '"$q"', initialQuery: q)),
    );
  }

  void _clearRecent() async {
    await StorageService.instance.clearRecentSearches();
    setState(() => _recent = []);
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _ctrl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: _onChanged,
          onSubmitted: _submit,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search products, brands...',
            border: InputBorder.none,
            suffixIcon: hasQuery
                ? IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () {
                      _ctrl.clear();
                      _onChanged('');
                    })
                : null,
          ),
        ),
      ),
      body: hasQuery
          ? _results.isEmpty
              ? Center(
                  child: Text(_searching
                      ? 'Searching...'
                      : 'No results for "${_ctrl.text}"'))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.58,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: _results.length,
                  itemBuilder: (_, i) => ProductCard(
                    product: _results[i],
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              ProductDetailScreen(product: _results[i])),
                    ),
                  ),
                )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_recent.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Recent searches',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                      TextButton(
                          onPressed: _clearRecent,
                          child: const Text('Clear')),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in _recent)
                        ActionChip(
                          avatar: const Icon(Icons.history, size: 16),
                          label: Text(r),
                          onPressed: () {
                            _ctrl.text = r;
                            _onChanged(r);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                const Text('Popular searches',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in _popular)
                      InputChip(
                        label: Text(p),
                        onPressed: () {
                          _ctrl.text = p;
                          _onChanged(p);
                        },
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
