import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../catalog/domain/entities/catalog_entities.dart';
import '../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../cart/presentation/cubit/cart_cubit.dart';
import '../../addresses/domain/entities/customer_address.dart';
import '../../addresses/presentation/address_picker_page.dart';
import '../../addresses/presentation/cubit/address_cubit.dart';
import '../../auth/presentation/auth_page.dart';
import '../../auth/presentation/cubit/auth_cubit.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';
import 'restaurant_menu_page.dart';

class CustomerHomePage extends StatefulWidget {
  const CustomerHomePage({super.key});

  @override
  State<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends State<CustomerHomePage> {
  String _category = 'الكل';
  String _query = '';
  bool _openOnly = false;
  String _sort = 'الأقرب والأسرع';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        return switch (state) {
          CatalogInitial() ||
          CatalogLoading() => const Center(child: CircularProgressIndicator()),
          CatalogEmpty() => const Center(child: Text('لسه مفيش مطاعم متاحة')),
          CatalogError(:final failure) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(failure.message, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => context.read<CatalogCubit>().load(),
                    child: const Text('حاول تاني'),
                  ),
                ],
              ),
            ),
          ),
          CatalogLoaded(:final catalog) => _buildLoaded(context, catalog),
        };
      },
    );
  }

  Widget _buildLoaded(BuildContext context, Catalog catalog) {
    final approvedRestaurants = catalog.restaurants
        .where((r) => r.isApproved)
        .toList();
    final categories = [
      'الكل',
      ...{for (final r in approvedRestaurants) r.category},
    ];
    final restaurants = approvedRestaurants.where((restaurant) {
      final matchesCategory =
          _category == 'الكل' || restaurant.category == _category;
      final matchesQuery =
          _query.isEmpty ||
          restaurant.name.contains(_query) ||
          restaurant.description.contains(_query) ||
          catalog
              .menuFor(restaurant.id)
              .any((item) => item.name.contains(_query));
      return matchesCategory &&
          matchesQuery &&
          (!_openOnly || restaurant.isOpen);
    }).toList();
    restaurants.sort((a, b) {
      return switch (_sort) {
        'الأعلى تقييمًا' => b.rating.compareTo(a.rating),
        'أقل رسوم توصيل' => a.deliveryFeePiasters.compareTo(
          b.deliveryFeePiasters,
        ),
        _ =>
          (int.tryParse(a.estimatedMinutes.split('-').first.trim()) ?? 999)
              .compareTo(
                int.tryParse(b.estimatedMinutes.split('-').first.trim()) ?? 999,
              ),
      };
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BlocBuilder<AddressCubit, AddressState>(
              builder: (context, addressState) {
                final selected = switch (addressState) {
                  AddressLoaded(:final selectedAddress) => selectedAddress,
                  _ => null,
                };
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _showAddressSelector,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'هنوصل فين؟',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                selected == null
                                    ? AppConstants.serviceArea
                                    : '${selected.label} · ${selected.areaName}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.green,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              color: AppColors.green,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            IconButton.filledTonal(
              onPressed: () => _showMessage(
                'الإشعارات هتوصلك هنا أول ما يبقى في تحديث لطلبك',
              ),
              icon: const Badge(
                smallSize: 9,
                child: Icon(Icons.notifications_none),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: (value) => setState(() => _query = value.trim()),
          decoration: const InputDecoration(
            hintText: 'نفسك في إيه النهارده؟',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'جوعان؟ عندنا الحل',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'مطاعم البلد ومنيوهاتها وعروضها في مكان واحد، والتوصيل من المطعم نفسه.',
                style: TextStyle(color: Color(0xFFDCFCE7), height: 1.65),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: approvedRestaurants.isEmpty
                    ? null
                    : () => _openRestaurant(catalog, approvedRestaurants.first),
                style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
                child: const Text('اطلب دلوقتي'),
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'تاكل إيه؟', actionLabel: 'كل التصنيفات'),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = categories[index];
              return ChoiceChip(
                label: Text(category),
                selected: _category == category,
                onSelected: (_) => setState(() => _category = category),
                selectedColor: AppColors.orange,
                labelStyle: TextStyle(
                  color: _category == category ? Colors.white : AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
                showCheckmark: false,
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('مفتوح دلوقتي'),
              selected: _openOnly,
              onSelected: (value) => setState(() => _openOnly = value),
            ),
            for (final sort in [
              'الأقرب والأسرع',
              'الأعلى تقييمًا',
              'أقل رسوم توصيل',
            ])
              ChoiceChip(
                label: Text(sort),
                selected: _sort == sort,
                onSelected: (_) => setState(() => _sort = sort),
              ),
          ],
        ),
        const SectionTitle(title: 'مطاعم البلد'),
        if (restaurants.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'مش لاقيين مطاعم بالاسم ده. جرّب كلمة تانية أو شوف كل المطاعم.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.7),
              ),
            ),
          )
        else
          ...restaurants.map(
            (restaurant) => Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: _RestaurantCard(
                restaurant: restaurant,
                onTap: () => _openRestaurant(catalog, restaurant),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showAddressSelector() async {
    final user = context.read<AuthCubit>().currentUser;
    if (user == null) {
      final signedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: const AuthPage(title: 'سجل دخول عشان تحفظ عنوانك'),
          ),
        ),
      );
      if (!mounted || signedIn != true) return;
    }
    await context.read<AddressCubit>().load(silent: true);
    if (!mounted) return;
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
                final selectedId = switch (state) {
                  AddressLoaded(:final selectedAddress) => selectedAddress?.id,
                  _ => null,
                };
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اختار عنوان التوصيل',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'العنوان اللي تختاره هيتعبى تلقائيًا في الطلب الجاي.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    if (addresses.isEmpty)
                      const Text('لسه ما حفظتش عنوان. ضيف عنوانك مرة واحدة.'),
                    ...addresses.map(
                      (address) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          address.id == selectedId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: AppColors.green,
                        ),
                        title: Text(
                          address.isDefault
                              ? '${address.label} · الأساسي'
                              : address.label,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        subtitle: Text(
                          '${address.displayAddress}\n${address.phone}',
                        ),
                        isThreeLine: true,
                        onTap: () {
                          context.read<AddressCubit>().select(address.id);
                          Navigator.pop(sheetContext);
                          _showMessage('هنوصل على عنوان ${address.label}');
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => _addAddress(sheetContext),
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('إضافة عنوان آخر'),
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

  Future<void> _addAddress(BuildContext sheetContext) async {
    final result = await Navigator.of(context).push<AddressPickerResult>(
      MaterialPageRoute(builder: (_) => const AddressPickerPage()),
    );
    if (!mounted || result == null) return;
    final user = context.read<AuthCubit>().currentUser;
    if (user == null) return;
    var phone = user.phone?.trim() ?? '';
    if (phone.length < 11) {
      phone = await _askPhone() ?? '';
      if (!mounted || phone.length < 11) return;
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
    if (!mounted) return;
    if (saved != null && sheetContext.mounted) Navigator.pop(sheetContext);
    _showMessage(
      saved == null ? 'معرفناش نحفظ العنوان، جرّب تاني' : 'تم حفظ العنوان',
    );
  }

  Future<String?> _askPhone() async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('رقم هاتف التوصيل'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'رقم الهاتف'),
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
    return submitted == true ? controller.text.trim() : null;
  }

  void _openRestaurant(Catalog catalog, Restaurant restaurant) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: context.read<CartCubit>()),
            BlocProvider.value(value: context.read<OrdersCubit>()),
            BlocProvider.value(value: context.read<AuthCubit>()),
            BlocProvider.value(value: context.read<AddressCubit>()),
          ],
          child: RestaurantMenuPage(
            restaurant: restaurant,
            items: catalog.menuFor(restaurant.id),
          ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard({required this.restaurant, required this.onTap});

  final Restaurant restaurant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final headerColor = switch (restaurant.category) {
      'مشويات' => const Color(0xFF9A3412),
      'كريب' => const Color(0xFF365314),
      'كشري' => const Color(0xFF854D0E),
      _ => const Color(0xFF7F1D1D),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 128,
              color: headerColor,
              padding: const EdgeInsets.all(15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    restaurant.category,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  StatusChip(
                    label: restaurant.isOpen
                        ? 'مفتوح دلوقتي'
                        : 'مقفل — ${restaurant.openingLabel ?? ''}',
                    tone: restaurant.isOpen
                        ? StatusTone.success
                        : StatusTone.danger,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              restaurant.name,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              restaurant.description,
                              style: const TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (restaurant.offerLabel != null)
                        StatusChip(
                          label: restaurant.offerLabel!,
                          tone: StatusTone.warning,
                        ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 14,
                    runSpacing: 7,
                    children: [
                      Text(
                        '★ ${restaurant.rating} (${restaurant.ratingCount})',
                      ),
                      Text('◷ ${restaurant.estimatedMinutes}'),
                      Text(
                        'توصيل ${Money.format(restaurant.deliveryFeePiasters)}',
                      ),
                      Text(
                        'حد أدنى ${Money.format(restaurant.minimumOrderPiasters)}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
