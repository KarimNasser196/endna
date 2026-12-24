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

class RestaurantMenuPage extends StatefulWidget {
  const RestaurantMenuPage({
    super.key,
    required this.restaurant,
    required this.items,
    this.reviews = const [],
  });

  final Restaurant restaurant;
  final List<MenuItem> items;
  final List<RestaurantReview> reviews;

  @override
  State<RestaurantMenuPage> createState() => _RestaurantMenuPageState();
}

class _RestaurantMenuPageState extends State<RestaurantMenuPage> {
  String _category = 'الكل';

  Restaurant get restaurant => widget.restaurant;
  List<MenuItem> get items => widget.items;
  List<RestaurantReview> get reviews => widget.reviews;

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
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                FoodImage(
                  imageUrl: restaurant.imageUrl,
                  category: restaurant.category,
                  name: restaurant.name,
                  height: 220,
                  width: double.infinity,
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: StatusChip(
                    label: restaurant.isOpen ? 'مفتوح دلوقتي' : 'مقفل دلوقتي',
                    tone: restaurant.isOpen
                        ? StatusTone.success
                        : StatusTone.danger,
                  ),
                ),
                if (restaurant.offerLabel != null)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: StatusChip(
                      label: restaurant.offerLabel!,
                      tone: StatusTone.warning,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          restaurant.name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                      RatingStars(rating: restaurant.rating),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    restaurant.description,
                    style: const TextStyle(color: AppColors.muted, height: 1.6),
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 14,
                    runSpacing: 7,
                    children: [
                      Text(
                        restaurant.ratingCount == 0
                            ? 'لسه جديد ومستني أول تقييم'
                            : '${restaurant.rating.toStringAsFixed(1)} من 5 · ${restaurant.ratingCount} تقييم',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      Text('◷ ${restaurant.estimatedMinutes}'),
                      Text(
                        'توصيل ${Money.format(restaurant.deliveryFeePiasters)}',
                      ),
                      Text(
                        'حد أدنى ${Money.format(restaurant.minimumOrderPiasters)}',
                      ),
                      if (restaurant.openingLabel != null)
                        Text('المواعيد ${restaurant.openingLabel}'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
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
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 1 + items.map((item) => item.category).toSet().length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final categories = [
                  'الكل',
                  ...items
                      .where(
                        (item) =>
                            _category == 'الكل' || item.category == _category,
                      )
                      .map((item) => item.category)
                      .toSet(),
                ];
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
            ...items
                .where(
                  (item) => _category == 'الكل' || item.category == _category,
                )
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _MenuItemCard(
                      item: item,
                      enabled: restaurant.isOpen && item.isAvailable,
                      onAdd: () => _addItem(context, item),
                    ),
                  ),
                ),
          const SectionTitle(title: 'تقييمات أهل البلد'),
          if (reviews.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'لسه مفيش تقييمات مكتوبة للمطعم ده. أول طلب يوصل يقدر يقيّم ويقول رأيه هنا.',
                  style: TextStyle(height: 1.7),
                ),
              ),
            )
          else
            ...reviews
                .take(10)
                .map(
                  (review) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'عميل من عندنا',
                                  style: TextStyle(fontWeight: FontWeight.w900),
                                ),
                                RatingStars(
                                  rating: review.rating.toDouble(),
                                  size: 16,
                                ),
                              ],
                            ),
                            if (review.comment.trim().isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Text(
                                review.comment,
                                style: const TextStyle(height: 1.65),
                              ),
                            ],
                          ],
                        ),
                      ),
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
              FoodImage(
                imageUrl: item.imageUrl,
                category: item.category,
                name: item.name,
                height: 96,
                width: 96,
                borderRadius: 18,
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
                    const SizedBox(height: 3),
                    Text(
                      item.category,
                      style: const TextStyle(
                        color: AppColors.orangeDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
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
                          BlocBuilder<CartCubit, Cart>(
                            builder: (context, cart) {
                              final quantity = cart.items
                                  .where((entry) => entry.item.id == item.id)
                                  .map((entry) => entry.quantity)
                                  .firstOrNull;
                              if (quantity == null) {
                                return FilledButton(
                                  onPressed: enabled ? onAdd : null,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(82, 42),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  child: const Text('ضيف +'),
                                );
                              }
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton.filledTonal(
                                    onPressed: () => context
                                        .read<CartCubit>()
                                        .changeQuantity(item.id, -1),
                                    icon: const Icon(Icons.remove),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                    ),
                                    child: Text(
                                      '$quantity',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  IconButton.filled(
                                    onPressed: enabled ? onAdd : null,
                                    icon: const Icon(Icons.add),
                                  ),
                                ],
                              );
                            },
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
