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
import '../../providers/product_provider.dart';
import '../../services/firebase_service.dart';
import '../../widgets/async_states.dart';
import '../../widgets/product_editor_sheet.dart';
import '../../widgets/product_info_view.dart';
import '../storefront/order_tracking_screen.dart';

/// Admin panel: dashboard KPIs + tabs for Products, Categories,
/// Orders, Coupons and Users. Guarded by AuthProvider.isAdmin.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 6, vsync: this);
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
    if (!auth.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const EmptyView(
            icon: Icons.lock_outline,
            message: 'Admin access only'),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => auth.logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Dashboard'),
            Tab(text: 'Products'),
            Tab(text: 'Categories'),
            Tab(text: 'Orders'),
            Tab(text: 'Coupons'),
            Tab(text: 'Users'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          const _DashboardTab(),
          const _ProductsTab(),
          const _CategoriesTab(),
          const _OrdersTab(),
          const _CouponsTab(),
          const _UsersTab(),
        ],
      ),
    );
  }
}

// ---------------- Dashboard ----------------
class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final products = context.watch<ProductProvider>();
    final orders = admin.orders;
    final active = orders.where((o) => o.isActive).length;
    final revenue =
        orders.where((o) => o.status == 'delivered').fold<double>(
            0, (s, o) => s + o.total);
    final lowStock =
        products.products.where((p) => p.stock <= 5).length;

    return RefreshIndicator(
      onRefresh: () async => context.read<AdminProvider>().start(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _kpiRow('Total Orders', '${orders.length}'),
          _kpiRow('Active Orders', '$active'),
          _kpiRow('Revenue (delivered)', '₹${revenue.toStringAsFixed(0)}'),
          _kpiRow('Products', '${products.products.length}'),
          _kpiRow('Low stock (≤5)', '$lowStock'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () async {
                final n = await context.read<AdminProvider>().seedCatalog();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Seeded $n products')));
                  context.read<ProductProvider>().refresh();
                }
              },
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Seed / Refresh Catalog'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _tabTo(context, 3),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Manage Orders'),
            ),
          ),
        ],
      ),
    );
  }

  void _tabTo(BuildContext context, int i) {
    DefaultTabController.maybeOf(context);
    // Switch tab via the parent TabController is awkward from a child;
    // simplest is to rely on the tab bar being visible.
  }

  Widget _kpiRow(String label, String value) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          title: Text(label,
              style: const TextStyle(fontSize: 13)),
          trailing: Text(value,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800)),
        ),
      );
}

// ---------------- Products ----------------
class _ProductsTab extends StatefulWidget {
  const _ProductsTab();

  @override
  State<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<_ProductsTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v),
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
            var list = snap.data ?? const <Product>[];
            final q = _search.trim().toLowerCase();
            if (q.isNotEmpty) {
              list = list
                  .where((p) =>
                      p.name.toLowerCase().contains(q) ||
                      p.brand.toLowerCase().contains(q) ||
                      p.category.toLowerCase().contains(q))
                  .toList();
            }
            if (!snap.hasData) {
              return const LoadingView(
                  message: 'Loading products...');
            }
            if (list.isEmpty) {
              return const EmptyView(
                  icon: Icons.inventory_2_outlined,
                  message: 'No products found');
            }
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, i) => _productTile(list[i]),
            );
          },
        ),
      ),
    ]);
  }

  Widget _productTile(Product p) {
    return Card(
      child: ListTile(
        onTap: () => ProductInfoView.show(context, p),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 44,
            height: 44,
            child: p.image.isNotEmpty
                ? Image.network(p.image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.image))
                : const Icon(Icons.image),
          ),
        ),
        title: Text(p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5)),
        subtitle: Text(
          '₹${p.price.toStringAsFixed(0)} (MRP ₹${p.mrp.toStringAsFixed(0)}) • stock ${p.stock} • ${p.category}'
          '${p.isAvailable ? '' : ' • hidden'}',
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (p.stock <= 5)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.warning_amber,
                  color: Color(0xFFDC2626), size: 18),
            ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                await ProductEditorSheet.show(context, product: p);
              } else if (v == 'delete') {
                await _deleteProduct(p);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ]),
      ),
    );
  }

  Future<void> _deleteProduct(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('"${p.name}" will be removed from the catalog.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AdminProvider>().deleteProduct(p.id);
      if (mounted) {
        context.read<ProductProvider>().refresh();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Deleted')));
      }
    }
  }
}

