import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'admin/admin_screen.dart';
import 'delivery/delivery_screen.dart';
import 'home_shell.dart';
import 'store_manager/store_manager_screen.dart';

/// Routes the signed-in user to the dashboard for their role:
/// customer → storefront, admin → admin panel, store_manager → store ops,
/// delivery_partner → delivery dashboard. Suspended accounts are signed out.
class RoleShell extends StatelessWidget {
  const RoleShell({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;

    // Profile not loaded yet — brief spinner.
    if (profile == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }

    // Suspended account → block access.
    if (!profile.isActive) {
      return _SuspendedScreen(name: profile.fullName);
    }

    if (profile.isAdmin) return const AdminScreen();
    if (profile.isStoreManager) return const StoreManagerScreen();
    if (profile.isDeliveryPartner) return const DeliveryScreen();
    return const HomeShell();
  }
}

class _SuspendedScreen extends StatelessWidget {
  const _SuspendedScreen({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.block, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text('Account Suspended',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  'Hi ${name.isEmpty ? 'there' : name}, your account has been '
                  'suspended by an administrator. Contact support if you '
                  'believe this is a mistake.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () =>
                      context.read<AuthProvider>().logout(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
