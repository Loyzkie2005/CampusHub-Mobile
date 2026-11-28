# CampusHub GetX state and dependency management

Updated November 17, 2026. This guide describes the mobile migration requested for the whole app's shared state and screen controllers. It is not a redesign of CampusHub or a move of business rules out of Django.

## 1. Cause / Reason

The user chose GetX for the mobile app, including shared state and screen controllers. Before this change, cart, favorites, theme, chat and checkout quotes used `ChangeNotifier`; individual screens held presentation data in Flutter `State`. The migration uses GetX's **simple state manager** (`GetxController`, `GetBuilder`, `update`) and dependency registration. It does not introduce a second observable copy of each field or require `.obs`/`Obx` where a controller notification already fits the existing workflow.

The dependency is pinned to `get: 4.7.3`, the stable version verified on [the package's official pub.dev page](https://pub.dev/packages/get). GetX permits state, dependency and navigation features to be adopted independently. Existing typed `Navigator` routes, dialog results, custom toasts and platform widgets are retained inside `GetMaterialApp`.

Flutter was available locally: Flutter 3.47.9 and Dart 3.13.7. The app was analyzed and compiled here. The earlier pasted claim that this workspace could not run Flutter did not apply to this session.

## 2. Exact Files Changed

All paths below are relative to the mobile repository, `campushub/`. The file inventory at the end lists the changed Dart files and current code anchors, including presentation controller parts and compatibility entry points.

| File | Current line / anchor | Purpose |
| --- | --- | --- |
| `pubspec.yaml:52` | `get: 4.7.3` | Add the pinned GetX dependency. |
| `pubspec.lock` | `get` package entry | Record the resolved version and package checksum. Existing unrelated dependency edits were retained. |
| `lib/main.dart:110` | `GetMaterialApp` | Use the GetX app root, preserving themes, route generation, navigation key and notification observer. |
| `lib/module_app/controllers/app_bindings.dart` | `CampusHubBindings.dependencies` | Register application-scoped controllers. |
| `lib/module_app/controllers/controller_registry.dart:4` | `permanentController<T>` | Return an existing registered instance or register one permanent instance. |
| `lib/module_app/controllers/screen_controller.dart:10` | `CampusScreenController.change` | Batch presentation-data assignments and notify the local `GetBuilder`; ignore updates after closure. |
| `lib/module_app/controllers/startup_controller.dart:13` | `resolveDestination` | Coordinate server-backed login restoration and the existing splash completion. |
| `lib/module_app/controllers/screens/` | Typed presentation controllers | Own per-screen data, loading/error flags, selections and drafts. Each source view includes its controller file with Dart `part`. |
| `test/getx_controllers_test.dart` | Four migration regressions | Verify shared identity, cart persistence/stock limits, session clearing, independent screen instances and closure. |

The master workspace also updates `CAMPUSHUB_CONTEXT.md` and `docs/mobile-getx-migration.md` to point to this guide. No Django application code changes belong to this migration.

## 3. Changes Made

- Added seven shared GetX controllers: `CartController`, `FavoritesController`, `ThemeController`, `ChatController`, `SessionController`, `CheckoutQuoteController` and `PushNotificationController`.
- Moved presentation data into 59 screen/widget controllers, including startup coordination. The 46 Dart part files in `controllers/screens/` keep private draft/model types within their original view libraries; the standalone startup controller is separate.
- Connected screen rebuilds to local `GetBuilder` instances. Existing cart, favorites, theme and chat builders also observe their GetX controllers. `CampusHubBindings` and the permanent registry supply the shared dependencies.
- Replaced application references to the previous singleton classes with controller references. Old service import paths remain compatibility entry points: aliases resolve to the same controller class, and the static `SessionService` facade delegates to `SessionController.instance`. They do not store another cart, user or theme.
- Renamed the quote fetch method from `refresh(items)` to `refreshQuotes(items)`. GetX already has an inherited zero-argument `refresh()` notification method, so keeping the old name would create an invalid override. All application quote callers use the new name.
- Retained Flutter `State` for animation tickers, form keys, text controllers, focus, native WebView handles, timers and mounted-context work. Three remaining `setState` uses refresh local input/layout resources or a `StatefulBuilder`; they do not own a parallel application-state layer.

### Workspace preservation

The mobile repository is on the local `getx` branch. Before migration, its 99 pre-existing changed/untracked paths were preserved in the master workspace at `scratch/getx-migration-20261117/pre-existing-mobile/`: a binary Git patch plus copies of 32 untracked files. The pre-migration `lib` and `test` trees were also copied under that scratch directory's parent. These are local recovery evidence, not committed releases. No commit, merge, push or deployment was performed.

A branch name alone does not isolate uncommitted edits. Do not assume that switching to `main` will restore the prior working tree; consult the saved snapshot first. Do not run `git reset --hard` or discard the pre-existing edits to test this migration.

## 4. How It Works

### Shared state

`CampusHubBindings.dependencies()` registers shared controllers through `permanentController<T>(create)`. The function takes a constructor callback and returns a `T`: `Get.find<T>()` when already registered, otherwise `Get.put<T>(create(), permanent: true)`. This prevents two screens from constructing different carts or sessions. Shared controllers survive route changes; explicit logout continues to clear the session through the existing workflow.

| Controller | Inputs, outputs and data flow |
| --- | --- |
| `CartController` | `load()` decodes the existing preferences key and merges legacy selection identities. `addFromProduct(...)` keeps the server buyer-intent check. `updateQuantity(id, quantity)` clamps to the recorded server limit, persists the list and calls `update()`. `items`, `itemCount` and `subtotal` expose the same computed cart values. |
| `FavoritesController` | `load()` reads stored product keys. `toggle(key)` changes the saved-key set, notifies views and persists it. It does not create product records. |
| `ThemeController` | `load()` reads the existing light/dark preference; `setLightMode(bool)` updates `themeMode`, notifies the root/settings and persists the choice. |
| `ChatController` | `initialize()` uses the authenticated session and existing chat API/WebSocket flow. Conversation/message/typing/read updates notify the existing views and streams. FastAPI remains limited to messaging. |
| `SessionController` | `saveUser`, `updateUser`, `loadUser`, `restoreUser` and `clearUser` keep serialized preference writes, generation checks and server validation. `_publishUser(AuthUser?)` exposes the current identity to GetX listeners and clears it at logout. It does not treat a cached profile as server authorization. |
| `CheckoutQuoteController` | `refreshQuotes(List<Map<String,dynamic>> items)` fetches real server quotes and exposes loading/error, prices and available quantities. Generation checks reject stale responses; closing/disposal prevents late updates. A quote does not reserve stock. |
| `PushNotificationController` | `start`, `setSession` and `clearSession` retain native permission/FCM handling and Django device ownership. Platform-facing `ValueNotifier` adapters remain for notification events. `onClose` tears down subscriptions; `_notify` ignores a closed/disposed controller. |

### Screen state and lifecycle

Each migrated view owns a typed controller for its lifetime. Its `GetBuilder` uses `global: false` and `autoRemove: false`, so opening two instances of the same screen does not share drafts or delete a shared dependency. Related field changes run inside `_screen.change(() { ... })`; this executes the mutation and calls `update()` once. The controller's `isClosed` guard ignores work after closure.

The owning Flutter `State.dispose()` calls the local controller's `onDelete()`, then retains its existing resource disposal. GetX removes the `GetBuilder` listener when the builder unmounts. UI methods that need a form, focus, navigation, a toast or a mounted `BuildContext` remain beside the view. The data they read/write is controller-owned. Controller part files can use the library's private draft types without exposing those types as an app-wide API.

Original build bodies are named `_buildView(context)`. The public Flutter `build` method installs `GetBuilder`, whose callback reruns the complete view body. This matters because totals and flags computed before a returned widget must be recomputed on a controller update, rather than captured once in an old closure. Existing keep-alive behavior is preserved for retained tabs.

Startup is coordinated separately: `StartupController.resolveDestination()` awaits `SessionController.restoreUser()`, while `splashFinished()` records the animation completion. Navigation happens after both are ready. Closing the startup screen makes a late session response inert.

```mermaid
flowchart LR
  Root[GetMaterialApp] --> Bindings[CampusHubBindings]
  Bindings --> Shared[Shared GetX controllers]
  Screen[Screen and native widget resources] --> Local[Local typed controller]
  Local --> Update[change / update]
  Shared --> Update
  Update --> View[GetBuilder view]
  View --> API[Existing API services]
  API --> Django[Django permissions, quotes and transactions]
  Django --> API
```

### Annotated cart example

```dart
final cart = CartController.instance; // Registered application-scoped instance.
GetBuilder<CartController>(
  init: cart,
  global: false,                      // Observe the supplied controller.
  autoRemove: false,                  // Leaving this view must not delete it.
  builder: (controller) => Text('${controller.itemCount}'),
);
// The controller clamps/persists the quantity and then notifies its views.
await cart.updateQuantity(cart.items.first.id, 3);
```

Use this example only after checking that the cart contains an item. The controller still calls the established backend workflow when adding a purchasable product; a client-side quantity limit is not an inventory reservation.

## 5. Backend / API Behavior

No Django/DRF or FastAPI endpoint, request schema, permission, business rule or database model changed. Stock, price, seller eligibility, fulfilled/paid separation, quote checks, order idempotency and booking conflicts retain their existing server enforcement. The same clients send the same requests. Uncertain checkout retries still retain their operation keys and frozen submitted details; moving those fields into controllers does not regenerate keys or create another order.

Existing `Navigator` calls and named route generation continue to work under `GetMaterialApp`. This migration implements app-wide state and dependency management; it does not mechanically replace every navigation call with `Get.to()` or replace custom dialogs/toasts. Using GetX does not require those independent features to be coupled.

## 6. Database / Migration Impact

No database migration, backend record edits or production seeding. Existing SharedPreferences key names and serialized cart/user formats are preserved. Application-scoped state is registered once, while screen drafts are scoped to the screen. The Android artifact is a debug APK; it was not installed on a phone or published.

## 7. Tests Performed

Verification is recorded in `scratch/getx-migration-20261117/` in the master workspace. This section distinguishes the pre-existing baseline from checks of the migration.

- Before migration: `flutter analyze --no-pub` reported **no issues**. The full suite finished with **924 passed, 26 failed, 5 skipped**.
- The first full migrated suite finished with **924 passed, the same 26 failed, 5 skipped**. Comparing the full failure names produced no added or removed failures. This was run before the final ownership/lifecycle refinements and four new controller tests.
- Four new controller tests cover idempotent binding registration/legacy identity, GetX cart notifications with persisted stock clamping, clearing published session identity at logout, and two independent local controllers closing without accepting subsequent changes.
- Final `flutter analyze --no-pub`: **no issues found**.
- Final full suite: **929 passed, 26 failed, 5 skipped**. All four new GetX regressions passed. One additional passing test was added elsewhere in the workspace during this task; it is included in the final total. `failure-comparison.json` reports **no new failure names and no removed failure names** relative to the original 26-failure baseline.
- `flutter build apk --debug --no-pub`: **succeeded**. Artifact: `build/app/outputs/flutter-apk/app-debug.apk`. The build emitted the existing Kotlin Gradle plugin upgrade recommendation; no Android build settings were changed to hide it.
- Scoped `git diff --check` over changed mobile code, dependency files and the new guide: **passed**.

The baseline failures were distributed across: `auth_form_responsive_test.dart` (12), `capture_facility_screens_test.dart` (1), `checkout_meetup_test.dart` (4), `checkout_workflow_test.dart` (2), `seller_home_entry_test.dart` (3), `seller_recent_orders_test.dart` (2), and `signup_spacing_test.dart` (2). Their existence was confirmed before GetX changes; this guide does not guess that every failure has the same cause. They are not silently disabled or rewritten to make the migration look clean.

Run checks from `campushub/`:

```powershell
flutter analyze --no-pub
flutter test --no-pub test/getx_controllers_test.dart
flutter test --no-pub
flutter build apk --debug --no-pub
```

### Troubleshooting

- A controller lookup failure means the bootstrap bindings or permanent resolver was bypassed. Use the registered controller; do not create a second global cart/session to silence the error.
- A field changing without a redraw usually means it was mutated outside `change`/`update`. Native input resources can manage their own callbacks; application data must notify the controller's view.
- Do not restore the quote method's old `refresh(items)` name: it collides with GetX's notification method. Use `refreshQuotes(items)`.
- Screen drafts unexpectedly appearing on another instance usually indicate a local controller was registered globally. Keep these controllers local; shared cart/session controllers are intentionally application-scoped.
- Old source files under `services/` are forwarding compatibility files. Do not put a second mutable cart/favorites/session implementation there.
- GetX does not make a server rejection an empty state. Preserve the existing error/retry path and inspect the actual response.

### Safe practice exercise

Open `test/getx_controllers_test.dart` and locate the cart persistence test. In a test-only copy, change its fixture `maxQuantity` from 4 to 5 and update the expected quantity, subtotal and persisted limit to 5, 50 and 5. Run that test and explain why requesting quantity 50 still yields 5. Restore the fixture afterward. This teaches controller notification and the stored stock limit without creating products or orders in Django. Then read the two-instance widget test to see why its controllers must be distinct and closed after removal.

## 8. Remaining Limitations

The repository already had failing tests before migration. A matching failure set is evidence against regressions in those scenarios, not a claim that all features are error-free. No physical-device walkthrough, release-signing build, installation, remote deployment, Git commit or merge was performed. Flutter widget lifecycle/resource handling remains in the views where appropriate. API repositories remain services, and existing `Navigator` routes remain valid.

An accurate defense statement is:

> CampusHub uses GetX controllers and GetBuilder for mobile presentation state and shared dependency management. Django remains responsible for authorization, stock, pricing, bookings and order transactions. Flutter's native lifecycle tools manage animations, focus and platform resources.

## Changed Dart file inventory

The table below is generated from the saved pre-migration source tree and the final code. It lists new/changed Dart files with the first relevant current anchor; the shared-controller and lifecycle explanations above describe their common data flow. Line numbers may move after later changes, so use the named anchors too.

| File | Current line / anchor | Status |
| --- | --- | --- |
| [lib/dev/onboarding_preview.dart](../lib/dev/onboarding_preview.dart) | `1`, `import 'package:campushub/module_app/theme/app_typography.dart';` | Updated / moved state |
| [lib/main.dart](../lib/main.dart) | `18`, `await CartController.instance.load();` | Updated / moved state |
| [lib/module_app/controllers/app_bindings.dart](../lib/module_app/controllers/app_bindings.dart) | `11`, `class CampusHubBindings extends Bindings {` | Added |
| [lib/module_app/controllers/cart_controller.dart](../lib/module_app/controllers/cart_controller.dart) | `12`, `class CartController extends GetxController {` | Added |
| [lib/module_app/controllers/chat_controller.dart](../lib/module_app/controllers/chat_controller.dart) | `14`, `class ChatController extends GetxController {` | Added |
| [lib/module_app/controllers/checkout_quote_controller.dart](../lib/module_app/controllers/checkout_quote_controller.dart) | `6`, `class CheckoutQuoteController extends GetxController {` | Added |
| [lib/module_app/controllers/controller_registry.dart](../lib/module_app/controllers/controller_registry.dart) | `4`, `T permanentController<T extends GetxController>(T Function() create) {` | Added |
| [lib/module_app/controllers/favorites_controller.dart](../lib/module_app/controllers/favorites_controller.dart) | `5`, `class FavoritesController extends GetxController {` | Added |
| [lib/module_app/controllers/push_notification_controller.dart](../lib/module_app/controllers/push_notification_controller.dart) | `19`, `class PushNotificationController extends GetxController` | Added |
| [lib/module_app/controllers/screen_controller.dart](../lib/module_app/controllers/screen_controller.dart) | `9`, `abstract class CampusScreenController extends GetxController {` | Added |
| [lib/module_app/controllers/screens/account_recovery_dialog_controllers.dart](../lib/module_app/controllers/screens/account_recovery_dialog_controllers.dart) | `4`, `class AccountRecoveryDialogController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/add_to_cart_feedback_controllers.dart](../lib/module_app/controllers/screens/add_to_cart_feedback_controllers.dart) | `4`, `class _AddToCartOverlayController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/booking_time_dialog_controllers.dart](../lib/module_app/controllers/screens/booking_time_dialog_controllers.dart) | `4`, `class BookingTimeDialogController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/campus_home_banners_controllers.dart](../lib/module_app/controllers/screens/campus_home_banners_controllers.dart) | `4`, `class CampusHomeBannersController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/cart_screen_controllers.dart](../lib/module_app/controllers/screens/cart_screen_controllers.dart) | `4`, `class _CartBulkCheckoutScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/checkout_screen_controllers.dart](../lib/module_app/controllers/screens/checkout_screen_controllers.dart) | `4`, `class CheckoutScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/dashboard_screen_controllers.dart](../lib/module_app/controllers/screens/dashboard_screen_controllers.dart) | `4`, `class DashboardScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/facility_booking_history_screen_controllers.dart](../lib/module_app/controllers/screens/facility_booking_history_screen_controllers.dart) | `4`, `class FacilityBookingHistoryScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/facility_booking_screen_controllers.dart](../lib/module_app/controllers/screens/facility_booking_screen_controllers.dart) | `4`, `class FacilityBookingScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/facility_booking_status_screen_controllers.dart](../lib/module_app/controllers/screens/facility_booking_status_screen_controllers.dart) | `4`, `class FacilityBookingStatusScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/facility_details_screen_controllers.dart](../lib/module_app/controllers/screens/facility_details_screen_controllers.dart) | `4`, `class FacilityDetailsScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/facility_screen_controllers.dart](../lib/module_app/controllers/screens/facility_screen_controllers.dart) | `4`, `class FacilitiesPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/favorite_like_burst_controllers.dart](../lib/module_app/controllers/screens/favorite_like_burst_controllers.dart) | `4`, `class FavoriteLikeBurstController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/food_preferences_screen_controllers.dart](../lib/module_app/controllers/screens/food_preferences_screen_controllers.dart) | `4`, `class FoodPreferencesScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/home_page_controllers.dart](../lib/module_app/controllers/screens/home_page_controllers.dart) | `4`, `class HomePageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/job_order_screen_controllers.dart](../lib/module_app/controllers/screens/job_order_screen_controllers.dart) | `4`, `class JobOrderScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/login_screen_controllers.dart](../lib/module_app/controllers/screens/login_screen_controllers.dart) | `4`, `class LoginScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/marketplace_category_bar_controllers.dart](../lib/module_app/controllers/screens/marketplace_category_bar_controllers.dart) | `4`, `class MarketplaceCategoryBarController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/marketplace_filter_sheet_controllers.dart](../lib/module_app/controllers/screens/marketplace_filter_sheet_controllers.dart) | `4`, `class MarketplaceFilterSheetController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/messages_screen_controllers.dart](../lib/module_app/controllers/screens/messages_screen_controllers.dart) | `4`, `class MessagesPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/notification_permission_sheet_controllers.dart](../lib/module_app/controllers/screens/notification_permission_sheet_controllers.dart) | `4`, `class NotificationPermissionSheetController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/notification_product_page_controllers.dart](../lib/module_app/controllers/screens/notification_product_page_controllers.dart) | `4`, `class NotificationProductPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/order_summary_widgets_controllers.dart](../lib/module_app/controllers/screens/order_summary_widgets_controllers.dart) | `3`, `class CheckoutBuyerDetailsController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/product_card_controllers.dart](../lib/module_app/controllers/screens/product_card_controllers.dart) | `4`, `class ProductCardController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/product_details_screen_controllers.dart](../lib/module_app/controllers/screens/product_details_screen_controllers.dart) | `4`, `class ProductDetailsScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/product_inventory_fields_controllers.dart](../lib/module_app/controllers/screens/product_inventory_fields_controllers.dart) | `4`, `class ProductInventorySelectorController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/product_option_group_sheet_controllers.dart](../lib/module_app/controllers/screens/product_option_group_sheet_controllers.dart) | `4`, `class _OptionGroupSheetController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/products_screen_controllers.dart](../lib/module_app/controllers/screens/products_screen_controllers.dart) | `4`, `class ProductsScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/profile_details_pages_controllers.dart](../lib/module_app/controllers/screens/profile_details_pages_controllers.dart) | `3`, `class ProfileOrdersPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/profile_page_controllers.dart](../lib/module_app/controllers/screens/profile_page_controllers.dart) | `4`, `class ProfilePageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/profile_setup_screen_controllers.dart](../lib/module_app/controllers/screens/profile_setup_screen_controllers.dart) | `4`, `class ProfileSetupScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/search_page_controllers.dart](../lib/module_app/controllers/screens/search_page_controllers.dart) | `4`, `class SearchPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_add_product_page_controllers.dart](../lib/module_app/controllers/screens/seller_add_product_page_controllers.dart) | `4`, `class SellerAddProductPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_application_form_controllers.dart](../lib/module_app/controllers/screens/seller_application_form_controllers.dart) | `4`, `class SellerApplicationFormController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_bundle_card_controllers.dart](../lib/module_app/controllers/screens/seller_bundle_card_controllers.dart) | `4`, `class SellerBundleCardController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_bundle_carousel_controllers.dart](../lib/module_app/controllers/screens/seller_bundle_carousel_controllers.dart) | `4`, `class SellerBundleCarouselController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_bundle_form_controllers.dart](../lib/module_app/controllers/screens/seller_bundle_form_controllers.dart) | `4`, `class SellerBundleFormController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_dashboard_page_controllers.dart](../lib/module_app/controllers/screens/seller_dashboard_page_controllers.dart) | `4`, `class SellerDashboardPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_demo_bundle_page_controllers.dart](../lib/module_app/controllers/screens/seller_demo_bundle_page_controllers.dart) | `4`, `class SellerDemoBundlePageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_recent_orders_controllers.dart](../lib/module_app/controllers/screens/seller_recent_orders_controllers.dart) | `4`, `class SellerRecentOrdersController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_sales_trend_controllers.dart](../lib/module_app/controllers/screens/seller_sales_trend_controllers.dart) | `4`, `class SellerSalesTrendController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_shop_card_controllers.dart](../lib/module_app/controllers/screens/seller_shop_card_controllers.dart) | `4`, `class SellerShopCardController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/seller_workspace_content_controllers.dart](../lib/module_app/controllers/screens/seller_workspace_content_controllers.dart) | `4`, `class SellerWorkspaceContentController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/service_details_screen_controllers.dart](../lib/module_app/controllers/screens/service_details_screen_controllers.dart) | `4`, `class ServiceDetailsScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/services_screen_controllers.dart](../lib/module_app/controllers/screens/services_screen_controllers.dart) | `4`, `class ServicesPageController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/screens/signup_screen_controllers.dart](../lib/module_app/controllers/screens/signup_screen_controllers.dart) | `4`, `class SignUpScreenController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/session_controller.dart](../lib/module_app/controllers/session_controller.dart) | `12`, `class SessionController extends GetxController {` | Added |
| [lib/module_app/controllers/startup_controller.dart](../lib/module_app/controllers/startup_controller.dart) | `6`, `class StartupController extends CampusScreenController {` | Added |
| [lib/module_app/controllers/theme_controller.dart](../lib/module_app/controllers/theme_controller.dart) | `6`, `class ThemeController extends GetxController {` | Added |
| [lib/module_app/models/chat_message.dart](../lib/module_app/models/chat_message.dart) | `1`, `enum ChatDeliveryStatus { sending, delivered, seen }` | Updated / moved state |
| [lib/module_app/screens/cart_screen.dart](../lib/module_app/screens/cart_screen.dart) | `39`, `unawaited(CartController.instance.load());` | Updated / moved state |
| [lib/module_app/screens/checkout_screen.dart](../lib/module_app/screens/checkout_screen.dart) | `58`, `Widget build(BuildContext context) => GetBuilder<CheckoutScreenController>(` | Updated / moved state |
| [lib/module_app/screens/components/account_recovery_dialog.dart](../lib/module_app/screens/components/account_recovery_dialog.dart) | `34`, `GetBuilder<AccountRecoveryDialogController>(` | Updated / moved state |
| [lib/module_app/screens/components/auth_theme_toggle.dart](../lib/module_app/screens/components/auth_theme_toggle.dart) | `13`, `final controller = ThemeController.instance;` | Updated / moved state |
| [lib/module_app/screens/dashboard_screen.dart](../lib/module_app/screens/dashboard_screen.dart) | `81`, `Widget build(BuildContext context) => GetBuilder<DashboardScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facilities/facility_booking_history_screen.dart](../lib/module_app/screens/facilities/facility_booking_history_screen.dart) | `41`, `GetBuilder<FacilityBookingHistoryScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facilities/facility_booking_screen.dart](../lib/module_app/screens/facilities/facility_booking_screen.dart) | `41`, `GetBuilder<FacilityBookingScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facilities/facility_booking_status_screen.dart](../lib/module_app/screens/facilities/facility_booking_status_screen.dart) | `32`, `GetBuilder<FacilityBookingStatusScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facilities/job_order_screen.dart](../lib/module_app/screens/facilities/job_order_screen.dart) | `40`, `Widget build(BuildContext context) => GetBuilder<JobOrderScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facility_details_screen.dart](../lib/module_app/screens/facility_details_screen.dart) | `50`, `GetBuilder<FacilityDetailsScreenController>(` | Updated / moved state |
| [lib/module_app/screens/facility_screen.dart](../lib/module_app/screens/facility_screen.dart) | `32`, `Widget build(BuildContext context) => GetBuilder<FacilitiesPageController>(` | Updated / moved state |
| [lib/module_app/screens/food_preferences_screen.dart](../lib/module_app/screens/food_preferences_screen.dart) | `72`, `GetBuilder<FoodPreferencesScreenController>(` | Updated / moved state |
| [lib/module_app/screens/home_page.dart](../lib/module_app/screens/home_page.dart) | `76`, `Widget build(BuildContext context) => GetBuilder<HomePageController>(` | Updated / moved state |
| [lib/module_app/screens/login_screen.dart](../lib/module_app/screens/login_screen.dart) | `27`, `Widget build(BuildContext context) => GetBuilder<LoginScreenController>(` | Updated / moved state |
| [lib/module_app/screens/messages_screen.dart](../lib/module_app/screens/messages_screen.dart) | `144`, `Widget build(BuildContext context) => GetBuilder<MessagesPageController>(` | Updated / moved state |
| [lib/module_app/screens/notification_product_page.dart](../lib/module_app/screens/notification_product_page.dart) | `35`, `GetBuilder<NotificationProductPageController>(` | Updated / moved state |
| [lib/module_app/screens/product_details_screen.dart](../lib/module_app/screens/product_details_screen.dart) | `108`, `GetBuilder<ProductDetailsScreenController>(` | Updated / moved state |
| [lib/module_app/screens/products_screen.dart](../lib/module_app/screens/products_screen.dart) | `100`, `Widget build(BuildContext context) => GetBuilder<ProductsScreenController>(` | Updated / moved state |
| [lib/module_app/screens/profile_details_pages.dart](../lib/module_app/screens/profile_details_pages.dart) | `54`, `GetBuilder<PersonalInformationPageController>(` | Updated / moved state |
| [lib/module_app/screens/profile_page.dart](../lib/module_app/screens/profile_page.dart) | `63`, `Widget build(BuildContext context) => GetBuilder<ProfilePageController>(` | Updated / moved state |
| [lib/module_app/screens/profile_setup_screen.dart](../lib/module_app/screens/profile_setup_screen.dart) | `27`, `GetBuilder<ProfileSetupScreenController>(` | Updated / moved state |
| [lib/module_app/screens/search_page.dart](../lib/module_app/screens/search_page.dart) | `58`, `Widget build(BuildContext context) => GetBuilder<SearchPageController>(` | Updated / moved state |
| [lib/module_app/screens/seller_add_product_page.dart](../lib/module_app/screens/seller_add_product_page.dart) | `59`, `GetBuilder<SellerAddProductPageController>(` | Updated / moved state |
| [lib/module_app/screens/seller_application_form.dart](../lib/module_app/screens/seller_application_form.dart) | `40`, `GetBuilder<SellerApplicationFormController>(` | Updated / moved state |
| [lib/module_app/screens/seller_bundle_form.dart](../lib/module_app/screens/seller_bundle_form.dart) | `38`, `Widget build(BuildContext context) => GetBuilder<SellerBundleFormController>(` | Updated / moved state |
| [lib/module_app/screens/seller_dashboard_page.dart](../lib/module_app/screens/seller_dashboard_page.dart) | `75`, `return GetBuilder<SellerDashboardPageController>(` | Updated / moved state |
| [lib/module_app/screens/seller_demo_bundle_page.dart](../lib/module_app/screens/seller_demo_bundle_page.dart) | `58`, `GetBuilder<SellerDemoBundlePageController>(` | Updated / moved state |
| [lib/module_app/screens/seller_workspace_content.dart](../lib/module_app/screens/seller_workspace_content.dart) | `84`, `GetBuilder<SellerWorkspaceContentController>(` | Updated / moved state |
| [lib/module_app/screens/service_details_screen.dart](../lib/module_app/screens/service_details_screen.dart) | `29`, `GetBuilder<ServiceDetailsScreenController>(` | Updated / moved state |
| [lib/module_app/screens/services_screen.dart](../lib/module_app/screens/services_screen.dart) | `27`, `Widget build(BuildContext context) => GetBuilder<ServicesPageController>(` | Updated / moved state |
| [lib/module_app/screens/signup_screen.dart](../lib/module_app/screens/signup_screen.dart) | `26`, `Widget build(BuildContext context) => GetBuilder<SignUpScreenController>(` | Updated / moved state |
| [lib/module_app/screens/startup_gate.dart](../lib/module_app/screens/startup_gate.dart) | `1`, `import 'package:flutter/material.dart';` | Updated / moved state |
| [lib/module_app/services/cart_service.dart](../lib/module_app/services/cart_service.dart) | `5`, `typedef CartService = CartController;` | Updated / moved state |
| [lib/module_app/services/chat_service.dart](../lib/module_app/services/chat_service.dart) | `5`, `typedef ChatService = ChatController;` | Updated / moved state |
| [lib/module_app/services/checkout_validation.dart](../lib/module_app/services/checkout_validation.dart) | `5`, `typedef CheckoutValidation = CheckoutQuoteController;` | Updated / moved state |
| [lib/module_app/services/favorite_service.dart](../lib/module_app/services/favorite_service.dart) | `5`, `typedef FavoriteService = FavoritesController;` | Updated / moved state |
| [lib/module_app/services/push_notification_service.dart](../lib/module_app/services/push_notification_service.dart) | `5`, `typedef PushNotificationService = PushNotificationController;` | Updated / moved state |
| [lib/module_app/services/theme_service.dart](../lib/module_app/services/theme_service.dart) | `5`, `typedef ThemeService = ThemeController;` | Updated / moved state |
| [lib/module_app/session/session_service.dart](../lib/module_app/session/session_service.dart) | `6`, `abstract final class SessionService {` | Updated / moved state |
| [lib/module_app/utils/local_autocomplete.dart](../lib/module_app/utils/local_autocomplete.dart) | `1`, `/// Client-side autocomplete / autosuggest — no API required.` | Updated / moved state |
| [lib/module_app/widgets/add_to_cart_feedback.dart](../lib/module_app/widgets/add_to_cart_feedback.dart) | `90`, `Widget build(BuildContext context) => GetBuilder<_AddToCartOverlayController>(` | Updated / moved state |
| [lib/module_app/widgets/cart_icon_button.dart](../lib/module_app/widgets/cart_icon_button.dart) | `34`, `return GetBuilder<CartController>(` | Updated / moved state |
| [lib/module_app/widgets/checkout_progress_tracker.dart](../lib/module_app/widgets/checkout_progress_tracker.dart) | `1`, `import 'package:flutter/material.dart';` | Updated / moved state |
| [lib/module_app/widgets/facilities/booking_time_dialog.dart](../lib/module_app/widgets/facilities/booking_time_dialog.dart) | `33`, `Widget build(BuildContext context) => GetBuilder<BookingTimeDialogController>(` | Updated / moved state |
| [lib/module_app/widgets/facilities/booking_widgets.dart](../lib/module_app/widgets/facilities/booking_widgets.dart) | `739`, `final chat = ChatController.instance;` | Updated / moved state |
| [lib/module_app/widgets/home/campus_home_banners.dart](../lib/module_app/widgets/home/campus_home_banners.dart) | `38`, `Widget build(BuildContext context) => GetBuilder<CampusHomeBannersController>(` | Updated / moved state |
| [lib/module_app/widgets/home/home_preview_cards.dart](../lib/module_app/widgets/home/home_preview_cards.dart) | `131`, `final user = await SessionController.instance.loadUser();` | Updated / moved state |
| [lib/module_app/widgets/marketplace/favorite_heart_button.dart](../lib/module_app/widgets/marketplace/favorite_heart_button.dart) | `1`, `import 'package:flutter/material.dart';` | Updated / moved state |
| [lib/module_app/widgets/marketplace/favorite_like_burst.dart](../lib/module_app/widgets/marketplace/favorite_like_burst.dart) | `35`, `Widget build(BuildContext context) => GetBuilder<FavoriteLikeBurstController>(` | Updated / moved state |
| [lib/module_app/widgets/marketplace/marketplace_category_bar.dart](../lib/module_app/widgets/marketplace/marketplace_category_bar.dart) | `50`, `GetBuilder<MarketplaceCategoryBarController>(` | Updated / moved state |
| [lib/module_app/widgets/marketplace/marketplace_filter_sheet.dart](../lib/module_app/widgets/marketplace/marketplace_filter_sheet.dart) | `57`, `GetBuilder<MarketplaceFilterSheetController>(` | Updated / moved state |
| [lib/module_app/widgets/marketplace/product_card.dart](../lib/module_app/widgets/marketplace/product_card.dart) | `69`, `Widget build(BuildContext context) => GetBuilder<ProductCardController>(` | Updated / moved state |
| [lib/module_app/widgets/navigation/seller_drawer.dart](../lib/module_app/widgets/navigation/seller_drawer.dart) | `121`, `await ChatController.instance.disconnect();` | Updated / moved state |
| [lib/module_app/widgets/notification_permission_sheet.dart](../lib/module_app/widgets/notification_permission_sheet.dart) | `27`, `GetBuilder<NotificationPermissionSheetController>(` | Updated / moved state |
| [lib/module_app/widgets/order_result_views.dart](../lib/module_app/widgets/order_result_views.dart) | `1`, `import 'package:flutter/material.dart';` | Updated / moved state |
| [lib/module_app/widgets/order_summary_widgets.dart](../lib/module_app/widgets/order_summary_widgets.dart) | `184`, `GetBuilder<CheckoutRoundQtyButtonController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/product_inventory_fields.dart](../lib/module_app/widgets/seller/product_inventory_fields.dart) | `257`, `GetBuilder<ProductInventorySelectorController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/product_option_group_sheet.dart](../lib/module_app/widgets/seller/product_option_group_sheet.dart) | `82`, `Widget build(BuildContext context) => GetBuilder<_OptionGroupSheetController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/seller_bundle_card.dart](../lib/module_app/widgets/seller/seller_bundle_card.dart) | `55`, `Widget build(BuildContext context) => GetBuilder<SellerBundleCardController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/seller_bundle_carousel.dart](../lib/module_app/widgets/seller/seller_bundle_carousel.dart) | `42`, `GetBuilder<SellerBundleCarouselController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/seller_recent_orders.dart](../lib/module_app/widgets/seller/seller_recent_orders.dart) | `36`, `GetBuilder<SellerRecentOrdersController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/seller_sales_trend.dart](../lib/module_app/widgets/seller/seller_sales_trend.dart) | `24`, `Widget build(BuildContext context) => GetBuilder<SellerSalesTrendController>(` | Updated / moved state |
| [lib/module_app/widgets/seller/seller_shop_card.dart](../lib/module_app/widgets/seller/seller_shop_card.dart) | `54`, `return GetBuilder<SellerShopCardController>(` | Updated / moved state |
| [test/getx_controllers_test.dart](../test/getx_controllers_test.dart) | `24`, `Four GetX migration regression tests` | Added |
