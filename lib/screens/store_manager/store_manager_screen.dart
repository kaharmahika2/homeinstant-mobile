import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/app_user.dart';
import '../../models/category.dart';
import '../../models/coupon.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/firebase_service.dart';
import '../../widgets/async_states.dart';
import '../../widgets/product_editor_sheet.dart';
import '../../widgets/product_info_view.dart';
import '../storefront/order_tracking_screen.dart';

/// Store Manager workspace: process incoming orders
/// (confirm → packing → ready → assign partner → handover), manage
/// inventory/stock and catalog (categories + offers/coupons).
class StoreManagerScreen extends StatefulWidget {
  const StoreManagerScreen({super.key});

  @override
  State<StoreManagerScreen> createState() => _StoreManagerScreenState();
}

class _StoreManagerScreenState extends State<StoreManagerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().start();
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final name = auth.profile?.fullName ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Store Manager',
                style: TextStyle(fontSize: 18)),
            Text(name,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).hintColor)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => auth.logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Orders', icon: Icon(Icons.receipt_long, size: 18)),
            Tab(text: 'Inventory', icon: Icon(Icons.inventory_2, size: 18)),
            Tab(text: 'Catalog', icon: Icon(Icons.sell_outlined, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _OrdersTab(),
          _InventoryTab(),
          _CatalogTab(),
        ],
      ),
    );
  }
}

// ---------------- Orders ----------------
class _OrdersTab extends StatelessWidget {
  const _OrdersTab();

