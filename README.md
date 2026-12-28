# HomeInstant Mobile

Quick-commerce Android app built with Flutter and Firebase — the mobile companion to the [HomeInstant web app](https://homeinstant-qcommerce.vercel.app).

Customers can browse 51 everyday grocery products across 6 categories, manage a Firestore-synced cart with coupons, check out with GPS-assisted addresses and mock payments, and track orders through a 6-stage delivery flow. The same app also serves **Admin**, **Store Manager**, and **Delivery Partner** dashboards using role-based access control backed by Firestore security rules and Cloud Functions.

## Screenshots

| Home | Cart & Coupons | Add Address | Checkout Address |
|---|---|---|---|
| ![Home](screenshots/home.png) | ![Cart & Coupons](screenshots/cart.png) | ![Add Address](screenshots/add_address.png) | ![Checkout Address](screenshots/checkout_address.png) |

| Payment & Bill | Mock Payment | Order Placed | Order Tracking |
|---|---|---|---|
| ![Payment & Bill](screenshots/checkout_payment.png) | ![Mock Payment](screenshots/payment_success.png) | ![Order Placed](screenshots/order_placed.png) | ![Order Tracking](screenshots/order_tracking.png) |

*(Personal phone number and street address details in the sample screenshots are blurred.)*

## Key Features

### Customer Storefront
- **Authentication & Onboarding**: One-time 3-page onboarding (`SharedPreferences`), email/password registration and login, Google Sign-In, password reset, and email verification.
- **Browse & Discovery**: Delivery location header with GPS reverse-geocoding, promo carousel, category chips, and curated home sections (Best Sellers, Trending, Frequently Bought, Deals of the Day, Under ₹99, New Arrivals).
- **Catalog & Search**: 2-column product grids with sorting (price, discount, rating), in-stock and max-price filters, debounced search, persisted recent searches, and popular suggestions.
- **Product Details**: Image gallery, pack-size variants, offers, highlights, ingredients, nutrition facts, storage/usage info, origin/allergens, and a data-accuracy disclaimer. (See [`PRODUCT_RESEARCH_REPORT.md`](PRODUCT_RESEARCH_REPORT.md) for per-product verification status.)
- **Cart & Billing**: Local cache (`SharedPreferences`) synced to Firestore per user, free-delivery threshold progress (free above ₹199), Firestore coupon codes, and itemized fee breakdown (delivery, platform, and handling fees).
- **Checkout**: Saved-address picker with GPS auto-fill (`geolocator` + `geocoding`), delivery instructions, and mock payment options (COD, UPI, Card, Wallet).
- **Order Tracking & History**: 6-stage live tracking (`placed → confirmed → packing → ready_for_pickup → on_the_way → delivered`, plus `cancelled`), status history timeline, Active/Past tabs, reorder, and cancellation.
- **Profile & Preferences**: Edit profile, saved addresses, wishlist, in-app notifications, help, dark/light theme toggle, and logout.

### Role-Based Access Control (4 Roles)
On sign-in, `lib/screens/role_shell.dart` routes users based on `users/{uid}.role` (suspended accounts are blocked):

| Role | Workspace | Capabilities |
|---|---|---|
| `customer` | Storefront | Browse, cart, checkout, addresses, coupons, track/cancel own orders, review delivered items |
| `admin` | Admin Panel | KPI dashboard, full product/category/coupon CRUD, order overrides, partner assignment, user role management, account suspension, catalog seeding |
| `store_manager` | Store Ops | Order processing (`confirm → packing → ready → assign partner → handover`), inventory/stock, and catalog/coupon management |
| `delivery_partner` | My Deliveries | View assigned orders only and transition `on_the_way → delivered` |

Every status transition appends to `statusHistory` and writes an entry to `auditLogs`. Access is enforced in [`firestore.rules`](firestore.rules) and [`storage.rules`](storage.rules), with optional callable Cloud Functions in [`functions/index.js`](functions/index.js) (`assignRole`, `transitionOrderStatus`, `assignDeliveryPartner`, `markDelivered`) for server-side validation and Custom Claims sync.

### Notifications
- `firebase_messaging` + `flutter_local_notifications` wired for push token retrieval and foreground messages, alongside Firestore-backed in-app notifications for order events.

## Tech Stack

- **Frontend**: Flutter, Dart (`^3.14.0`), Material 3, `provider`
- **Backend**: Firebase Authentication, Cloud Firestore, Firebase Storage, Firebase Cloud Messaging, Google Sign-In, Firebase Cloud Functions (Node.js 20)
- **Device & Utilities**: `geolocator`, `geocoding`, `image_picker`, `cached_network_image`, `shared_preferences`, `flutter_local_notifications`, `intl`

## Local Setup

> **Note:** Firebase configuration files (`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, and `lib/firebase_options.dart`) are intentionally excluded from Git. Add your own Firebase project credentials before running the app.

### 1. Clone & install dependencies

```bash
git clone https://github.com/kaharmahika2/homeinstant-mobile.git
cd homeinstant-mobile
flutter pub get
```

### 2. Configure Firebase

1. Create a project in the [Firebase Console](https://console.firebase.google.com/).
2. Register an Android app with package name **`com.homeinstant.homeinstant`**.
3. Download **`google-services.json`** and place it at:
   ```
   android/app/google-services.json
   ```
   *(If you also want Dart-side multi-platform initialization, run `flutterfire configure` to generate `lib/firebase_options.dart` locally — it is already gitignored.)*
4. Enable **Email/Password** and **Google** sign-in under **Authentication → Sign-in method**.
   *(For Google Sign-In on Android, add your debug/release SHA-1 fingerprint in Firebase Project Settings.)*
5. Create a **Cloud Firestore** database and apply [`firestore.rules`](firestore.rules).
6. Enable **Firebase Storage** and apply [`storage.rules`](storage.rules).

If `google-services.json` is missing, the app handles the error gracefully and displays a setup screen instead of crashing.

### 3. (Optional) Deploy Cloud Functions

```bash
cd functions
npm install
firebase deploy --only functions
```

Until deployed, the client app and Firestore security rules enforce the same role transitions.

### 4. Seed the catalog

1. Run the app and register your first account.
2. Promote that account to `admin` in Firestore (`users/{uid}.role = "admin"`) if Firestore rules block self-promotion on signup.
3. Open **Admin Panel → Seed / Refresh Catalog** to populate the 6 categories, 3 coupons, and 51 products.

## Run, Test & Build

```bash
flutter run                    # Run on a connected device or emulator
flutter test                   # Run unit and widget tests
flutter build apk --release    # Build release APK
```

The release APK is generated at:

```
build/app/outputs/flutter-apk/app-release.apk
```

Download the prebuilt Android APK from the **v1.0.0** GitHub Release page (once uploaded).

## Project Structure

```
lib/
├── core/         # Constants, theme palette, SharedPreferences wrapper
├── data/         # Catalog seed (51 products) & researched product metadata
├── models/       # Address, AppUser, CartItem, Category, Coupon, Order, Product
├── providers/    # Provider state classes (Auth, Cart, Orders, Products, Admin, etc.)
├── screens/      # Onboarding, Auth, RoleShell, Storefront, Admin, Store Manager, Delivery
├── services/     # Central FirebaseService (Auth, Firestore, FCM)
└── widgets/      # Reusable product card, info view, editor sheet, order stepper, states
```

## Notes

- Payments are simulated (mock COD / UPI / Card / Wallet) for demonstration purposes.
- Release builds in `android/app/build.gradle.kts` currently use debug signing config so `flutter build apk --release` works out of the box; configure a private keystore (`android/key.properties`, gitignored) before publishing to the Play Store.
