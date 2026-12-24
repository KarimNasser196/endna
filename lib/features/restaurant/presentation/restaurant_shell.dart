import 'dart:async';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injection_container.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/receipt_upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../auth/presentation/cubit/auth_cubit.dart';
import '../../catalog/domain/entities/catalog_entities.dart';
import '../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../commission_wallet/domain/entities/commission_wallet.dart';
import '../../commission_wallet/presentation/cubit/commission_wallet_cubit.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../../notifications/presentation/cubit/notification_cubit.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';

class RestaurantShell extends StatefulWidget {
  const RestaurantShell({super.key});

  @override
  State<RestaurantShell> createState() => _RestaurantShellState();
}

class _RestaurantShellState extends State<RestaurantShell> {
  int _index = 0;
  bool? _isOpenOverride;
  Timer? _pendingAlertTimer;
  Set<String> _pendingOrderIds = {};

  @override
  void dispose() {
    _pendingAlertTimer?.cancel();
    super.dispose();
  }

  void _syncPendingAlerts(List<EndnaOrder> orders) {
    final pending = orders
        .where((order) => order.status == OrderStatus.pending)
        .toList();
    final ids = pending.map((order) => order.id).toSet();
    final hasNewPending = ids.difference(_pendingOrderIds).isNotEmpty;
    _pendingOrderIds = ids;

    if (pending.isEmpty) {
      _pendingAlertTimer?.cancel();
      _pendingAlertTimer = null;
      return;
    }

    if (hasNewPending) _alertPending(pending.first);
    _pendingAlertTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
      final state = context.read<OrdersCubit>().state;
      if (state is OrdersLoaded) {
        final currentPending = state.orders
            .where((order) => order.status == OrderStatus.pending)
            .firstOrNull;
        if (currentPending != null) _alertPending(currentPending);
      }
    });
  }

  void _alertPending(EndnaOrder order) {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    NotificationService.instance.showPendingOrderAlert(
      orderNumber: order.orderNumber,
      orderId: order.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _RestaurantOrdersPage(
        isOpenOverride: _isOpenOverride,
        onOpenChanged: (value) => setState(() => _isOpenOverride = value),
      ),
      const _RestaurantMenuPage(),
      const _CommissionWalletPage(),
      const _RestaurantSettingsPage(),
    ];

    return BlocListener<OrdersCubit, OrdersState>(
      listenWhen: (previous, current) => current is OrdersLoaded,
      listener: (context, state) {
        if (state is OrdersLoaded) _syncPendingAlerts(state.orders);
      },
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(index: _index, children: pages),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
          destinations: const [
            NavigationDestination(
              icon: Badge(
                smallSize: 9,
                child: Icon(Icons.receipt_long_outlined),
              ),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'الطلبات',
            ),
            NavigationDestination(
              icon: Icon(Icons.restaurant_menu_outlined),
              selectedIcon: Icon(Icons.restaurant_menu),
              label: 'المنيو',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'الرصيد',
            ),
            NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront),
              label: 'المطعم',
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationReadinessBanner extends StatelessWidget {
  const _NotificationReadinessBanner();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationCubit, NotificationState>(
      builder: (context, state) {
        if (state is NotificationRegistered) {
          return const SizedBox.shrink();
        }
        final denied = state is NotificationPermissionDenied;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: EndnaAlert(
            title: denied ? 'إشعارات الطلبات مقفولة' : 'بنجهز إشعارات الطلبات',
            message: denied
                ? 'فعّل الإشعارات واسمح للتطبيق بالعمل في الخلفية عشان ما يفوتكش طلب جديد.'
                : 'استنى لحظات لحد ما الجهاز يتسجل لاستقبال الطلبات. لو الرسالة فضلت موجودة، فعّل الإشعارات من إعدادات الهاتف.',
            tone: denied ? StatusTone.danger : StatusTone.warning,
            icon: Icons.notifications_active_outlined,
            actionLabel: denied ? 'فتح إعدادات الإشعارات' : 'تفعيل الإشعارات',
            onAction: () async {
              final cubit = context.read<NotificationCubit>();
              if (denied) {
                await cubit.openNotificationSettings();
              } else {
                await cubit.enableNotifications();
              }
            },
          ),
        );
      },
    );
  }
}

class _RestaurantOrdersPage extends StatefulWidget {
  const _RestaurantOrdersPage({
    required this.isOpenOverride,
    required this.onOpenChanged,
  });

