import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_bottom_nav.dart';
import 'storefront/home_screen.dart';
import 'storefront/categories_screen.dart';
import 'storefront/search_screen.dart';
import 'storefront/cart_screen.dart';
import 'profile/profile_screen.dart';
import 'admin/admin_screen.dart';

/// Main shell with 5-tab bottom navigation:
/// Home | Categories | Search | Cart | Profile
/// Admins get an extra Admin tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int _index = 0;

  void goToTab(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CartProvider>().itemCount;
    final isAdmin = context.watch<AuthProvider>().isAdmin;

    final tabs = [
      HomeScreen(onGoSearch: () => goToTab(2), onGoCategory: () => goToTab(1)),
      const CategoriesScreen(),
      const SearchScreen(),
      CartScreen(onOrderPlaced: () => goToTab(4)),
      ProfileScreen(onOpenAdmin: isAdmin ? () => goToTab(5) : null),
      if (isAdmin) const AdminScreen(),
    ];

    final dests = [
      const NavDestination(Icons.home_outlined, 'Home'),
      const NavDestination(Icons.grid_view_outlined, 'Categories'),
      const NavDestination(Icons.search, 'Search'),
      NavDestination(
        Icons.shopping_cart_outlined,
        cartCount > 0 ? 'Cart' : 'Cart',
        badge: cartCount,
      ),
      const NavDestination(Icons.person_outline, 'Profile'),
      if (isAdmin) const NavDestination(Icons.admin_panel_settings_outlined, 'Admin'),
    ];

    if (_index >= tabs.length) _index = 0;

    return Scaffold(
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTap: goToTab,
        destinations: dests,
      ),
    );
  }
}
