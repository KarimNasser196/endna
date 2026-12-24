import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/money.dart';
import '../../auth/presentation/auth_page.dart';
import '../../auth/presentation/cubit/auth_cubit.dart';
import '../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../cart/domain/entities/cart.dart';
import '../../cart/presentation/cubit/cart_cubit.dart';
import 'checkout_page.dart';
import 'customer_home_page.dart';
import 'order_tracking_page.dart';
import 'restaurant_menu_page.dart';

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const CustomerHomePage(),
      const _CustomerOrdersPage(),
      const _CustomerOffersPage(),
      const _CustomerAccountPage(),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: pages),
      ),
      floatingActionButton: BlocBuilder<CartCubit, Cart>(
        builder: (context, state) {
          if (state.isEmpty || _index != 0) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: context.read<CartCubit>()),
                    BlocProvider.value(value: context.read<OrdersCubit>()),
                    BlocProvider.value(value: context.read<AuthCubit>()),
                  ],
                  child: const CheckoutPage(),
                ),
              ),
            ),
            icon: const Icon(Icons.shopping_basket_outlined),
            label: Text(
              'السلة · ${state.itemCount} · ${Money.format(state.totalPiasters)}',
            ),
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Badge(smallSize: 9, child: Icon(Icons.receipt_long_outlined)),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'طلباتي',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_offer_outlined),
            selectedIcon: Icon(Icons.local_offer),
            label: 'العروض',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

class _CustomerOrdersPage extends StatelessWidget {
  const _CustomerOrdersPage();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrdersCubit, OrdersState>(
      builder: (context, state) {
        return switch (state) {
          OrdersInitial() ||
          OrdersLoading() => const Center(child: CircularProgressIndicator()),
          OrdersEmpty() => const Center(child: Text('لسه ما طلبتش حاجة')),
          OrdersError(:final failure) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(failure.message, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => context.read<OrdersCubit>().load(),
                    child: const Text('حاول تاني'),
                  ),
                ],
              ),
            ),
          ),
          OrdersLoaded(:final orders) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              const Text(
                'طلباتي',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 16),
              ...orders.map(
                (order) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(
                        order.restaurant.name,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(
                        '#${order.orderNumber} · ${order.items.map((item) => item.item.name).join(' + ')}',
                      ),
                      trailing: StatusChip(
                        label: order.status.label,
                        tone: order.status == OrderStatus.delivered
                            ? StatusTone.success
                            : StatusTone.warning,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => BlocProvider.value(
                            value: context.read<OrdersCubit>(),
                            child: OrderTrackingPage(order: order),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        };
      },
    );
  }
}

class _CustomerOffersPage extends StatelessWidget {
  const _CustomerOffersPage();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        return switch (state) {
          CatalogInitial() ||
          CatalogLoading() => const Center(child: CircularProgressIndicator()),
          CatalogEmpty() => const Center(child: Text('مفيش عروض دلوقتي')),
          CatalogError(:final failure) => Center(child: Text(failure.message)),
          CatalogLoaded(:final catalog) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              const Text(
                'عروض عندنا',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 16),
              ...catalog.restaurants
                  .where((restaurant) => restaurant.offerLabel != null)
                  .map(
                    (restaurant) => Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(17),
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFACC15),
                            foregroundColor: Color(0xFF713F12),
                            child: Icon(Icons.local_offer),
                          ),
                          title: Text(
                            restaurant.offerLabel!,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          subtitle: Text(restaurant.name),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MultiBlocProvider(
                                providers: [
                                  BlocProvider.value(
                                    value: context.read<CartCubit>(),
                                  ),
                                  BlocProvider.value(
                                    value: context.read<OrdersCubit>(),
                                  ),
                                ],
                                child: RestaurantMenuPage(
                                  restaurant: restaurant,
                                  items: catalog.menuFor(restaurant.id),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        };
      },
    );
  }
}

class _CustomerAccountPage extends StatelessWidget {
  const _CustomerAccountPage();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        final user = switch (state) {
          AuthAuthenticated(:final user) => user,
          _ => null,
        };
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            const Text(
              'حسابي',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const EndnaLogo(size: 68),
                    const SizedBox(height: 14),
                    Text(
                      user?.fullName.isNotEmpty == true
                          ? user!.fullName
                          : 'زائر عندنا',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user == null
                          ? 'سجل دخول عشان تطلب وتتابع طلباتك'
                          : '${user.phone ?? user.email} · إنشاص الرمل',
                      style: const TextStyle(color: Color(0xFF78716C)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  _accountTile(Icons.location_on_outlined, 'عناويني'),
                  _accountTile(Icons.notifications_outlined, 'الإشعارات'),
                  _accountTile(
                    Icons.support_agent_outlined,
                    'المساعدة والشكاوى',
                  ),
                  _accountTile(
                    Icons.account_balance_wallet_outlined,
                    'سياسة الدفع والاسترداد',
                  ),
                  _accountTile(Icons.privacy_tip_outlined, 'الشروط والخصوصية'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (user == null)
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) => BlocProvider.value(
                      value: context.read<AuthCubit>(),
                      child: const AuthPage(),
                    ),
                  ),
                ),
                child: const Text('تسجيل دخول / إنشاء حساب'),
              )
            else
              OutlinedButton(
                onPressed: () => context.read<AuthCubit>().signOut(),
                child: const Text('تسجيل خروج'),
              ),
          ],
        );
      },
    );
  }

  Widget _accountTile(IconData icon, String title) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.chevron_left),
    );
  }
}