  Future<void> _transition(BuildContext context, Order o, String next) async {
    final auth = context.read<AuthProvider>();
    try {
      await FirebaseService.instance.transitionOrderStatus(
        o.id,
        next,
        actorUid: auth.user!.uid,
        actorRole: AppConstants.roleStoreManager,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _assignPartner(BuildContext context, Order o) async {
    final partners = await FirebaseService.instance
        .usersByRole(AppConstants.roleDeliveryPartner)
        .first;
    if (!context.mounted) return;
    if (partners.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'No delivery partners yet — ask an admin to create one')));
      return;
    }
    final picked = await showDialog<AppUser>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Assign delivery partner'),
        children: [
          for (final p in partners)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text(p.fullName.isEmpty ? p.email : p.fullName),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    final auth = context.read<AuthProvider>();
    try {
      await FirebaseService.instance.assignDeliveryPartner(
          o.id,
          picked.uid,
          picked.fullName.isEmpty ? picked.email : picked.fullName,
          actorUid: auth.user!.uid,
          actorRole: AppConstants.roleStoreManager);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final active = admin.orders.where((o) => o.isActive).toList()
      ..sort((a, b) => (a.createdAt ?? DateTime(0))
          .compareTo(b.createdAt ?? DateTime(0)));
    if (admin.loading && active.isEmpty) {
      return const LoadingView(message: 'Loading orders...');
    }
    if (active.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {},
        child: ListView(children: const [
          SizedBox(height: 120),
          EmptyView(
              icon: Icons.inbox_outlined,
              message: 'No active orders — new orders appear here'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => context.read<AdminProvider>().start(),
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: active.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) => _orderCard(context, active[i]),
      ),
    );
  }

  Widget _orderCard(BuildContext context, Order o) {
    final next = o.storeNextStatus;
    final statusLabel =
        AppConstants.orderStatusLabel(o.status);
    final itemSummary = o.items
        .take(3)
        .map((i) => '${i.quantity}× ${i.name}')
        .join(', ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  '#${o.id.length > 8 ? o.id.substring(o.id.length - 8) : o.id} • ${o.userName}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor(o.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(statusLabel,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: statusColor(o.status))),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              '$itemSummary${o.items.length > 3 ? ' +${o.items.length - 3} more' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 4),
            Text(
              '₹${o.total.toStringAsFixed(0)} • ${o.paymentMethod}'
              '${o.userPhone.isNotEmpty ? ' • ${o.userPhone}' : ''}',
              style: TextStyle(
                  fontSize: 12, color: Theme.of(context).hintColor),
            ),
            if (o.deliveryInstructions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('📝 ${o.deliveryInstructions}',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).hintColor)),
              ),
            const SizedBox(height: 8),
            Row(children: [
              if (o.status == 'ready_for_pickup' &&
                  o.deliveryPartnerId.isEmpty)
                TextButton.icon(
                  onPressed: () => _assignPartner(context, o),
                  icon: const Icon(Icons.delivery_dining,
                      size: 16, color: Color(0xFF2563EB)),
                  label: const Text('Assign partner',
                      style: TextStyle(
                          color: Color(0xFF2563EB), fontSize: 12)),
                )
              else if (o.deliveryPartnerName.isNotEmpty)
                Text('🚴 ${o.deliveryPartnerName}',
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF2563EB))),
              const Spacer(),
              if (next != null)
                FilledButton.tonal(
                  onPressed: () => _transition(context, o, next),
                  child: Text(_actionLabel(next),
                      style: const TextStyle(fontSize: 12)),
                )
              else if (o.status == 'ready_for_pickup')
                const Text('Assign a partner to hand over',
                    style: TextStyle(fontSize: 11.5)),
              IconButton(
                icon: const Icon(Icons.visibility_outlined, size: 18),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => OrderTrackingScreen(order: o)),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  String _actionLabel(String next) => switch (next) {
        'confirmed' => 'Confirm order',
        'packing' => 'Start packing',
        'ready_for_pickup' => 'Mark ready',
        'on_the_way' => 'Hand over',
        _ => AppConstants.orderStatusLabel(next),
      };
}

// ---------------- Inventory ----------------
class _InventoryTab extends StatefulWidget {
  const _InventoryTab();

  @override
  State<_InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<_InventoryTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search inventory…',
                  prefixIcon: Icon(Icons.search, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add product',
              icon: const Icon(Icons.add),
              onPressed: () => ProductEditorSheet.show(context),
            ),
          ]),
        ),
        Expanded(
          child: StreamBuilder<List<Product>>(
            stream: FirebaseService.instance.allProductsStream(),
            builder: (context, snap) {
              var products = snap.data ?? const <Product>[];
              final q = _query.trim().toLowerCase();
              if (q.isNotEmpty) {
                products = products
                    .where((p) =>
                        p.name.toLowerCase().contains(q) ||
                        p.brand.toLowerCase().contains(q))
                    .toList();
              }
              if (!snap.hasData) {
                return const LoadingView(message: 'Loading inventory...');
              }
              if (products.isEmpty) {
                return const EmptyView(
                    icon: Icons.inventory_2_outlined,
                    message: 'No products found');
              }
              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: products.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (_, i) => _productTile(products[i]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _productTile(Product p) {
    final low = p.stock <= 5;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => ProductInfoView.show(context, p),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 12, vertical: 8),
          child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5)),
                Text(
                  '₹${p.price.toStringAsFixed(0)} • ${p.category}'
                  '${low ? ' • LOW STOCK' : ''}',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: low
                          ? Colors.red
                          : Theme.of(context).hintColor,
                      fontWeight:
                          low ? FontWeight.w800 : FontWeight.w400),
                ),
              ],
            ),
          ),
          // Stock stepper
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            onPressed: p.stock > 0
                ? () => FirebaseService.instance
                    .restockProduct(p.id, -1)
                : null,
          ),
          Text('${p.stock}',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 14)),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline,
                size: 20, color: Color(0xFF15803D)),
            onPressed: () => FirebaseService.instance
                .restockProduct(p.id, 1),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () => ProductEditorSheet.show(context,
                product: p),
          ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- Catalog (categories + offers) ----------------
class _CatalogTab extends StatefulWidget {
  const _CatalogTab();

