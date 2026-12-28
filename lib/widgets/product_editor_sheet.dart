import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../models/product.dart';
import '../services/firebase_service.dart';

/// Full product editor used by Admin → Products and Store Manager →
/// Inventory. Covers image, MRP/price, stock + restock, why-shop-this,
/// ingredients, nutrition, how-to-use, storage, product info and
/// disclaimer — and preserves every field it doesn't edit.
class ProductEditorSheet extends StatefulWidget {
  final Product? product; // null → create mode
  const ProductEditorSheet({super.key, this.product});

  static Future<bool?> show(BuildContext context, {Product? product}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProductEditorSheet(product: product),
    );
  }

  @override
  State<ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<ProductEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _brand, _unit, _category;
  late final TextEditingController _mrp, _price, _stock, _restock;
  late final TextEditingController _imageUrl, _highlights, _ingredients;
  late final TextEditingController _nutrition, _howToUse, _storage;
  late final TextEditingController _description, _disclaimer;
  late final TextEditingController _manufacturer, _origin, _shelfLife;
  late bool _available, _featured, _trending, _bestSeller;
  File? _pickedImage;
  bool _uploading = false;
  String? _imageUrlValue;
  List<String> _categories = [];

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _brand = TextEditingController(text: p?.brand ?? '');
    _unit = TextEditingController(text: p?.unit ?? '');
    _category = TextEditingController(text: p?.category ?? '');
    _mrp = TextEditingController(
        text: p == null ? '' : p.mrp.toStringAsFixed(0));
    _price = TextEditingController(
        text: p == null ? '' : p.price.toStringAsFixed(0));
    _stock =
        TextEditingController(text: '${p?.stock ?? 0}');
    _restock = TextEditingController(text: '0');
    _imageUrlValue = p?.image ?? '';
    _imageUrl = TextEditingController(text: p?.image ?? '');
    _highlights = TextEditingController(
        text: (p?.highlights ?? const []).join('\n'));
    _ingredients = TextEditingController(
        text: (p?.ingredients ?? const []).join('\n'));
    _nutrition = TextEditingController(text: (p?.nutrition ?? const [])
        .map((n) =>
            '${n.nutrient}: ${n.value}${n.unit.isEmpty ? '' : ' ${n.unit}'}')
        .join('\n'));
    _howToUse = TextEditingController(text: p?.howToUse ?? '');
    _storage =
        TextEditingController(text: p?.storageInstructions ?? '');
    _description =
        TextEditingController(text: p?.description ?? '');
    _disclaimer =
        TextEditingController(text: p?.disclaimer ?? '');
    _manufacturer =
        TextEditingController(text: p?.manufacturer ?? '');
    _origin =
        TextEditingController(text: p?.countryOfOrigin ?? '');
    _shelfLife = TextEditingController(text: p?.shelfLife ?? '');
    _available = p?.isAvailable ?? true;
    _featured = p?.isFeatured ?? false;
    _trending = p?.isTrending ?? false;
    _bestSeller = p?.isBestSeller ?? false;
    FirebaseService.instance.categoriesStream().first.then((cats) {
      if (mounted) {
        setState(() => _categories = cats.map((c) => c.name).toList());
        if (_category.text.isEmpty && _categories.isNotEmpty) {
          setState(() => _category.text = _categories.first);
        }
      }
    });
  }

  @override
  void dispose() {
    for (final c in [
      _name, _brand, _unit, _category, _mrp, _price, _stock, _restock,
      _imageUrl, _highlights, _ingredients, _nutrition, _howToUse,
      _storage, _description, _disclaimer, _manufacturer, _origin,
      _shelfLife,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => c.text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  List<NutritionEntry> _parseNutrition() {
    final out = <NutritionEntry>[];
    for (final line in _lines(_nutrition)) {
      final idx = line.indexOf(':');
      if (idx < 0) continue;
      final nutrient = line.substring(0, idx).trim();
      final rest = line.substring(idx + 1).trim();
      if (nutrient.isEmpty || rest.isEmpty) continue;
      final parts = rest.split(' ');
      final value = parts.first;
      final unit = parts.length > 1 ? parts.sublist(1).join(' ') : '';
      out.add(NutritionEntry(
          nutrient: nutrient, value: value, unit: unit));
    }
    return out;
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (picked == null) return;
    setState(() {
      _pickedImage = File(picked.path);
      _uploading = true;
    });
    try {
      final ref = FirebaseStorage.instance.ref(
          'products/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(_pickedImage!);
      final url = await ref.getDownloadURL();
      if (mounted) {
        setState(() {
          _imageUrlValue = url;
          _imageUrl.text = url;
          _uploading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'Image upload failed ($e) — paste an image URL instead')));
      }
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final p = widget.product;
    final imageUrl = _imageUrl.text.trim().isNotEmpty
        ? _imageUrl.text.trim()
        : (_imageUrlValue ?? '');
    final stock =
        (int.tryParse(_stock.text) ?? p?.stock ?? 0) +
            (_isEdit ? (int.tryParse(_restock.text) ?? 0) : 0);
    final product = Product(
      id: p?.id ?? '',
      name: _name.text.trim(),
      brand: _brand.text.trim().isEmpty
          ? (p?.brand ?? 'HomeInstant Fresh')
          : _brand.text.trim(),
      unit: _unit.text.trim().isEmpty
          ? (p?.unit ?? '1 pc')
          : _unit.text.trim(),
      category: _category.text.trim(),
      subcategory: p?.subcategory ?? '',
      shortDescription: p?.shortDescription ?? '',
      description: _description.text.trim(),
      price: double.tryParse(_price.text) ?? p?.price ?? 0,
      mrp: double.tryParse(_mrp.text) ?? p?.mrp ?? 0,
      stock: stock,
      image: imageUrl,
      imageUrls: p?.imageUrls ?? const [],
      rating: p?.rating ?? 4.5,
      ratingCount: p?.ratingCount ?? 0,
      boughtCount: p?.boughtCount ?? '',
      offerTitles: p?.offerTitles ?? const [],
      variants: p?.variants ?? const [],
      highlights: _lines(_highlights),
      ingredients: _lines(_ingredients),
      nutrition: _parseNutrition(),
      howToUse: _howToUse.text.trim(),
      storageInstructions: _storage.text.trim(),
      allergens: p?.allergens ?? const [],
      dietaryInfo: p?.dietaryInfo ?? '',
      manufacturer: _manufacturer.text.trim(),
      countryOfOrigin: _origin.text.trim(),
      shelfLife: _shelfLife.text.trim(),
      warnings: p?.warnings ?? const [],
      disclaimer: _disclaimer.text.trim(),
      deliveryMins: p?.deliveryMins ?? 10,
      isAvailable: _available,
      isFeatured: _featured,
      isTrending: _trending,
      isBestSeller: _bestSeller,
      lastVerifiedAt: p?.lastVerifiedAt,
    );
    await FirebaseService.instance.saveProductDoc(product);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scroll) => Form(
          key: _formKey,
          child: ListView(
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
              const SizedBox(height: 10),
              Text(
                _isEdit ? 'Edit Product' : 'Add Product',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),

              // ---- Image ----
              _imagePicker(),
              const SizedBox(height: 14),

              _field(_name, 'Product name *', required: true),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: _field(_category, 'Category',
                        isDropdown: _categories)),
                const SizedBox(width: 10),
                Expanded(child: _field(_brand, 'Brand')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(_unit, 'Unit (e.g. 500 ml)')),
                const SizedBox(width: 10),
                Expanded(child: _field(_mrp, 'Original price / MRP (₹)',
                    number: true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: _field(_price, 'Selling price (₹) *',
                        number: true, required: true)),
                const SizedBox(width: 10),
                Expanded(
                    child: _field(_stock, 'Available stock',
                        number: true)),
              ]),
              if (_isEdit) ...[
                const SizedBox(height: 10),
                _field(_restock,
                    'Restock — add this many units (+)'),
              ],
              const SizedBox(height: 14),
              _label('Why shop this? (one point per line)'),
              _multiLine(_highlights, 3),
              const SizedBox(height: 10),
              _label('Ingredients (one per line)'),
              _multiLine(_ingredients, 4),
              const SizedBox(height: 10),
              _label('Nutrition — one per line: "Energy: 250 kcal"'),
              _multiLine(_nutrition, 4),
              const SizedBox(height: 10),
              _label('How to use'),
              _multiLine(_howToUse, 3),
              const SizedBox(height: 10),
              _label('Storage instructions'),
              _multiLine(_storage, 2),
              const SizedBox(height: 10),
              _label('Product info / description'),
              _multiLine(_description, 4),
              const SizedBox(height: 10),
              _label('Disclaimer (shown on product page)'),
              _multiLine(_disclaimer, 2),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(_manufacturer, 'Manufacturer')),
                const SizedBox(width: 10),
                Expanded(child: _field(_origin, 'Country of origin')),
              ]),
              const SizedBox(height: 10),
              _field(_shelfLife, 'Shelf life'),
              const SizedBox(height: 14),

              // ---- Toggles ----
              Wrap(spacing: 8, runSpacing: 4, children: [
                _chip('Available', _available,
                    (v) => setState(() => _available = v)),
                _chip('Featured', _featured,
                    (v) => setState(() => _featured = v)),
                _chip('Trending', _trending,
                    (v) => setState(() => _trending = v)),
                _chip('Best seller', _bestSeller,
                    (v) => setState(() => _bestSeller = v)),
              ]),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _uploading ? null : _save,
                  icon: _uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: Text(_isEdit ? 'Save changes' : 'Add product'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imagePicker() {
    final preview = _pickedImage != null
        ? Image.file(_pickedImage!,
            height: 140, width: double.infinity, fit: BoxFit.cover)
        : (_imageUrlValue?.isNotEmpty == true
            ? Image.network(_imageUrlValue!,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _imgPlaceholder())
            : _imgPlaceholder());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(height: 140, width: double.infinity, child: preview),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _uploading ? null : _pickImage,
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(_uploading ? 'Uploading…' : 'Pick image'),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      _field(_imageUrl, '…or paste image URL'),
    ]);
  }

  Widget _imgPlaceholder() => Container(
        color: Colors.grey.shade200,
        child: const Icon(Icons.image_outlined,
            size: 44, color: Colors.grey),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _multiLine(TextEditingController c, int lines) =>
      TextField(
        controller: c,
        maxLines: lines,
        minLines: lines,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
        ),
      );

  Widget _field(TextEditingController c, String label,
      {bool number = false,
      bool required = false,
      List<String>? isDropdown}) {
    if (isDropdown != null) {
      return DropdownButtonFormField<String>(
        initialValue:
            isDropdown.contains(c.text) ? c.text : null,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final v in isDropdown)
            DropdownMenuItem(value: v, child: Text(v)),
        ],
        onChanged: (v) => setState(() => c.text = v ?? ''),
      );
    }
    return TextFormField(
      controller: c,
      keyboardType:
          number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty)
              ? 'Required'
              : null
          : null,
    );
  }

  Widget _chip(String label, bool value, ValueChanged<bool> onChanged) =>
      FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: value,
        onSelected: onChanged,
        visualDensity: VisualDensity.compact,
      );
}
