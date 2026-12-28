import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:homeinstant/models/product.dart';
import 'package:homeinstant/providers/cart_provider.dart';
import 'package:homeinstant/providers/auth_provider.dart';
import 'package:homeinstant/widgets/product_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ProductCard renders name, price and ADD button',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final product = Product(
      id: 'p1',
      name: 'Amul Fresh Paneer',
      brand: 'Amul',
      unit: '200 g',
      category: 'Dairy & Bakery',
      mrp: 115,
      price: 110,
      stock: 28,
      image: '',
      rating: 4.6,
    );

    // CartProvider needs an AuthProvider; both are ChangeNotifiers that
    // kick off async loads — provide them but don't await network.
    final auth = AuthProvider();
    final cart = CartProvider(auth);
    addTearDown(cart.dispose);
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<CartProvider>.value(value: cart),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: GridView(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.62,
              ),
              children: [ProductCard(product: product)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Amul Fresh Paneer'), findsOneWidget);
    expect(find.text('₹110'), findsOneWidget);
    expect(find.text('₹115'), findsOneWidget); // struck-through MRP
    expect(find.text('ADD'), findsOneWidget);
    expect(find.textContaining('Amul • 200 g'), findsOneWidget);
  });
}
