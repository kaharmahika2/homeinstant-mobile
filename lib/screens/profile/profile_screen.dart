import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/theme_provider.dart';
import '../storefront/orders_screen.dart';
import 'addresses_screen.dart';
import 'edit_profile_screen.dart';
import 'help_screen.dart';
import 'notifications_screen.dart';
import 'wishlist_screen.dart';

/// Profile tab: user card, quick links, theme toggle, admin entry,
/// help/about, logout.
class ProfileScreen extends StatelessWidget {
  final VoidCallback? onOpenAdmin;
  const ProfileScreen({super.key, this.onOpenAdmin});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = context.watch<ThemeProvider>();
    final notifs = context.watch<NotificationProvider>();
    final user = auth.profile;
    final name = user?.fullName.isNotEmpty == true
        ? user!.fullName
        : (auth.user?.displayName?.isNotEmpty == true
            ? auth.user!.displayName!
            : 'HomeInstant User');
    final email = user?.email ?? auth.user?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.brandSoft,
                  backgroundImage:
                      (user?.profileImage ?? '').isNotEmpty
                          ? NetworkImage(user!.profileImage)
                          : null,
                  child: (user?.profileImage ?? '').isEmpty
                      ? Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'H',
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brand))
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      Text(email,
                          style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context).hintColor)),
                      if (auth.isAdmin)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('ADMIN',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D))),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const EditProfileScreen()),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),

          _menuCard([
            _item(Icons.receipt_long_outlined, 'My Orders',
                () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const OrdersScreen()))),
            _item(Icons.favorite_border, 'Wishlist',
                () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const WishlistScreen()))),
            _item(Icons.location_on_outlined, 'Saved Addresses',
                () => Navigator.push(context,
                    MaterialPageRoute(
                        builder: (_) => const AddressesScreen()))),
            _item(
              Icons.notifications_outlined,
              'Notifications',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const NotificationsScreen())),
              trailing: notifs.unreadCount > 0
                  ? Badge(label: Text('${notifs.unreadCount}'))
                  : null,
            ),
            if (auth.isAdmin && onOpenAdmin != null)
              _item(Icons.admin_panel_settings_outlined, 'Admin Panel',
                  onOpenAdmin!),
            _item(Icons.help_outline, 'Help & Support',
                () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const HelpScreen()))),
            _item(Icons.info_outline, 'About HomeInstant',
                () => _about(context)),
          ]),

          const SizedBox(height: 14),

          // Theme toggle
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark mode'),
              subtitle: Text(switch (theme.mode) {
                ThemeMode.dark => 'On',
                ThemeMode.light => 'Off',
                _ => 'System default',
              }, style: const TextStyle(fontSize: 12)),
              value: theme.mode == ThemeMode.dark,
              onChanged: (v) =>
                  theme.setMode(v ? ThemeMode.dark : ThemeMode.light),
            ),
          ),

          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () async {
                await auth.logout();
              },
              icon: const Icon(Icons.logout, color: Color(0xFFDC2626)),
              label: const Text('Log out',
                  style: TextStyle(color: Color(0xFFDC2626))),
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFDC2626))),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text('HomeInstant v1.0.0 • Week 4 Capstone',
                style: TextStyle(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ),
        ],
      ),
    );
  }

  Widget _menuCard(List<Widget> children) => Card(
        child: Column(children: children),
      );

  Widget _item(IconData icon, String label, VoidCallback onTap,
      {Widget? trailing}) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: trailing ?? const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
      dense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }

  void _about(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: AppConstants.appName,
      applicationVersion: '1.0.0',
      applicationLegalese:
          'Quick-commerce demo app. Firebase Auth + Firestore backend. Mock payments only.',
    );
  }
}