  final bool? isOpenOverride;
  final ValueChanged<bool> onOpenChanged;

  @override
  State<_RestaurantOrdersPage> createState() => _RestaurantOrdersPageState();
}

class _RestaurantOrdersPageState extends State<_RestaurantOrdersPage> {
  String _tab = 'جديدة';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrdersCubit, OrdersState>(
      builder: (context, state) {
        return switch (state) {
          OrdersInitial() ||
          OrdersLoading() => const Center(child: CircularProgressIndicator()),
          OrdersError(:final failure) => Center(child: Text(failure.message)),
          OrdersLoaded(:final orders) => _buildLoaded(context, orders),
          OrdersEmpty() => _buildLoaded(context, const []),
        };
      },
    );
  }

  Widget _buildLoaded(BuildContext context, List<EndnaOrder> orders) {
    final restaurantId = context.read<AuthCubit>().currentUser?.restaurantId;
    final catalogState = context.watch<CatalogCubit>().state;
    final restaurant = switch (catalogState) {
      CatalogLoaded(:final catalog) =>
        catalog.restaurants
            .where((item) => item.id == restaurantId)
            .firstOrNull,
      _ => null,
    };
    final isOpen = widget.isOpenOverride ?? restaurant?.isOpen ?? false;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        const Text(
          'طلبات المطعم',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 14),
        const _NotificationReadinessBanner(),
        Card(
          child: SwitchListTile(
            value: isOpen,
            onChanged: restaurantId == null
                ? null
                : (value) async {
                    widget.onOpenChanged(value);
                    final success = await context
                        .read<CatalogCubit>()
                        .setRestaurantOpen(
                          restaurantId: restaurantId,
                          isOpen: value,
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? value
                                    ? 'المطعم بقى مفتوح'
                                    : 'المطعم بقى مقفل'
                              : 'معرفناش نغير حالة المطعم',
                        ),
                      ),
                    );
                  },
            title: Text(
              isOpen ? 'المطعم مفتوح' : 'المطعم مقفل',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            subtitle: Text(
              isOpen ? 'بتستقبل طلبات جديدة دلوقتي' : 'مش هيوصلك طلبات جديدة',
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _stat(
              'جديدة',
              '${orders.where((o) => o.status == OrderStatus.pending).length}',
            ),
            const SizedBox(width: 10),
            _stat(
              'جارية',
              '${orders.where((o) => o.status == OrderStatus.preparing || o.status == OrderStatus.outForDelivery).length}',
            ),
            const SizedBox(width: 10),
            _stat(
              'اتسلمت',
              '${orders.where((o) => o.status == OrderStatus.delivered).length}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'جديدة', label: Text('جديدة')),
            ButtonSegment(value: 'جارية', label: Text('جارية')),
            ButtonSegment(value: 'منتهية', label: Text('منتهية')),
          ],
          selected: {_tab},
          onSelectionChanged: (value) => setState(() => _tab = value.first),
        ),
        const SectionTitle(title: 'الطلبات'),
        if (_filtered(orders).isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('مفيش طلبات لسه', textAlign: TextAlign.center),
            ),
          )
        else
          ..._filtered(orders).map(
            (order) => Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: _RestaurantOrderCard(order: order),
            ),
          ),
      ],
    );
  }

  List<EndnaOrder> _filtered(List<EndnaOrder> orders) {
    return orders.where((order) {
      return switch (_tab) {
        'جديدة' => order.status == OrderStatus.pending,
        'جارية' => const {
          OrderStatus.accepted,
          OrderStatus.preparing,
          OrderStatus.outForDelivery,
        }.contains(order.status),
        _ => const {
          OrderStatus.delivered,
          OrderStatus.rejected,
          OrderStatus.cancelled,
          OrderStatus.expired,
          OrderStatus.failedDelivery,
        }.contains(order.status),
      };
    }).toList();
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(label, style: const TextStyle(color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestaurantOrderCard extends StatelessWidget {
  const _RestaurantOrderCard({required this.order});

  final EndnaOrder order;

  @override
  Widget build(BuildContext context) {
    final needsPaymentReview =
        order.paymentStatus == PaymentStatus.paymentSubmitted;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'طلب #${order.orderNumber}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                StatusChip(
                  label: order.status.label,
                  tone: order.status == OrderStatus.delivered
                      ? StatusTone.success
                      : StatusTone.warning,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              '${order.customerName} · ${order.customerPhone}\n${order.deliveryArea ?? ''} · ${order.address}${order.landmark == null ? '' : '\nعلامة مميزة: ${order.landmark}'}',
              style: const TextStyle(color: AppColors.muted, height: 1.6),
            ),
            const Divider(height: 26),
            ...order.items.map(
              (item) => SummaryRow(
                label: '${item.item.name} × ${item.quantity}',
                value: Money.format(item.totalPiasters),
              ),
            ),
            SummaryRow(
              label: 'الإجمالي',
              value: Money.format(order.totalPiasters),
              isTotal: true,
            ),
            SummaryRow(
              label: 'عمولة محجوزة',
              value: Money.format(order.commissionPiasters),
            ),
            const SizedBox(height: 10),
            if (needsPaymentReview) ...[
              EndnaAlert(
                title: 'راجع تحويل المحفظة قبل القبول',
                message:
                    'العميل قال إنه حوّل ${Money.format(order.totalPiasters)} من ${order.senderWalletNumber ?? '-'}، مرجع العملية ${order.transactionReference ?? '-'}. الصورة لوحدها مش إثبات؛ اتأكد من محفظتك.',
                tone: StatusTone.warning,
                icon: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _update(
                  context,
                  OrderStatus.accepted,
                  paymentStatus: PaymentStatus.paid,
                  message: 'تم تأكيد الدفع وقبول الطلب وحجز العمولة',
                ),
                style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                child: const Text('وصل التحويل وقبول الطلب'),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _update(
                        context,
                        OrderStatus.pending,
                        paymentStatus: PaymentStatus.paymentRejected,
                        message: 'تم إبلاغ العميل إن التحويل لم يصل',
                      ),
                      child: const Text('لم يصلني التحويل'),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _update(
                        context,
                        OrderStatus.rejected,
                        paymentStatus: PaymentStatus.refundPending,
                        reason: 'المطعم رفض الطلب بعد استلام الدفع',
                        message: 'الطلب اترفض والاسترداد بقى معلق',
                      ),
                      child: const Text('وصل لكن هرفض'),
                    ),
                  ),
                ],
              ),
            ] else
              _nextAction(context),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        launchUrl(Uri.parse('tel:${order.customerPhone}')),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('اتصل بالعميل'),
                  ),
                ),
                if (order.deliveryLatitude != null &&
                    order.deliveryLongitude != null) ...[
                  const SizedBox(width: 9),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(
                          'https://www.google.com/maps/search/?api=1&query=${order.deliveryLatitude},${order.deliveryLongitude}',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('افتح الموقع'),
                    ),
                  ),
                ],
              ],
            ),
            if (order.status == OrderStatus.pending && !needsPaymentReview) ...[
              const SizedBox(height: 9),
              OutlinedButton(
                onPressed: () => _reject(context),
                child: const Text('رفض الطلب'),
              ),
            ],
            if (const {
              OrderStatus.accepted,
              OrderStatus.preparing,
              OrderStatus.outForDelivery,
            }.contains(order.status)) ...[
              const SizedBox(height: 9),
              OutlinedButton(
                onPressed: () => _failedDelivery(context),
                child: const Text('فشل التوصيل'),
              ),
            ],
            if (order.paymentStatus ==
                PaymentStatus.paymentVerificationRequired) ...[
              const SizedBox(height: 9),
              const EndnaAlert(
                title: 'تحويل محتاج تحقق',
                message: 'الطلب انتهى قبل تأكيد التحويل. راجع محفظتك: لو وصل هيبدأ الاسترداد، ولو ما وصلش مش هيبقى عليك استرداد.',
                tone: StatusTone.warning,
                icon: Icons.fact_check_outlined,
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _resolvePayment(context, true),
                      child: const Text('التحويل وصل'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _resolvePayment(context, false),
                      child: const Text('ما وصلش'),
                    ),
                  ),
                ],
              ),
            ],
            if (order.paymentStatus == PaymentStatus.refundPending) ...[
              const SizedBox(height: 9),
              FilledButton.tonal(
                onPressed: () => _markRefund(context),
                child: const Text('رجّعت المبلغ — سجل مرجع الاسترداد'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nextAction(BuildContext context) {
    return switch (order.status) {
      OrderStatus.pending => FilledButton(
        onPressed: () => _update(
          context,
          OrderStatus.accepted,
          message: 'تم قبول الطلب وحجز العمولة',
        ),
        child: const Text('قبول الطلب'),
      ),
      OrderStatus.accepted => FilledButton(
        onPressed: () =>
            _update(context, OrderStatus.preparing, message: 'بدأ تجهيز الطلب'),
        child: const Text('بدء التجهيز'),
      ),
      OrderStatus.preparing => FilledButton(
        onPressed: () => _update(
          context,
          OrderStatus.outForDelivery,
          message: 'الطلب خرج للتوصيل',
        ),
        child: const Text('خرج للتوصيل'),
      ),
      OrderStatus.outForDelivery => FilledButton(
        onPressed: () => _update(
          context,
          OrderStatus.delivered,
          paymentStatus: order.paymentMethod == PaymentMethod.cash
              ? PaymentStatus.collected
              : PaymentStatus.paid,
          message: 'تم التسليم وخصم العمولة نهائيًا',
        ),
        style: FilledButton.styleFrom(backgroundColor: AppColors.green),
        child: const Text('تم التسليم'),
      ),
      _ => const SizedBox.shrink(),
    };
  }

  Future<void> _reject(BuildContext context) async {
    final reason = await _chooseReason(context, 'سبب رفض الطلب', const [
      'صنف خلص النهارده',
      'ضغط طلبات',
      'المطعم هيقفل',
      'خارج نطاق التوصيل',
      'مشكلة في الدفع',
    ]);
    if (reason == null || !context.mounted) return;
    await _update(
      context,
      OrderStatus.rejected,
      reason: reason,
      message: 'تم رفض الطلب وإبلاغ العميل',
    );
  }

  Future<void> _failedDelivery(BuildContext context) async {
    final reason = await _chooseReason(context, 'سبب فشل التوصيل', const [
      'العميل لا يرد',
      'العنوان غير واضح',
      'العميل رفض الاستلام',
      'عطل أو حادث',
      'خطأ من المطعم',
    ]);
    if (reason == null || !context.mounted) return;
    await _update(
      context,
      OrderStatus.failedDelivery,
      reason: reason,
      message: 'تم تسجيل فشل التوصيل ومراجعة العمولة',
    );
  }

  Future<String?> _chooseReason(
    BuildContext context,
    String title,
    List<String> reasons,
  ) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: reasons
            .map(
              (reason) => SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, reason),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(reason),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Future<void> _resolvePayment(BuildContext context, bool received) async {
    final success = await context.read<OrdersCubit>().resolveUnverifiedPayment(
      orderId: order.id,
      received: received,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? received
                    ? 'تم تأكيد وصول التحويل وبدء الاسترداد'
                    : 'تم تسجيل أن التحويل لم يصل، والأدمن يقدر يراجع لو العميل اعترض'
              : 'معرفناش نسجل نتيجة التحقق',
        ),
      ),
    );
  }

  Future<void> _markRefund(BuildContext context) async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسجيل الاسترداد'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'مرجع تحويل الاسترداد'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تم الإرسال'),
          ),
        ],
      ),
    );
    if (submitted != true || !context.mounted) return;
    final success = await context.read<OrdersCubit>().markRefundSent(
      orderId: order.id,
      refundReference: controller.text.trim(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'تم تسجيل الاسترداد وبانتظار تأكيد العميل'
              : 'معرفناش نسجل الاسترداد',
        ),
      ),
    );
  }

  Future<void> _update(
    BuildContext context,
    OrderStatus status, {
    PaymentStatus? paymentStatus,
    String? reason,
    required String message,
  }) async {
    final updated = await context.read<OrdersCubit>().updateStatus(
      orderId: order.id,
      status: status,
      paymentStatus: paymentStatus,
      reason: reason,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(updated == null ? 'معرفناش نحدث الطلب' : message)),
    );
  }
}

