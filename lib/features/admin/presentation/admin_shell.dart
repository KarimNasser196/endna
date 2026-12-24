import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../domain/entities/admin_snapshot.dart';
import 'cubit/admin_cubit.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _section = 0;

  static const _sections = [
    ('نظرة عامة', Icons.dashboard_outlined),
    ('الطلبات', Icons.receipt_long_outlined),
    ('المطاعم', Icons.storefront_outlined),
    ('المدفوعات والاسترداد', Icons.account_balance_wallet_outlined),
    ('الأرصدة والعمولات', Icons.payments_outlined),
    ('العروض', Icons.local_offer_outlined),
    ('التقييمات والشكاوى', Icons.rate_review_outlined),
    ('التقارير', Icons.bar_chart_outlined),
    ('الإعدادات', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminCubit, AdminState>(
      builder: (context, state) {
        return switch (state) {
          AdminInitial() || AdminLoading() => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          AdminError(:final failure) => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(failure.message),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => context.read<AdminCubit>().load(),
                    child: const Text('حاول تاني'),
                  ),
                ],
              ),
            ),
          ),
          AdminLoaded(:final snapshot) => LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              final content = _AdminContent(
                section: _section,
                snapshot: snapshot,
              );

              if (!isWide) {
                return Scaffold(
                  appBar: AppBar(
                    title: const Text('عندنا — الأدمن'),
                    actions: [
                      IconButton(
                        tooltip: 'تحديث',
                        onPressed: () => context.read<AdminCubit>().load(),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  drawer: Drawer(child: _sidebar(context)),
                  body: content,
                );
              }

              return Scaffold(
                body: Row(
                  children: [
                    SizedBox(width: 260, child: _sidebar(context)),
                    Expanded(child: content),
                  ],
                ),
              );
            },
          ),
        };
      },
    );
  }

  Widget _sidebar(BuildContext context) {
    return Container(
      color: AppColors.green,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              EndnaLogo(size: 48),
              SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'عندنا',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'لوحة الأدمن',
                    style: TextStyle(color: Color(0xFFBBF7D0)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 26),
          Expanded(
            child: ListView.builder(
              itemCount: _sections.length,
              itemBuilder: (context, index) {
                final (label, icon) = _sections[index];
                final selected = _section == index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    selected: selected,
                    selectedTileColor: Colors.white,
                    tileColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    leading: Icon(
                      icon,
                      color: selected
                          ? AppColors.green
                          : const Color(0xFFDCFCE7),
                    ),
                    title: Text(
                      label,
                      style: TextStyle(
                        color: selected
                            ? AppColors.green
                            : const Color(0xFFDCFCE7),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onTap: () {
                      setState(() => _section = index);
                      if (Scaffold.of(context).isDrawerOpen) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                );
              },
            ),
          ),
          const Text(
            'إنشاص الرمل · Supabase',
            style: TextStyle(color: Color(0xFFBBF7D0), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _AdminContent extends StatelessWidget {
  const _AdminContent({required this.section, required this.snapshot});

  final int section;
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: const TextStyle(
                    color: AppColors.green,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'متابعة الطلبات والمطاعم والمدفوعات وأرصدة العمولة',
                  style: TextStyle(color: AppColors.muted),
                ),
              ],
            ),
            IconButton.filledTonal(
              tooltip: 'تحديث البيانات',
              onPressed: () => context.read<AdminCubit>().load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 22),
        switch (section) {
          0 => _Overview(snapshot: snapshot),
          1 => _OrdersTable(snapshot: snapshot),
          2 => _RestaurantsTable(snapshot: snapshot),
          3 => _PaymentsSection(snapshot: snapshot),
          4 => _BalancesSection(snapshot: snapshot),
          5 => _OffersSection(snapshot: snapshot),
          6 => _ReviewsComplaintsSection(snapshot: snapshot),
          7 => _ReportsSection(snapshot: snapshot),
          _ => _SettingsSection(snapshot: snapshot),
        },
      ],
    );
  }

  String get _title => switch (section) {
    0 => 'نظرة عامة',
    1 => 'الطلبات',
    2 => 'المطاعم',
    3 => 'المدفوعات والاسترداد',
    4 => 'الأرصدة والعمولات',
    5 => 'العروض',
    6 => 'التقييمات والشكاوى',
    7 => 'التقارير',
    _ => 'الإعدادات',
  };
}

class _Overview extends StatelessWidget {
  const _Overview({required this.snapshot});

  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1000
                ? 4
                : constraints.maxWidth >= 620
                ? 2
                : 1;
            return GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 2.15,
              children: [
                _Metric(
                  label: 'طلبات نشطة',
                  value: '${snapshot.activeOrders}',
                  hint: 'محتاجة متابعة',
                ),
                _Metric(
                  label: 'مبيعات متسلمة',
                  value: Money.format(snapshot.salesPiasters),
                  hint: 'حسب البيانات الحالية',
                ),
                _Metric(
                  label: 'عمولة متسلمة',
                  value: Money.format(snapshot.commissionPiasters),
                  hint: '5% من قيمة الأكل',
                ),
                _Metric(
                  label: 'مدفوعات معلقة',
                  value: '${snapshot.pendingPayments}',
                  hint: 'بانتظار مراجعة المطعم',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final interventions = Card(
              child: Padding(
                padding: const EdgeInsets.all(19),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'محتاج تدخل دلوقتي',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Intervention(
                      icon: Icons.schedule,
                      tone: StatusTone.warning,
                      title: snapshot.pendingPayments == 0
                          ? 'مفيش تحويلات معلقة'
                          : '${snapshot.pendingPayments} تحويل بانتظار مراجعة المطعم',
                      message: 'المطعم لسه ما أكدش استلام المحفظة.',
                    ),
                    _Intervention(
                      icon: Icons.account_balance_wallet_outlined,
                      tone: snapshot.wallet.isLow
                          ? StatusTone.warning
                          : StatusTone.info,
                      title: 'رصيد مشويات الحاج محمود',
                      message:
                          'المتاح ${Money.format(snapshot.wallet.availablePiasters)} والمحجوز ${Money.format(snapshot.wallet.heldPiasters)}.',
                    ),
                    _Intervention(
                      icon: Icons.assignment_return_outlined,
                      tone: StatusTone.danger,
                      title: 'استردادات معلقة: ${snapshot.pendingRefunds}',
                      message: 'تابع أي استرداد متأخر مع المطعم.',
                    ),
                  ],
                ),
              ),
            );
            final chart = Card(
              child: Padding(
                padding: const EdgeInsets.all(19),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'طلبات اليوم بالساعة',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 170,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (label, count) in _hourlyOrders(
                            snapshot.orders,
                          ))
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    '$count',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Container(
                                    height: count == 0 ? 8 : 28 + count * 18.0,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: count >= 4
                                          ? AppColors.orange
                                          : AppColors.greenLight,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(9),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );

            if (constraints.maxWidth < 900) {
              return Column(
                children: [interventions, const SizedBox(height: 16), chart],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: interventions),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: chart),
              ],
            );
          },
        ),
      ],
    );
  }
}

