import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../addresses/domain/entities/customer_address.dart';
import '../../addresses/presentation/address_picker_page.dart';
import '../../addresses/presentation/cubit/address_cubit.dart';
import '../../auth/presentation/auth_page.dart';
import '../../auth/presentation/cubit/auth_cubit.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';
import '../../../core/widgets/endna_widgets.dart';
import '../../cart/domain/entities/cart.dart';
import '../../cart/presentation/cubit/cart_cubit.dart';
import 'order_tracking_page.dart';
import 'wallet_payment_page.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _landmarkController = TextEditingController();
  PaymentMethod _paymentMethod = PaymentMethod.wallet;
  bool _submitting = false;
  bool _prefilledFromProfile = false;
  bool _savedAddressApplied = false;
  String _areaName = 'إنشاص الرمل';
  double? _latitude;
  double? _longitude;
  String? _selectedAddressId;
  bool _saveAddress = true;
  bool _isDefaultAddress = false;
  String _addressLabel = 'البيت';
  String? _idempotencyKey;
  String? _idempotencyFingerprint;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilledFromProfile) return;
    _prefilledFromProfile = true;
    final user = context.read<AuthCubit>().currentUser;
    if (user != null) {
      _nameController.text = user.fullName;
      _phoneController.text = user.phone ?? '';
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await context.read<AddressCubit>().load(silent: true);
        if (!mounted || _savedAddressApplied) return;
        final saved = context.read<AddressCubit>().selectedAddress;
        if (saved != null) _applyAddress(saved);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تأكيد الطلب')),
      body: BlocBuilder<CartCubit, Cart>(
        builder: (context, state) {
          if (state.isEmpty || state.restaurant == null) {
            return const Center(child: Text('السلة فاضية'));
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'طلبك من ${state.restaurant!.name}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...state.items.map(
                          (cartItem) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${cartItem.item.name} × ${cartItem.quantity}',
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'تقليل الكمية',
                                  onPressed: () => context
                                      .read<CartCubit>()
                                      .changeQuantity(cartItem.item.id, -1),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                IconButton(
                                  tooltip: 'زيادة الكمية',
                                  onPressed: () => context
                                      .read<CartCubit>()
                                      .changeQuantity(cartItem.item.id, 1),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                                SizedBox(
                                  width: 74,
                                  child: Text(
                                    Money.format(cartItem.totalPiasters),
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(),
                        SummaryRow(
                          label: 'قيمة الأكل',
                          value: Money.format(state.subtotalPiasters),
                        ),
                        SummaryRow(
                          label: 'رسوم التوصيل',
                          value: Money.format(state.deliveryFeePiasters),
                        ),
                        SummaryRow(
                          label: 'الإجمالي',
                          value: Money.format(state.totalPiasters),
                          isTotal: true,
                        ),
                        if (!state.meetsMinimum) ...[
                          const SizedBox(height: 10),
                          EndnaAlert(
                            title: 'لسه ما وصلتش للحد الأدنى',
                            message:
                                'فاضلك ${Money.format(state.remainingForMinimum)} عشان تقدر تطلب من المطعم ده.',
                            tone: StatusTone.warning,
                            icon: Icons.shopping_basket_outlined,
                          ),
                        ],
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
                          'التوصيل',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 14),
                        BlocConsumer<AddressCubit, AddressState>(
                          listener: (context, addressState) {
                            if (_savedAddressApplied) return;
                            final saved = switch (addressState) {
                              AddressLoaded(:final selectedAddress) =>
                                selectedAddress,
                              _ => null,
                            };
                            if (saved != null) _applyAddress(saved);
                          },
                          builder: (context, addressState) {
                            final addresses = switch (addressState) {
                              AddressLoaded(:final addresses) => addresses,
                              _ => const <CustomerAddress>[],
                            };
                            if (addresses.isEmpty) {
                              return const EndnaAlert(
                                title: 'حدد عنوانك مرة واحدة',
                                message: 'استخدم GPS أو الخريطة، وهنحفظ العنوان بعد تسجيل الدخول عشان تختاره بسرعة المرة الجاية.',
                                icon: Icons.location_on_outlined,
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'هنوصل على أنهي عنوان؟',
                                  style: TextStyle(fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final address in addresses)
                                      ChoiceChip(
                                        label: Text(
                                          address.isDefault
                                              ? '${address.label} · الأساسي'
                                              : address.label,
                                        ),
                                        selected:
                                            _selectedAddressId == address.id,
                                        onSelected: (_) {
                                          context.read<AddressCubit>().select(
                                            address.id,
                                          );
                                          _applyAddress(address);
                                        },
                                      ),
                                    ActionChip(
                                      avatar: const Icon(Icons.add, size: 18),
                                      label: const Text('عنوان آخر'),
                                      onPressed: _pickAddress,
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _pickAddress,
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('حدد الموقع على الخريطة أو GPS'),
                        ),
                        if (_latitude != null && _longitude != null) ...[
                          const SizedBox(height: 8),
                          const Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                color: AppColors.green,
                                size: 19,
                              ),
                              SizedBox(width: 7),
                              Text('تم تحديد نقطة التوصيل على الخريطة'),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _nameController,
                          onChanged: (_) => _saveAddress = true,
                          decoration: const InputDecoration(labelText: 'الاسم'),
                          validator: _required,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) => _saveAddress = true,
                          decoration: const InputDecoration(
                            labelText: 'رقم الهاتف',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().length < 11) {
                              return 'اكتب رقم هاتف صحيح';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _addressController,
                          onChanged: (_) => _saveAddress = true,
                          decoration: const InputDecoration(
                            labelText: 'العنوان',
                          ),
                          validator: _required,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _landmarkController,
                          onChanged: (_) => _saveAddress = true,
                          decoration: const InputDecoration(
                            labelText: 'علامة مميزة (اختياري)',
                            hintText: 'مثال: البيت اللي قدامه شجرة كبيرة',
                          ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _saveAddress,
                          onChanged: (value) =>
                              setState(() => _saveAddress = value ?? false),
                          title: const Text('احفظ العنوان ده لطلباتي الجاية'),
                          subtitle: Text('اسم العنوان: $_addressLabel'),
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
                          'هتدفع إزاي؟',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 13),
                        Row(
                          children: [
                            Expanded(
                              child: _PaymentOption(
                                title: 'كاش',
                                subtitle: 'ادفع للدليفري عند الاستلام',
                                icon: Icons.payments_outlined,
                                selected: _paymentMethod == PaymentMethod.cash,
                                onTap: () => setState(
                                  () => _paymentMethod = PaymentMethod.cash,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _PaymentOption(
                                title: 'محفظة إلكترونية',
                                subtitle: 'حوّل لرقم كاش المطعم مباشرة',
                                icon: Icons.account_balance_wallet_outlined,
                                selected:
                                    _paymentMethod == PaymentMethod.wallet,
                                onTap: () => setState(
                                  () => _paymentMethod = PaymentMethod.wallet,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: state.meetsMinimum && !_submitting
                      ? () => _confirm(state)
                      : null,
                  child: Text(
                    _submitting
                        ? 'جاري تأكيد الطلب…'
                        : _paymentMethod == PaymentMethod.wallet
                        ? 'أكّد الطلب وحوّل بالمحفظة — ${Money.format(state.totalPiasters)}'
                        : 'أكّد الطلب — ${Money.format(state.totalPiasters)}',
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'بالضغط على تأكيد الطلب أنت موافق على سياسة الدفع والإلغاء والاسترداد.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, height: 1.6),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _applyAddress(CustomerAddress address) {
    _savedAddressApplied = true;
    _saveAddress = false;
    setState(() {
      _selectedAddressId = address.id;
      _addressLabel = address.label;
      _areaName = address.areaName;
      _latitude = address.latitude;
      _longitude = address.longitude;
      _isDefaultAddress = address.isDefault;
      _nameController.text = address.recipientName;
      _phoneController.text = address.phone;
      _addressController.text = address.address;
      _landmarkController.text = address.landmark ?? '';
    });
  }

  Future<void> _pickAddress() async {
    final result = await Navigator.of(context).push<AddressPickerResult>(
      MaterialPageRoute(builder: (_) => const AddressPickerPage()),
    );
    if (!mounted || result == null) return;
    _savedAddressApplied = true;
    setState(() {
      _selectedAddressId = null;
      _addressLabel = result.label;
      _areaName = result.areaName;
      _latitude = result.latitude;
      _longitude = result.longitude;
      _isDefaultAddress = result.isDefault;
      _addressController.text = result.address;
      _landmarkController.text = result.landmark ?? '';
      _saveAddress = true;
    });
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) return 'الحقل ده مطلوب';
    return null;
  }

  Future<void> _confirm(Cart state) async {
    if (!_formKey.currentState!.validate()) return;
    if (context.read<AuthCubit>().currentUser == null) {
      final signedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: const AuthPage(title: 'سجل دخول عشان تأكد طلبك'),
          ),
        ),
      );
      if (!mounted || signedIn != true) return;
      final user = context.read<AuthCubit>().currentUser;
      if (user != null) {
        if (_nameController.text.trim().isEmpty) {
          _nameController.text = user.fullName;
        }
        if (_phoneController.text.trim().isEmpty) {
          _phoneController.text = user.phone ?? '';
        }
      }
    }
    await context.read<AddressCubit>().load(silent: true);
    if (!mounted) return;
    if (_saveAddress) {
      await context.read<AddressCubit>().save(
        CustomerAddress(
          id: _selectedAddressId,
          label: _addressLabel,
          recipientName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          areaName: _areaName,
          address: _addressController.text.trim(),
          landmark: _landmarkController.text.trim().isEmpty
              ? null
              : _landmarkController.text.trim(),
          latitude: _latitude,
          longitude: _longitude,
          isDefault: _isDefaultAddress,
        ),
      );
      if (!mounted) return;
    }
    setState(() => _submitting = true);

    final order = await context.read<OrdersCubit>().create(
      CreateOrderParams(
        cart: state,
        customerName: _nameController.text.trim(),
        customerPhone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        landmark: _landmarkController.text.trim().isEmpty
            ? null
            : _landmarkController.text.trim(),
        paymentMethod: _paymentMethod,
        deliveryArea: _areaName,
        deliveryLatitude: _latitude,
        deliveryLongitude: _longitude,
        idempotencyKey: _stableIdempotencyKey(state),
      ),
    );

    if (!mounted) return;
    if (order == null) {
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('معرفناش نأكد الطلب. جرّب تاني.')),
      );
      return;
    }
    _idempotencyKey = null;
    _idempotencyFingerprint = null;
    context.read<CartCubit>().clear();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<OrdersCubit>(),
          child: _paymentMethod == PaymentMethod.wallet
              ? WalletPaymentPage(order: order)
              : OrderTrackingPage(order: order),
        ),
      ),
    );
  }

  String _stableIdempotencyKey(Cart state) {
    final fingerprint = [
      state.restaurant?.id ?? '',
      for (final item in state.items)
        '${item.item.id}:${item.quantity}:${item.notes ?? ''}',
      _paymentMethod.name,
      _phoneController.text.trim(),
      _addressController.text.trim(),
      _areaName,
      _latitude,
      _longitude,
    ].join('|');
    if (_idempotencyKey == null || _idempotencyFingerprint != fingerprint) {
      _idempotencyKey = const Uuid().v4();
      _idempotencyFingerprint = fingerprint;
    }
    return _idempotencyKey!;
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDF4) : Colors.white,
          border: Border.all(
            color: selected ? AppColors.green : AppColors.line,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.green),
            const SizedBox(height: 9),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
