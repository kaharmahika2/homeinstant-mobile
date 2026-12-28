import 'package:material_ui/material_ui.dart';

/// Role-aware bottom navigation with optional cart badge.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavDestination> destinations;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.destinations,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: destinations
          .map((d) => NavigationDestination(
                icon: Badge(
                  isLabelVisible: (d.badge ?? 0) > 0,
                  label: Text('${d.badge}'),
                  child: Icon(d.icon),
                ),
                label: d.label,
              ))
          .toList(),
    );
  }
}

class NavDestination {
  final IconData icon;
  final String label;
  final int? badge;
  const NavDestination(this.icon, this.label, {this.badge});
}
