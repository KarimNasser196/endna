import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/money.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';
import '../../../core/widgets/endna_widgets.dart';

class OrderTrackingPage extends StatelessWidget {
  const OrderTrackingPage({super.key, required this.order});

  final EndnaOrder order;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrdersCubit, OrdersState>(
      builder: (context, state) {
        final liveOrder = switch (state) {
          OrdersLoaded(:final orders) =>
            orders.where((item) => item.id == order.id).firstOrNull ?? order,
          _ => order,
        };
        return _build(context, liveOrder);
      },
    );
  }

  Widget _build(BuildContext context, EndnaOrder order) {
    final paymentTone = switch (order.paymentStatus) {
      PaymentStatus.paid || PaymentStatus.collected => StatusTone.success,
      PaymentStatus.paymentRejected ||
      PaymentStatus.refundPending => StatusTone.danger,
      PaymentStatus.paymentSubmitted ||
      PaymentStatus.paymentVerificationRequired ||
      PaymentStatus.awaitingPayment => StatusTone.warning,
      _ => StatusTone.info,
    };

    return Scaffold(
      appBar: AppBar(title: Text('طلبك #${order.orderNumber}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          EndnaAlert(
            title: order.paymentStatus == PaymentStatus.paymentSubmitted
                ? 'المطعم بيراجع تحويل المحفظة'
                : order.status.label,
            message: order.paymentStatus == PaymentStatus.paymentSubmitted
                ? 'أول ما يؤكد الاستلام هيبدأ يجهز طلبك وهيوصلك إشعار.'
                : 'هنبلغك مع كل تغيير في حالة الطلب.',
            tone: StatusTone.info,
            icon: Icons.delivery_dining,
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'حالة الطلب',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  _TimelineItem(
                    title: 'استلمنا طلبك',
                    subtitle: order.restaurant.name,
                    state: _TimelineState.done,
                  ),
                  _TimelineItem(
                    title: 'بانتظار تأكيد المطعم',
                    subtitle: 'مراجعة الدفع وقبول الطلب',
                    state: order.status == OrderStatus.pending
                        ? _TimelineState.current
                        : _TimelineState.done,
                  ),
                  _TimelineItem(
                    title: 'بيجهز طلبك',
                    subtitle: 'هنبلغك أول ما يبدأ',
                    state: _stateFor(OrderStatus.preparing),
                  ),
                  _TimelineItem(
                    title: 'خرج للتوصيل',
                    subtitle: 'الدليفري تابع للمطعم',
                    state: _stateFor(OrderStatus.outForDelivery),
                  ),
                  _TimelineItem(
                    title: 'اتسلم',
                    subtitle: 'بالهنا والشفا',
                    state: _stateFor(OrderStatus.delivered),
                    isLast: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'حالة الدفع',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  SummaryRow(
                    label: 'طريقة الدفع',
                    value: order.paymentMethod.label,
                  ),
                  SummaryRow(
                    label: 'المبلغ',
                    value: Money.format(order.totalPiasters),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الحالة'),
                        StatusChip(
                          label: order.paymentStatus.label,
                          tone: paymentTone,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.parse('tel:${order.restaurant.walletNumber}'),
                  ),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('اتصل بالمطعم'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: order.status == OrderStatus.pending
                      ? () => _cancel(context, order)
                      : null,
                  child: const Text('إلغاء الطلب'),
                ),
              ),
            ],
          ),
          if (order.paymentStatus == PaymentStatus.refundPending) ...[
            const SizedBox(height: 14),
            EndnaAlert(
              title: 'الاسترداد لسه معلق',
              message: 'المطعم لازم يرجع المبلغ لرقم المحفظة اللي حوّلت منه. أول ما يبعت مرجع الاسترداد هنطلب منك تأكيد الاستلام.',
              tone: StatusTone.warning,
              icon: Icons.assignment_return_outlined,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _complaint(context, order),
                  icon: const Icon(Icons.support_agent_outlined),
                  label: const Text('مساعدة / شكوى'),
                ),
              ),
              if (order.status == OrderStatus.delivered) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _review(context, order),
                    icon: const Icon(Icons.star_outline),
                    label: const Text('قيّم الطلب'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _cancel(BuildContext context, EndnaOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء الطلب؟'),
        content: const Text(
          'تقدر تلغي قبل قبول المطعم. لو كنت حوّلت بالمحفظة، هيبقى فيه استرداد معلق لحد ما المطعم يرجع المبلغ وتؤكد الاستلام.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('إلغاء الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final updated = await context.read<OrdersCubit>().updateStatus(
      orderId: order.id,
      status: OrderStatus.cancelled,
      reason: 'العميل ألغى قبل قبول المطعم',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated == null ? 'معرفناش نلغي الطلب' : 'تم إلغاء الطلب',
        ),
      ),
    );
  }

  Future<void> _review(BuildContext context, EndnaOrder order) async {
    var rating = 5;
    final commentController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('قيّم تجربتك'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var value = 1; value <= 5; value++)
                    IconButton(
                      onPressed: () => setState(() => rating = value),
                      icon: Icon(
                        value <= rating ? Icons.star : Icons.star_border,
                        color: const Color(0xFFF59E0B),
                      ),
                    ),
                ],
              ),
              TextField(
                controller: commentController,
                decoration: const InputDecoration(labelText: 'تعليق اختياري'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('تخطي'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('إرسال التقييم'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || !context.mounted) return;
    final success = await context.read<OrdersCubit>().createReview(
      orderId: order.id,
      rating: rating,
      comment: commentController.text.trim(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success ? 'شكرًا لتقييمك' : 'معرفناش نبعت التقييم'),
      ),
    );
  }

  Future<void> _complaint(BuildContext context, EndnaOrder order) async {
    final detailsController = TextEditingController();
    var subject = 'مشكلة في الطلب';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('مساعدة وشكوى'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: subject,
                items: const [
                  DropdownMenuItem(
                    value: 'مشكلة في الطلب',
                    child: Text('مشكلة في الطلب'),
                  ),
                  DropdownMenuItem(value: 'تأخير', child: Text('تأخير')),
                  DropdownMenuItem(value: 'صنف ناقص', child: Text('صنف ناقص')),
                  DropdownMenuItem(value: 'جودة', child: Text('جودة')),
                  DropdownMenuItem(
                    value: 'دفع أو استرداد',
                    child: Text('دفع أو استرداد'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => subject = value ?? subject),
                decoration: const InputDecoration(labelText: 'نوع المشكلة'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'اكتب التفاصيل'),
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
              child: const Text('إرسال'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || !context.mounted) return;
    final success = await context.read<OrdersCubit>().createComplaint(
      orderId: order.id,
      restaurantId: order.restaurant.id,
      subject: subject,
      details: detailsController.text.trim(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? 'وصلتنا شكواك' : 'معرفناش نبعت الشكوى')),
    );
  }

  _TimelineState _stateFor(OrderStatus step) {
    const orderSteps = [
      OrderStatus.pending,
      OrderStatus.accepted,
      OrderStatus.preparing,
      OrderStatus.outForDelivery,
      OrderStatus.delivered,
    ];
    final currentIndex = orderSteps.indexOf(order.status);
    final stepIndex = orderSteps.indexOf(step);
    if (currentIndex == -1) return _TimelineState.upcoming;
    if (stepIndex < currentIndex) return _TimelineState.done;
    if (stepIndex == currentIndex) return _TimelineState.current;
    return _TimelineState.upcoming;
  }
}

enum _TimelineState { done, current, upcoming }

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.title,
    required this.subtitle,
    required this.state,
    this.isLast = false,
  });

  final String title;
  final String subtitle;
  final _TimelineState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _TimelineState.done => const Color(0xFF14532D),
      _TimelineState.current => const Color(0xFFF97316),
      _TimelineState.upcoming => const Color(0xFFD6C7AE),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: state == _TimelineState.upcoming
                      ? Colors.white
                      : color,
                  border: Border.all(color: color, width: 3),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  state == _TimelineState.done ? Icons.check : Icons.circle,
                  size: state == _TimelineState.done ? 17 : 8,
                  color: state == _TimelineState.upcoming
                      ? color
                      : Colors.white,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 3, color: const Color(0xFFE7DCC8)),
                ),
            ],
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Color(0xFF78716C)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