List<(String, int)> _hourlyOrders(List<EndnaOrder> orders) {
  final now = DateTime.now();
  final buckets = <String, int>{
    '12ظ': 0,
    '2م': 0,
    '4م': 0,
    '6م': 0,
    '8م': 0,
    '10م': 0,
  };
  for (final order in orders) {
    final created = order.createdAt.toLocal();
    if (created.year != now.year ||
        created.month != now.month ||
        created.day != now.day) {
      continue;
    }
    final label = switch (created.hour) {
      < 14 => '12ظ',
      < 16 => '2م',
      < 18 => '4م',
      < 20 => '6م',
      < 22 => '8م',
      _ => '10م',
    };
    buckets[label] = buckets[label]! + 1;
  }
  return buckets.entries.map((entry) => (entry.key, entry.value)).toList();
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.hint});

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.green,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(hint, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _Intervention extends StatelessWidget {
  const _Intervention({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final StatusTone tone;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: switch (tone) {
              StatusTone.danger => const Color(0xFFFEE2E2),
              StatusTone.warning => const Color(0xFFFEF3C7),
              _ => const Color(0xFFE0F2FE),
            },
            foregroundColor: switch (tone) {
              StatusTone.danger => const Color(0xFF991B1B),
              StatusTone.warning => const Color(0xFF92400E),
              _ => const Color(0xFF075985),
            },
            child: Icon(icon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(color: AppColors.muted, height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersTable extends StatelessWidget {
  const _OrdersTable({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('رقم الطلب')),
            DataColumn(label: Text('العميل')),
            DataColumn(label: Text('المطعم')),
            DataColumn(label: Text('الإجمالي')),
            DataColumn(label: Text('حالة الطلب')),
            DataColumn(label: Text('حالة الدفع')),
            DataColumn(label: Text('العمولة')),
          ],
          rows: snapshot.orders
              .map(
                (order) => DataRow(
                  cells: [
                    DataCell(Text('#${order.orderNumber}')),
                    DataCell(Text(order.customerName)),
                    DataCell(Text(order.restaurant.name)),
                    DataCell(Text(Money.format(order.totalPiasters))),
                    DataCell(Text(order.status.label)),
                    DataCell(Text(order.paymentStatus.label)),
                    DataCell(Text(Money.format(order.commissionPiasters))),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _RestaurantsTable extends StatelessWidget {
  const _RestaurantsTable({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('المطعم')),
            DataColumn(label: Text('الحالة')),
            DataColumn(label: Text('التقييم')),
            DataColumn(label: Text('رسوم التوصيل')),
            DataColumn(label: Text('الحد الأدنى')),
            DataColumn(label: Text('محفظة الاستلام')),
            DataColumn(label: Text('إجراء')),
          ],
          rows: snapshot.catalog.restaurants
              .map(
                (restaurant) => DataRow(
                  cells: [
                    DataCell(Text(restaurant.name)),
                    DataCell(Text(restaurant.isOpen ? 'مفتوح' : 'مقفل')),
                    DataCell(Text('★ ${restaurant.rating}')),
                    DataCell(
                      Text(Money.format(restaurant.deliveryFeePiasters)),
                    ),
                    DataCell(
                      Text(Money.format(restaurant.minimumOrderPiasters)),
                    ),
                    DataCell(
                      Text(
                        '${restaurant.walletProvider.label} · ${restaurant.walletNumber}',
                      ),
                    ),
                    DataCell(
                      PopupMenuButton<String>(
                        tooltip: 'حالة المطعم',
                        onSelected: (status) async {
                          final failure = await context
                              .read<AdminCubit>()
                              .setRestaurantStatus(
                                restaurantId: restaurant.id,
                                status: status,
                                commissionRateBps: restaurant.commissionRateBps,
                              );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                failure?.message ?? 'تم تحديث حالة المطعم',
                              ),
                            ),
                          );
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'approved',
                            child: Text('اعتماد'),
                          ),
                          PopupMenuItem(
                            value: 'pending',
                            child: Text('قيد المراجعة'),
                          ),
                          PopupMenuItem(
                            value: 'suspended',
                            child: Text('تعليق'),
                          ),
                          PopupMenuItem(value: 'rejected', child: Text('رفض')),
                        ],
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _PaymentsSection extends StatelessWidget {
  const _PaymentsSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final pending = snapshot.orders
        .where(
          (order) =>
              order.paymentStatus == PaymentStatus.paymentSubmitted ||
              order.paymentStatus == PaymentStatus.refundPending,
        )
        .toList();

    if (pending.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text('مفيش مدفوعات أو استردادات معلقة دلوقتي.'),
        ),
      );
    }

    return Column(
      children: pending
          .map(
            (order) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(17),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFEF3C7),
                    foregroundColor: Color(0xFF92400E),
                    child: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  title: Text(
                    'طلب #${order.orderNumber} · ${Money.format(order.totalPiasters)}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    '${order.restaurant.name} · ${order.paymentStatus.label}',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'راجع حالة الدفع والاسترداد من جدول الطلبات',
                        ),
                      ),
                    ),
                    child: const Text('متابعة'),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _BalancesSection extends StatelessWidget {
  const _BalancesSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final wallet = snapshot.wallet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cards = [
              _Metric(
                label: 'الرصيد المتاح',
                value: Money.format(wallet.availablePiasters),
                hint: 'كل المطاعم',
              ),
              _Metric(
                label: 'المحجوز',
                value: Money.format(wallet.heldPiasters),
                hint: 'طلبات جارية',
              ),
              _Metric(
                label: 'نسبة العمولة',
                value: '${wallet.commissionRateBps / 100}%',
                hint: 'من قيمة الأكل',
              ),
            ];
            if (constraints.maxWidth < 760) {
              return Column(
                children: cards
                    .map(
                      (card) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: card,
                      ),
                    )
                    .toList(),
              );
            }
            return Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  Expanded(child: cards[i]),
                  if (i != cards.length - 1) const SizedBox(width: 14),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _TopupsSection(snapshot: snapshot),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ledger حركات الرصيد',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                ...wallet.entries.map(
                  (entry) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      entry.type.label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      entry.orderNumber == null
                          ? entry.reason ?? ''
                          : 'طلب #${entry.orderNumber}',
                    ),
                    trailing: Text(
                      '${entry.amountPiasters > 0 ? '+' : ''}${Money.format(entry.amountPiasters)}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TopupsSection extends StatelessWidget {
  const _TopupsSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final topups = snapshot.operations.topups;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'طلبات شحن رصيد العمولة',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            if (topups.isEmpty)
              const Text('مفيش طلبات شحن لسه.')
            else
              ...topups.map(
                (topup) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${topup.restaurantName} · ${Money.format(topup.amountPiasters)}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    'الحالة: ${topup.status} · المرسل: ${topup.senderWalletNumber ?? '-'} · المرجع: ${topup.transactionReference ?? '-'}',
                  ),
                  trailing: topup.status == 'pending'
                      ? Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => _review(context, topup.id, true),
                              child: const Text('اعتماد'),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  _review(context, topup.id, false),
                              child: const Text('رفض'),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _review(BuildContext context, String id, bool approve) async {
    final failure = await context.read<AdminCubit>().reviewTopup(
      id: id,
      approve: approve,
      rejectionReason: approve ? null : 'لم يتم التأكد من وصول التحويل',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ?? (approve ? 'تم اعتماد الشحن' : 'تم رفض الشحن'),
        ),
      ),
    );
  }
}

class _OffersSection extends StatelessWidget {
  const _OffersSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    if (snapshot.operations.offers.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text('مفيش عروض لسه.'),
        ),
      );
    }
    return Column(
      children: snapshot.operations.offers
          .map(
            (offer) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(17),
                  title: Text(
                    offer.title,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    '${offer.restaurantName} · ${offer.status}\n${offer.description}',
                  ),
                  isThreeLine: true,
                  trailing: offer.status == 'pending'
                      ? Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => _review(context, offer.id, true),
                              child: const Text('اعتماد'),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  _review(context, offer.id, false),
                              child: const Text('رفض'),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Future<void> _review(BuildContext context, String id, bool approve) async {
    final failure = await context.read<AdminCubit>().reviewOffer(
      id: id,
      approve: approve,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ?? (approve ? 'تم اعتماد العرض' : 'تم رفض العرض'),
        ),
      ),
    );
  }
}

class _ReviewsComplaintsSection extends StatelessWidget {
  const _ReviewsComplaintsSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'الشكاوى',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        if (snapshot.operations.complaints.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Text('مفيش شكاوى لسه.'),
            ),
          )
        else
          ...snapshot.operations.complaints.map(
            (complaint) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  title: Text(
                    complaint.subject,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text('${complaint.status}\n${complaint.details}'),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (status) => context
                        .read<AdminCubit>()
                        .updateComplaint(id: complaint.id, status: status),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'open', child: Text('مفتوحة')),
                      PopupMenuItem(
                        value: 'in_review',
                        child: Text('قيد المراجعة'),
                      ),
                      PopupMenuItem(value: 'resolved', child: Text('اتحلت')),
                      PopupMenuItem(value: 'closed', child: Text('مقفولة')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 22),
        const Text(
          'التقييمات',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        if (snapshot.operations.reviews.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Text('مفيش تقييمات لسه.'),
            ),
          )
        else
          ...snapshot.operations.reviews.map(
            (review) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${review.rating}')),
                  title: Text(
                    review.comment.isEmpty ? 'بدون تعليق' : review.comment,
                  ),
                  subtitle: Text(review.isHidden ? 'مخفي' : 'ظاهر للعملاء'),
                  trailing: OutlinedButton(
                    onPressed: () => context.read<AdminCubit>().setReviewHidden(
                      id: review.id,
                      hidden: !review.isHidden,
                    ),
                    child: Text(review.isHidden ? 'إظهار' : 'إخفاء'),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReportsSection extends StatelessWidget {
  const _ReportsSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تقارير الطلبات',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Text(
              'إجمالي الطلبات: ${snapshot.orders.length} · النشطة: ${snapshot.activeOrders} · المبيعات المتسلمة: ${Money.format(snapshot.salesPiasters)} · العمولة: ${Money.format(snapshot.commissionPiasters)}',
              style: const TextStyle(height: 1.7),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                final buffer = StringBuffer(
                  'order_number,restaurant,customer,total_piasters,commission_piasters,status,payment_status,created_at\n',
                );
                for (final order in snapshot.orders) {
                  buffer.writeln(
                    '${order.orderNumber},"${order.restaurant.name}","${order.customerName}",${order.totalPiasters},${order.commissionPiasters},${order.status.name},${order.paymentStatus.name},${order.createdAt.toIso8601String()}',
                  );
                }
                await Clipboard.setData(ClipboardData(text: buffer.toString()));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('اتنسخ تقرير CSV. الصقه في ملف أو Excel.'),
                  ),
                );
              },
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('نسخ تقرير CSV'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.snapshot});
  final AdminSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(22),
            child: Text(
              'إعدادات التشغيل الحالية: عمولة 5% من قيمة الأكل، مهلة دفع المحفظة 15 دقيقة، ومهلة رد المطعم 10 دقائق. تغيير القيم دي يتم من إعدادات كل مطعم أو تحديث النظام بعد اعتمادها.',
              style: TextStyle(height: 1.7),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'طلبات حذف الحساب',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        if (snapshot.operations.deletionRequests.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Text('مفيش طلبات حذف حساب لسه.'),
            ),
          )
        else
          ...snapshot.operations.deletionRequests.map(
            (request) => Card(
              child: ListTile(
                title: Text('مستخدم ${request.userId}'),
                subtitle: Text('${request.status} · ${request.reason ?? ''}'),
              ),
            ),
          ),
      ],
    );
  }
}