class _RestaurantMenuPage extends StatelessWidget {
  const _RestaurantMenuPage();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        return switch (state) {
          CatalogInitial() ||
          CatalogLoading() => const Center(child: CircularProgressIndicator()),
          CatalogEmpty() => const Center(child: Text('المنيو فاضي')),
          CatalogError(:final failure) => Center(child: Text(failure.message)),
          CatalogLoaded(:final catalog) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              const Text(
                'منيو المطعم',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _editItem(context),
                icon: const Icon(Icons.add),
                label: const Text('إضافة صنف جديد'),
              ),
              const SizedBox(height: 14),
              ...catalog
                  .menuFor(
                    context.read<AuthCubit>().currentUser?.restaurantId ?? '',
                  )
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          leading: FoodImage(
                            imageUrl: item.imageUrl,
                            category: item.category,
                            name: item.name,
                            height: 62,
                            width: 62,
                            borderRadius: 15,
                          ),
                          title: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          subtitle: Text(
                            '${item.category} · ${Money.format(item.effectivePricePiasters)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'تعديل الصنف',
                                onPressed: () => _editItem(context, item: item),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              Switch(
                                value: item.isAvailable,
                                onChanged: (value) => context
                                    .read<CatalogCubit>()
                                    .setMenuItemAvailability(
                                      menuItemId: item.id,
                                      isAvailable: value,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              const EndnaAlert(
                title: 'إدارة المنيو',
                message: 'تقدر تضيف وتعدل الأصناف والأسعار والتصنيفات، أو توقف صنف خلص النهارده. كل تعديل بيتحفظ في Supabase.',
                tone: StatusTone.info,
              ),
            ],
          ),
        };
      },
    );
  }
}