  @override
  State<_CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<_CatalogTab> {
  late Future<List<Category>> _cats;
  late Future<List<Coupon>> _coupons;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() {
        _cats = FirebaseService.instance.allCategoriesAdmin();
        _coupons = FirebaseService.instance.allCouponsAdmin();
      });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(children: [
          const Expanded(
            child: Text('Categories',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          IconButton.filled(
            tooltip: 'Add category',
            icon: const Icon(Icons.add, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () => _editCategory(context, null),
          ),
        ]),
        FutureBuilder<List<Category>>(
          future: _cats,
          builder: (context, snap) => Column(children: [
            for (final c in snap.data ?? const <Category>[])
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text(c.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text(
                      c.description.isEmpty
                          ? 'Order ${c.displayOrder}'
                          : c.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        await _editCategory(context, c);
                      } else if (v == 'del') {
                        await FirebaseService.instance
                            .deleteCategory(c.id);
                        _reload();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'edit', child: Text('Edit')),
                      PopupMenuItem(
                          value: 'del',
                          child: Text('Delete',
                              style:
                                  TextStyle(color: Colors.red))),
                    ],
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          const Expanded(
            child: Text('Offers & Coupons',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          IconButton.filled(
            tooltip: 'Add coupon',
            icon: const Icon(Icons.add, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () => _editCoupon(context, null),
          ),
        ]),
        FutureBuilder<List<Coupon>>(
          future: _coupons,
          builder: (context, snap) => Column(children: [
            for (final c in snap.data ?? const <Coupon>[])
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.local_offer_outlined,
                      color: Color(0xFF15803D), size: 20),
                  title: Text(c.code,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13)),
                  subtitle: Text(
                    '${c.discountType == 'percent' ? '${c.discountValue}% off' : '₹${c.discountValue} off'} • min ₹${c.minimumOrderValue.toStringAsFixed(0)}'
                    '${c.isActive ? '' : ' • INACTIVE'}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        await _editCoupon(context, c);
                      } else if (v == 'del') {
                        await FirebaseService.instance
                            .deleteCoupon(c.id);
                        _reload();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'edit', child: Text('Edit')),
                      PopupMenuItem(
                          value: 'del',
                          child: Text('Delete',
                              style:
                                  TextStyle(color: Colors.red))),
                    ],
                  ),
                ),
              ),
          ]),
        ),
      ],
    );
  }

  Future<void> _editCategory(
      BuildContext context, Category? c) async {
    final nameCtrl = TextEditingController(text: c?.name ?? '');
    final descCtrl =
        TextEditingController(text: c?.description ?? '');
    final orderCtrl = TextEditingController(
        text: '${c?.displayOrder ?? 0}');
    var active = c?.isActive ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(c == null ? 'Add category' : 'Edit category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Name')),
              TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Description')),
              TextField(
                  controller: orderCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Display order')),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Active',
                    style: TextStyle(fontSize: 13)),
                value: active,
                onChanged: (v) => setD(() => active = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    await FirebaseService.instance.saveCategory(Category(
      id: c?.id ?? '',
      name: nameCtrl.text.trim().isEmpty
          ? (c?.name ?? 'Category')
          : nameCtrl.text.trim(),
      imageUrl: c?.imageUrl ?? '',
      description: descCtrl.text.trim(),
      displayOrder:
          int.tryParse(orderCtrl.text) ?? c?.displayOrder ?? 0,
      isActive: active,
    ));
    _reload();
  }

  Future<void> _editCoupon(
      BuildContext context, Coupon? c) async {
    final codeCtrl =
        TextEditingController(text: c?.code ?? '');
    final valCtrl = TextEditingController(
        text: '${c?.discountValue ?? ''}');
    final minCtrl = TextEditingController(
        text: '${c?.minimumOrderValue ?? 0}');
    String type = c?.discountType ?? 'percent';
    var active = c?.isActive ?? true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(c == null ? 'Add coupon' : 'Edit coupon'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Code (e.g. SAVE100)')),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(
                    labelText: 'Type'),
                items: const [
                  DropdownMenuItem(
                      value: 'percent', child: Text('% off')),
                  DropdownMenuItem(
                      value: 'flat', child: Text('Flat ₹ off')),
                ],
                onChanged: (v) =>
                    setD(() => type = v ?? 'percent'),
              ),
              TextField(
                  controller: valCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Value')),
              TextField(
                  controller: minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Min order value (₹)')),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Active',
                    style: TextStyle(fontSize: 13)),
                value: active,
                onChanged: (v) => setD(() => active = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    await FirebaseService.instance.saveCoupon(Coupon(
      id: c?.id ?? '',
      code: codeCtrl.text.trim().toUpperCase().isEmpty
          ? (c?.code ?? 'CODE')
          : codeCtrl.text.trim().toUpperCase(),
      description: c?.description ?? '',
      discountType: type,
      discountValue: double.tryParse(valCtrl.text) ?? 0,
      minimumOrderValue:
          double.tryParse(minCtrl.text) ?? 0,
      maximumDiscount: c?.maximumDiscount ?? 0,
      isActive: active,
    ));
    _reload();
  }
}