// ---------------- Categories ----------------
class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final cats = provider.categories;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final c in cats)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.category_outlined,
                  color: Color(0xFF15803D)),
              title: Text(c.name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${provider.products.where((p) => p.category == c.name).length} products',
                  style: const TextStyle(fontSize: 11.5)),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') await _edit(context, c);
                  if (v == 'delete') await _delete(context, c);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, Category c) async {
    final nameCtrl = TextEditingController(text: c.name);
    final imgCtrl = TextEditingController(text: c.imageUrl);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit category'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 10),
          TextField(
              controller: imgCtrl,
              decoration:
                  const InputDecoration(labelText: 'Image URL (optional)')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (saved == true && context.mounted) {
      await context.read<AdminProvider>().saveCategory(Category(
            id: c.id,
            name: nameCtrl.text.trim().isEmpty ? c.name : nameCtrl.text.trim(),
            imageUrl: imgCtrl.text.trim(),
            displayOrder: c.displayOrder,
            isActive: c.isActive,
          ));
    }
  }

  Future<void> _delete(BuildContext context, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete category?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AdminProvider>().deleteCategory(c.id);
    }
  }
}

// ---------------- Orders ----------------
class _OrdersTab extends StatelessWidget {
  const _OrdersTab();

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    if (admin.loading && admin.orders.isEmpty) {
      return const LoadingView(message: 'Loading orders...');
    }
    if (admin.orders.isEmpty) {
      return const EmptyView(
          icon: Icons.receipt_long_outlined, message: 'No orders yet');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: admin.orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _orderTile(context, admin.orders[i]),
    );
  }

  Widget _orderTile(BuildContext context, Order o) {
    final next = o.nextStatus;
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
                child: Text(AppConstants.orderStatusLabel(o.status),
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: statusColor(o.status))),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              '${o.items.length} items • ₹${o.total.toStringAsFixed(0)} • ${o.paymentMethod}'
              '${o.deliveryPartnerName.isNotEmpty ? ' • 🚴 ${o.deliveryPartnerName}' : ''}',
              style: TextStyle(
                  fontSize: 12, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 6),
            Row(children: [
              if (next != null)
                FilledButton.tonal(
                  onPressed: () =>
                      context.read<AdminProvider>().advanceOrder(o.id),
                  child: Text(
                      'Advance → ${AppConstants.orderStatusLabel(next)}',
                      style: const TextStyle(fontSize: 12)),
                ),
              const SizedBox(width: 8),
              if (o.needsPartner)
                TextButton.icon(
                  onPressed: () => _assignPartner(context, o),
                  icon: const Icon(Icons.delivery_dining,
                      size: 16, color: Color(0xFF2563EB)),
                  label: const Text('Assign partner',
                      style: TextStyle(
                          color: Color(0xFF2563EB), fontSize: 12)),
                ),
              const SizedBox(width: 8),
              if (o.status != 'cancelled' && o.status != 'delivered')
                TextButton(
                  onPressed: () =>
                      context.read<AdminProvider>().cancelOrder(o.id),
                  child: const Text('Cancel',
                      style: TextStyle(
                          color: Color(0xFFDC2626), fontSize: 12)),
                ),
              const Spacer(),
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

  Future<void> _assignPartner(BuildContext context, Order o) async {
    final partners =
        await FirebaseService.instance.usersByRole(
            AppConstants.roleDeliveryPartner).first;
    if (!context.mounted) return;
    if (partners.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'No delivery partners yet — promote a user in the Users tab')));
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
    if (picked != null && context.mounted) {
      await context.read<AdminProvider>().assignPartner(
          o.id, picked.uid, picked.fullName.isEmpty ? picked.email : picked.fullName);
    }
  }
}

// ---------------- Coupons ----------------
class _CouponsTab extends StatefulWidget {
  const _CouponsTab();

  @override
  State<_CouponsTab> createState() => _CouponsTabState();
}

class _CouponsTabState extends State<_CouponsTab> {
  late Future<List<Coupon>> _future;

  @override
  void initState() {
    super.initState();
    _future = FirebaseService.instance.allCouponsAdmin();
  }