extension _RestaurantMenuActions on _RestaurantMenuPage {
  Future<void> _editItem(BuildContext context, {MenuItem? item}) async {
    final nameController = TextEditingController(text: item?.name ?? '');
    final categoryController = TextEditingController(
      text: item?.category ?? 'المنيو',
    );
    final descriptionController = TextEditingController(
      text: item?.description ?? '',
    );
    final priceController = TextEditingController(
      text: item == null ? '' : '${item.pricePiasters ~/ 100}',
    );
    var isAvailable = item?.isAvailable ?? true;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(item == null ? 'إضافة صنف' : 'تعديل صنف'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'اسم الصنف'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'التصنيف'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(labelText: 'الوصف'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'السعر بالجنيه'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isAvailable,
                  onChanged: (value) => setState(() => isAvailable = value),
                  title: const Text('متاح للطلب'),
                ),
              ],
            ),
          ),
          actions: [
            if (item != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                child: const Text(
                  'حذف',
                  style: TextStyle(color: Color(0xFFDC2626)),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'save'),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    final cubit = context.read<CatalogCubit>();
    final success = action == 'delete'
        ? await cubit.deleteMenuItem(item!.id)
        : await cubit.saveMenuItem(
            id: item?.id,
            restaurantId:
                context.read<AuthCubit>().currentUser?.restaurantId ?? '',
            categoryName: categoryController.text.trim(),
            name: nameController.text.trim(),
            description: descriptionController.text.trim(),
            pricePiasters:
                (int.tryParse(priceController.text.trim()) ?? 0) * 100,
            isAvailable: isAvailable,
          );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? 'تم حفظ المنيو' : 'معرفناش نحفظ الصنف')),
    );
  }
}

