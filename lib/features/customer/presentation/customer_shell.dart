import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/money.dart';
import '../../auth/presentation/auth_page.dart';
import '../../addresses/domain/entities/customer_address.dart';
import '../../addresses/presentation/address_picker_page.dart';
import '../../addresses/presentation/cubit/address_cubit.dart';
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
                    BlocProvider.value(value: context.read<AddressCubit>()),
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

class _CustomerOrdersPage extends StatefulWidget {
  const _CustomerOrdersPage();

  @override
  State<_CustomerOrdersPage> createState() => _CustomerOrdersPageState();
}

class _CustomerOrdersPageState extends State<_CustomerOrdersPage> {
  bool _activeOnly = true;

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
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('نشطة')),
                  ButtonSegment(value: false, label: Text('سابقة')),
                ],
                selected: {_activeOnly},
                onSelectionChanged: (value) =>
                    setState(() => _activeOnly = value.first),
              ),
              const SizedBox(height: 14),
              if (orders
                  .where(
                    (order) =>
                        _activeOnly ==
                        !const {
                          OrderStatus.delivered,
                          OrderStatus.cancelled,
                          OrderStatus.rejected,
                          OrderStatus.expired,
                          OrderStatus.failedDelivery,
                        }.contains(order.status),
                  )
                  .isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'مفيش طلبات في القسم ده دلوقتي.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ...orders
                  .where(
                    (order) =>
                        _activeOnly ==
                        !const {
                          OrderStatus.delivered,
                          OrderStatus.cancelled,
                          OrderStatus.rejected,
                          OrderStatus.expired,
                          OrderStatus.failedDelivery,
                        }.contains(order.status),
                  )
                  .map(
                    (order) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          leading: FoodImage(
                            imageUrl: order.restaurant.imageUrl,
                            category: order.restaurant.category,
                            name: order.restaurant.name,
                            height: 64,
                            width: 64,
                            borderRadius: 16,
                          ),
                          title: Text(
                            order.restaurant.name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          subtitle: Text(
                            '#${order.orderNumber} · ${order.items.map((item) => '${item.quantity} × ${item.item.name}').join('، ')}\n${order.paymentStatus.label} · ${Money.format(order.totalPiasters)}',
                          ),
                          isThreeLine: true,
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
                                  BlocProvider.value(
                                    value: context.read<AuthCubit>(),
                                  ),
                                  BlocProvider.value(
                                    value: context.read<AddressCubit>(),
                                  ),
                                ],
                                child: RestaurantMenuPage(
                                  restaurant: restaurant,
                                  items: catalog.menuFor(restaurant.id),
                                  reviews: catalog.reviewsFor(restaurant.id),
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
                  _accountTile(
                    Icons.location_on_outlined,
                    'عناويني',
                    onTap: user == null
                        ? null
                        : () => _showAddresses(context, user),
                  ),
                  _accountTile(
                    Icons.notifications_outlined,
                    'الإشعارات',
                    onTap: () => _showInfo(
                      context,
                      'الإشعارات',
                      'هنبعتلك إشعار مع كل تغيير مهم في طلبك. تقدر تتحكم في إذن الإشعارات من إعدادات الهاتف.',
                    ),
                  ),
                  _accountTile(
                    Icons.support_agent_outlined,
                    'المساعدة والشكاوى',
                    onTap: () => _showInfo(
                      context,
                      'المساعدة والشكاوى',
                      'افتح الطلب من «طلباتي» واضغط «مساعدة / شكوى»، أو اتصل بالمطعم من صفحة تتبع الطلب.',
                    ),
                  ),
                  _accountTile(
                    Icons.account_balance_wallet_outlined,
                    'سياسة الدفع والاسترداد',
                    onTap: () => _showInfo(
                      context,
                      'سياسة الدفع والاسترداد',
                      'الدفع بالمحفظة بيروح للمطعم مباشرة. لو الطلب اتلغى أو اترفض بعد الدفع، المطعم يرجع المبلغ لرقم المحفظة اللي حوّلت منه، وهنطلب منك تأكيد الاستلام.',
                    ),
                  ),
                  _accountTile(
                    Icons.privacy_tip_outlined,
                    'الشروط والخصوصية',
                    onTap: () => _showInfo(
                      context,
                      'الشروط والخصوصية',
                      'بنستخدم اسمك ورقمك وعنوانك وموقعك فقط لتنفيذ الطلب والتوصيل والدعم. المطعم يشوف بيانات الطلب اللي محتاجها للتوصيل.',
                    ),
                  ),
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
            else ...[
              OutlinedButton.icon(
                onPressed: () => _editProfile(context, user),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('تعديل الاسم ورقم الموبايل'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => context.read<AuthCubit>().signOut(),
                child: const Text('تسجيل خروج'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => _requestDeletion(context),
                child: const Text(
                  'طلب حذف الحساب والبيانات',
                  style: TextStyle(color: Color(0xFFDC2626)),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  void _showInfo(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(height: 1.7)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('تمام'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddresses(BuildContext context, dynamic user) async {
    await context.read<AddressCubit>().load(silent: true);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => BlocProvider.value(
        value: context.read<AddressCubit>(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: BlocBuilder<AddressCubit, AddressState>(
              builder: (context, state) {
                final addresses = switch (state) {
                  AddressLoaded(:final addresses) => addresses,
                  _ => const <CustomerAddress>[],
                };
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'عناويني',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (addresses.isEmpty) const Text('لسه ما حفظتش عنوان.'),
                    ...addresses.map(
                      (address) => ListTile(
                        onTap: () {
                          context.read<AddressCubit>().select(address.id);
                          Navigator.pop(sheetContext);
                        },
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(
                          address.isDefault
                              ? '${address.label} · الأساسي'
                              : address.label,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        subtitle: Text(address.displayAddress),
                        trailing: IconButton(
                          tooltip: 'حذف العنوان',
                          onPressed: address.id == null
                              ? null
                              : () => context.read<AddressCubit>().delete(
                                  address.id!,
                                ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () async {
                        final result = await Navigator.of(context)
                            .push<AddressPickerResult>(
                              MaterialPageRoute(
                                builder: (_) => const AddressPickerPage(),
                              ),
                            );
                        if (result == null || !context.mounted) return;
                        var phone = (user.phone as String?)?.trim() ?? '';
                        if (phone.length < 11) {
                          final controller = TextEditingController();
                          final submitted = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('رقم هاتف التوصيل'),
                              content: TextField(
                                controller: controller,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'رقم الهاتف',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, false),
                                  child: const Text('إلغاء'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, true),
                                  child: const Text('حفظ'),
                                ),
                              ],
                            ),
                          );
                          if (submitted != true || !context.mounted) return;
                          phone = controller.text.trim();
                        }
                        final saved = await context.read<AddressCubit>().save(
                          CustomerAddress(
                            label: result.label,
                            recipientName: user.fullName,
                            phone: phone,
                            areaName: result.areaName,
                            address: result.address,
                            landmark: result.landmark,
                            latitude: result.latitude,
                            longitude: result.longitude,
                            isDefault: result.isDefault,
                          ),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              saved == null
                                  ? 'معرفناش نحفظ العنوان، جرّب تاني'
                                  : 'تم حفظ العنوان',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('إضافة عنوان جديد'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context, dynamic user) async {
    final nameController = TextEditingController(text: user.fullName);
    final phoneController = TextEditingController(text: user.phone ?? '');
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('بياناتي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الموبايل'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (submitted != true || !context.mounted) return;
    final failure = await context.read<AuthCubit>().updateProfile(
      fullName: nameController.text.trim(),
      phone: phoneController.text.trim(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failure?.message ?? 'تم حفظ بياناتك')),
    );
  }

  Future<void> _requestDeletion(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('طلب حذف الحساب؟'),
        content: const Text(
          'هنسجل طلب حذف حسابك وبياناتك ويراجعه الأدمن. الطلبات والعمليات المالية السابقة ممكن تفضل محفوظة بالقدر اللازم للتشغيل والمحاسبة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إرسال طلب الحذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final failure = await context.read<AuthCubit>().requestAccountDeletion(
      'طلب من تطبيق العميل',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failure?.message ?? 'تم تسجيل طلب حذف الحساب')),
    );
  }

  Widget _accountTile(IconData icon, String title, {VoidCallback? onTap}) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.chevron_left),
    );
  }
}