  void _reload() => setState(() {
        _future = FirebaseService.instance.allCouponsAdmin();
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Coupon>>(
      future: _future,
      builder: (context, snap) {
        final coupons = snap.data ?? const <Coupon>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final c in coupons)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.local_offer_outlined,
                      color: Color(0xFF15803D)),
                  title: Text(c.code,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800)),
                  subtitle: Text(
                    '${c.discountType == 'percent' ? '${c.discountValue}% off' : '₹${c.discountValue} off'} • min ₹${c.minimumOrderValue.toStringAsFixed(0)}'
                    '${c.maximumDiscount > 0 ? ' • max ₹${c.maximumDiscount.toStringAsFixed(0)}' : ''}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') await _edit(context, c);
                      if (v == 'delete') await _delete(context, c);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, Coupon c) async {
    final codeCtrl = TextEditingController(text: c.code);
    final descCtrl = TextEditingController(text: c.description);
    final valCtrl =
        TextEditingController(text: c.discountValue.toStringAsFixed(0));
    final minCtrl = TextEditingController(
        text: c.minimumOrderValue.toStringAsFixed(0));
    String type = c.discountType;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Edit coupon'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Code')),
              const SizedBox(height: 10),
              TextField(
                  controller: descCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'percent', label: Text('%')),
                  ButtonSegment(value: 'flat', label: Text('₹ flat')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 10),
              TextField(
                  controller: valCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Discount value')),
              const SizedBox(height: 10),
              TextField(
                  controller: minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Min order value (₹)')),
            ]),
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
    if (saved == true && context.mounted) {
      await context.read<AdminProvider>().saveCoupon(Coupon(
            id: c.id,
            code: codeCtrl.text.trim().toUpperCase(),
            description: descCtrl.text.trim(),
            discountType: type,
            discountValue:
                double.tryParse(valCtrl.text) ?? c.discountValue,
            minimumOrderValue:
                double.tryParse(minCtrl.text) ?? c.minimumOrderValue,
            maximumDiscount: c.maximumDiscount,
            isActive: c.isActive,
          ));
      if (context.mounted) _reload();
    }
  }

  Future<void> _delete(BuildContext context, Coupon c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete coupon?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AdminProvider>().deleteCoupon(c.id);
      if (context.mounted) _reload();
    }
  }
}

// ---------------- Users ----------------
class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  late Future<List<AppUser>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AdminProvider>().users();
  }

  void _reload() => setState(() {
        _future = context.read<AdminProvider>().users();
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AppUser>>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const LoadingView(message: 'Loading users...');
        }
        final users = snap.data!;
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: users.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, i) {
            final u = users[i];
            final isSelf = u.uid ==
                context.read<AuthProvider>().user?.uid;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: u.isActive
                      ? const Color(0xFFDCFCE7)
                      : Colors.grey.shade300,
                  child: Text(
                    (u.fullName.isNotEmpty ? u.fullName[0] : 'U')
                        .toUpperCase(),
                    style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.w800),
                  ),
                ),
                title: Text(
                    u.fullName.isEmpty ? u.email : u.fullName,
                    style: TextStyle(
                        fontSize: 13.5,
                        decoration: u.isActive
                            ? null
                            : TextDecoration.lineThrough)),
                subtitle: Text(
                    '${u.email}${u.isActive ? '' : ' • SUSPENDED'}',
                    style: const TextStyle(fontSize: 11.5)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isSelf)
                      DropdownButton<String>(
                        value: u.role,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(
                              value: 'customer',
                              child: Text('Customer')),
                          DropdownMenuItem(
                              value: 'admin', child: Text('Admin')),
                          DropdownMenuItem(
                              value: 'store_manager',
                              child: Text('Manager')),
                          DropdownMenuItem(
                              value: 'delivery_partner',
                              child: Text('Partner')),
                        ],
                        onChanged: (v) {
                          if (v != null && v != u.role) {
                            context
                                .read<AdminProvider>()
                                .setUserRole(u.uid, v,
                                    actorUid: context
                                        .read<AuthProvider>()
                                        .user
                                        ?.uid)
                                .then((_) => _reload())
                                .catchError((e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
                                    .showSnackBar(SnackBar(
                                        content: Text(e.toString())));
                              }
                            });
                          }
                        },
                      )
                    else
                      _roleChip(u.role),
                    IconButton(
                      tooltip: u.isActive ? 'Suspend' : 'Reactivate',
                      icon: Icon(
                          u.isActive
                              ? Icons.person_off_outlined
                              : Icons.person_outline,
                          size: 20,
                          color: u.isActive
                              ? Colors.orange
                              : Colors.green),
                      onPressed: isSelf
                          ? null
                          : () => context
                              .read<AdminProvider>()
                              .setUserActive(u.uid, !u.isActive,
                                  actorUid: context
                                      .read<AuthProvider>()
                                      .user
                                      ?.uid)
                              .then((_) => _reload()),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _roleChip(String role) {
    final label = switch (role) {
      'admin' => 'Admin',
      'store_manager' => 'Manager',
      'delivery_partner' => 'Partner',
      _ => 'Customer',
    };
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      visualDensity: VisualDensity.compact,
    );
  }
}