class _CommissionWalletPage extends StatelessWidget {
  const _CommissionWalletPage();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CommissionWalletCubit, CommissionWalletState>(
      builder: (context, state) {
        return switch (state) {
          CommissionWalletInitial() || CommissionWalletLoading() =>
            const Center(child: CircularProgressIndicator()),
          CommissionWalletError(:final failure) => Center(
            child: Text(failure.message),
          ),
          CommissionWalletLoaded(:final wallet) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              const Text(
                'رصيد العمولة',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(21),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'الرصيد المتاح',
                      style: TextStyle(color: Color(0xFFBBF7D0)),
                    ),
                    Text(
                      Money.format(wallet.availablePiasters),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _balanceBox(
                            'محجوز لطلبات جارية',
                            Money.format(wallet.heldPiasters),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _balanceBox(
                            'نسبة العمولة',
                            '${wallet.commissionRateBps / 100}%',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (wallet.isLow) ...[
                const SizedBox(height: 13),
                const EndnaAlert(
                  title: 'رصيدك قرب يخلص',
                  message: 'اشحن رصيدك عشان الطلبات الجديدة ما تقفش.',
                  tone: StatusTone.warning,
                  icon: Icons.warning_amber,
                ),
              ],
              const SizedBox(height: 15),
              FilledButton.icon(
                onPressed: () => _showTopupDialog(context),
                icon: const Icon(Icons.add_card),
                label: const Text('شحن رصيد'),
              ),
              const SectionTitle(title: 'سجل الحركات'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: wallet.entries
                        .map((entry) => _LedgerRow(entry: entry))
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(height: 13),
              const EndnaAlert(
                title: 'العمولة بتشتغل إزاي؟',
                message: 'بتتحجز عند قبول الطلب، وبتتخصم بعد التسليم، ولو الطلب اتلغى أو اترفض بترجع لرصيدك.',
                tone: StatusTone.info,
              ),
            ],
          ),
        };
      },
    );
  }

  Widget _balanceBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFFBBF7D0))),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showTopupDialog(BuildContext context) async {
    final amountController = TextEditingController(text: '200');
    final senderController = TextEditingController();
    final referenceController = TextEditingController();
    Uint8List? receiptBytes;
    String? receiptName;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('شحن رصيد العمولة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'حوّل مبلغ الشحن لرقم محفظة الأدمن، وبعدين اكتب بيانات التحويل. الرصيد هيزيد بعد اعتماد الأدمن.',
                  style: TextStyle(height: 1.6),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'مبلغ الشحن بالجنيه',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: senderController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم المحفظة المرسل منها',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: referenceController,
                  decoration: const InputDecoration(labelText: 'مرجع العملية'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      maxWidth: 1600,
                      imageQuality: 82,
                    );
                    if (picked == null) return;
                    final bytes = await picked.readAsBytes();
                    setState(() {
                      receiptBytes = bytes;
                      receiptName = picked.name;
                    });
                  },
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(
                    receiptName == null
                        ? 'إرفاق صورة الإيصال (اختياري)'
                        : 'تم إرفاق الإيصال',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('إرسال طلب الشحن'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true || !context.mounted) return;
    String? receiptPath;
    if (receiptBytes != null) {
      try {
        final uploaded = await sl<ReceiptUploadService>().uploadTopupReceipt(
          restaurantId:
              context.read<AuthCubit>().currentUser?.restaurantId ?? '',
          bytes: receiptBytes!,
          fileName: receiptName ?? 'receipt.jpg',
        );
        receiptPath = uploaded.path;
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('معرفناش نرفع صورة الإيصال')),
        );
        return;
      }
    }
    if (!context.mounted) return;
    final amount = int.tryParse(amountController.text.trim()) ?? 0;
    final success = await context.read<CommissionWalletCubit>().requestTopup(
      restaurantId: context.read<AuthCubit>().currentUser?.restaurantId ?? '',
      amountPiasters: amount * 100,
      senderWalletNumber: senderController.text.trim(),
      transactionReference: referenceController.text.trim(),
      receiptPath: receiptPath,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'طلب الشحن اتبعت وبانتظار اعتماد الأدمن'
              : 'معرفناش نبعت طلب الشحن',
        ),
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = switch (entry.type) {
      LedgerEntryType.topup => AppColors.success,
      LedgerEntryType.commissionHold => AppColors.warning,
      LedgerEntryType.commissionCapture => AppColors.danger,
      LedgerEntryType.commissionRelease => AppColors.success,
      LedgerEntryType.manualAdjustment => AppColors.info,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.type.label,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              Text(
                entry.orderNumber == null
                    ? entry.reason ?? ''
                    : 'طلب #${entry.orderNumber}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
          Text(
            '${entry.amountPiasters > 0 ? '+' : ''}${Money.format(entry.amountPiasters)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _RestaurantSettingsPage extends StatelessWidget {
  const _RestaurantSettingsPage();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        const Text(
          'إعدادات المطعم',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 15),
        Card(
          child: Column(
            children: [
              _tile(Icons.storefront_outlined, 'بيانات المطعم ومواعيد العمل'),
              _tile(
                Icons.delivery_dining_outlined,
                'رسوم التوصيل والحد الأدنى',
              ),
              _tile(
                Icons.account_balance_wallet_outlined,
                'أرقام المحافظ واسم صاحب الرقم',
              ),
              _tile(Icons.notifications_active_outlined, 'الصوت والإشعارات'),
              _tile(Icons.battery_saver_outlined, 'تعطيل توفير البطارية'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: () => context.read<AuthCubit>().signOut(),
          child: const Text('تسجيل خروج'),
        ),
        const SizedBox(height: 14),
        const EndnaAlert(
          title: 'تنبيه الطلبات مهم جدًا',
          message: 'لازم تفعّل الإشعارات وتستثني تطبيق المطعم من توفير البطارية عشان الطلب الجديد ما يتأخرش.',
          tone: StatusTone.warning,
          icon: Icons.notifications_active_outlined,
        ),
      ],
    );
  }

  Widget _tile(IconData icon, String title) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.chevron_left),
    );
  }
}
