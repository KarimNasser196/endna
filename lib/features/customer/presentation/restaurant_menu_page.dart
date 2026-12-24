import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../catalog/domain/entities/catalog_entities.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../cart/domain/entities/cart.dart';
import '../../addresses/presentation/cubit/address_cubit.dart';
import '../../auth/presentation/cubit/auth_cubit.dart';
import '../../cart/presentation/cubit/cart_cubit.dart';
import 'checkout_page.dart';

class RestaurantMenuPage extends StatelessWidget {
  const RestaurantMenuPage({
    super.key,
    required this.restaurant,
    required this.items,
  });

  final Restaurant restaurant;
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(restaurant.name),
            Text(
              '★ ${restaurant.rating} · توصيل ${Money.format(restaurant.deliveryFeePiasters)} · ${restaurant.estimatedMinutes}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          EndnaAlert(
            title: restaurant.isOpen
                ? 'المطعم مفتوح وبيستقبل طلبات'
                : 'المطعم مقفل دلوقتي',
            message: restaurant.isOpen
                ? 'الدفع كاش عند الاستلام أو تحويل محفظة لرقم المطعم.'
                : 'تقدر تشوف المنيو، والطلب هيفتح ${restaurant.openingLabel ?? 'قريبًا'}.',
            tone: restaurant.isOpen ? StatusTone.success : StatusTone.warning,
            icon: restaurant.isOpen ? Icons.storefront : Icons.schedule,
          ),
          const SectionTitle(title: 'المنيو'),
          if (items.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'منيو المطعم ده لسه بيجهز.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _MenuItemCard(
                  item: item,
                  enabled: restaurant.isOpen && item.isAvailable,
                  onAdd: () => _addItem(context, item),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: BlocBuilder<CartCubit, Cart>(
        builder: (context, state) {
          if (state.isEmpty || state.restaurant?.id != restaurant.id) {
            return const SizedBox.shrink();
          }
          return SafeArea(
            minimum: const EdgeInsets.all(16),
            child: FilledButton(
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('السلة · ${state.itemCount} صنف'),
                  Text(Money.format(state.totalPiasters)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addItem(BuildContext context, MenuItem item) async {
    final cubit = context.read<CartCubit>();
    final conflict = cubit.addItem(restaurant, item);
    if (conflict == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('اتضاف ${item.name} للسلة')));
      return;
    }

    final replace = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('السلة فيها طلب من مطعم تاني'),
        content: const Text('تفضي السلة الحالية وتبدأ طلب جديد من هنا؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('لا، خليها'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('فضي وابدأ من هنا'),
          ),
        ],
      ),
    );

    if (replace == true) {
      cubit.replaceCart(restaurant, item);
    }
  }
}

class _MenuItemCard extends StatelessWidget {
  const _MenuItemCard({
    required this.item,
    required this.enabled,
    required this.onAdd,
  });

  final MenuItem item;
  final bool enabled;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: item.isAvailable ? 1 : 0.62,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  item.name.characters.first,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                            children: [
                              TextSpan(
                                text: Money.format(item.effectivePricePiasters),
                              ),
                              if (item.discountPricePiasters != null)
                                TextSpan(
                                  text: '  ${Money.format(item.pricePiasters)}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontWeight: FontWeight.w500,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!item.isAvailable)
                          const StatusChip(
                            label: 'خلص النهارده',
                            tone: StatusTone.danger,
                          )
                        else
                          FilledButton(
                            onPressed: enabled ? onAdd : null,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(82, 42),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            child: const Text('ضيف +'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
