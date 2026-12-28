import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/storage/storage_service.dart';
import 'core/constants/app_constants.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/product_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/order_provider.dart';
import 'providers/wishlist_provider.dart';
import 'providers/address_provider.dart';
import 'providers/coupon_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/admin_provider.dart';
import 'services/firebase_service.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/role_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.instance.init();

  // Firebase init is wrapped — the app still launches and shows a friendly
  // "configure Firebase" screen if google-services.json isn't added yet.
  await FirebaseService.instance.init();

  runApp(const HomeInstantApp());
}

class HomeInstantApp extends StatelessWidget {
  const HomeInstantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()..init()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProxyProvider<AuthProvider, CartProvider>(
          create: (ctx) => CartProvider(ctx.read<AuthProvider>()),
          update: (_, auth, cart) => cart ?? CartProvider(auth),
        ),
        ChangeNotifierProxyProvider2<AuthProvider, CartProvider, OrderProvider>(
          create: (ctx) => OrderProvider(
              ctx.read<AuthProvider>(), ctx.read<CartProvider>()),
          update: (_, auth, cart, orders) =>
              orders ?? OrderProvider(auth, cart),
        ),
        ChangeNotifierProxyProvider<AuthProvider, WishlistProvider>(
          create: (ctx) => WishlistProvider(ctx.read<AuthProvider>()),
          update: (_, auth, w) => w ?? WishlistProvider(auth),
        ),
        ChangeNotifierProxyProvider<AuthProvider, AddressProvider>(
          create: (ctx) => AddressProvider(ctx.read<AuthProvider>()),
          update: (_, auth, a) => a ?? AddressProvider(auth),
        ),
        ChangeNotifierProvider(create: (_) => CouponProvider()),
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          create: (ctx) => NotificationProvider(ctx.read<AuthProvider>()),
          update: (_, auth, n) => n ?? NotificationProvider(auth),
        ),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: theme.mode,
            home: const _Gate(),
          );
        },
      ),
    );
  }
}

/// Gate: Firebase config check -> onboarding -> splash -> auth/home.
class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  bool? _onboarded;

  @override
  void initState() {
    super.initState();
    StorageService.instance.onboarded.then((v) {
      if (mounted) setState(() => _onboarded = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();

    return ValueListenableBuilder<bool>(
      valueListenable: FirebaseService.instance.readyNotifier,
      builder: (context, ready, _) {
        if (!ready) return const _FirebaseSetupScreen();
        if (!theme.loaded || !auth.initialized || _onboarded == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!_onboarded!) {
          return OnboardingScreen(
              onDone: () => setState(() => _onboarded = true));
        }
        if (auth.isLoggedIn) {
          // Kick off catalog + coupon streams once Firebase is ready.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            context.read<ProductProvider>().start(
                firebaseReady: FirebaseService.instance.ready);
            context.read<CouponProvider>().start();
          });
          return const RoleShell();
        }
        return const AuthScreen();
      },
    );
  }
}

/// Shown when google-services.json / FirebaseOptions are missing.
class _FirebaseSetupScreen extends StatefulWidget {
  const _FirebaseSetupScreen();

  @override
  State<_FirebaseSetupScreen> createState() => _FirebaseSetupScreenState();
}

class _FirebaseSetupScreenState extends State<_FirebaseSetupScreen> {
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await FirebaseService.instance.init();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.cloud_off_outlined,
                        color: Colors.white, size: 40),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Firebase Not Configured',
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'This app uses Firebase Auth + Cloud Firestore. '
                    'Add your google-services.json to enable login and data.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Setup steps',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800)),
                          SizedBox(height: 8),
                          Text('1. Create a Firebase project at console.firebase.google.com'),
                          Text('2. Add an Android app: com.homeinstant.homeinstant'),
                          Text('3. Download google-services.json → android/app/'),
                          Text('4. Enable Email/Password sign-in + Cloud Firestore'),
                          Text('5. flutter clean && flutter run'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _retrying ? null : _retry,
                    icon: _retrying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.refresh),
                    label: const Text('Retry Firebase Init'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
