import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/injection_container.dart';
import '../../../core/services/receipt_upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../orders/domain/entities/order_entities.dart';
import '../../orders/presentation/cubit/orders_cubit.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/endna_widgets.dart';
import 'order_tracking_page.dart';

class WalletPaymentPage extends StatefulWidget {
  const WalletPaymentPage({super.key, required this.order});

  final EndnaOrder order;

  @override
  State<WalletPaymentPage> createState() => _WalletPaymentPageState();
}

class _WalletPaymentPageState extends State<WalletPaymentPage> {
  final _senderController = TextEditingController();
  final _referenceController = TextEditingController();
  late int _secondsLeft;
  Timer? _timer;
  Uint8List? _receiptBytes;
  String? _receiptName;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _secondsLeft = AppConstants.paymentWindowMinutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _secondsLeft == 0) return;
      setState(() => _secondsLeft--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _senderController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  String get _timerLabel {
    final minutes = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.order.restaurant;

    return Scaffold(
      appBar: AppBar(title: const Text('ادفع بالمحفظة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'حوّل قبل انتهاء المهلة',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  _timerLabel,
                  style: const TextStyle(
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${restaurant.walletProvider.label} — باسم ${restaurant.walletAccountName}',
                  style: const TextStyle(color: Color(0xFFBBF7D0)),
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    restaurant.walletNumber,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'المبلغ المطلوب بالضبط',
                      style: TextStyle(color: Colors.white),
                    ),
                    Text(
                      Money.format(widget.order.totalPiasters),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () =>
                            _copy(restaurant.walletNumber, 'اتنسخ رقم المحفظة'),
                        child: const Text('نسخ الرقم'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => _copy(
                          (widget.order.totalPiasters / 100).toStringAsFixed(0),
                          'اتنسخ المبلغ',
                        ),
                        child: const Text('نسخ المبلغ'),
                      ),
                    ),
                  ],
                ),
              ],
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
                    'اعمل إيه؟',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  _step(1, 'انسخ رقم محفظة المطعم والمبلغ.'),
                  _step(
                    2,
                    'حوّل المبلغ كامل من محفظتك. رسوم التحويل عليك ومش هتتخصم من مبلغ الطلب.',
                  ),
                  _step(3, 'ارجع هنا واضغط «حوّلت» واكتب رقمك ومرجع العملية.'),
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
                    'أكد التحويل',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _senderController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم المحفظة اللي حوّلت منها',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _referenceController,
                    decoration: const InputDecoration(
                      labelText: 'مرجع العملية',
                      hintText: 'مثال: 84736291',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickReceipt,
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(
                      _receiptName == null
                          ? 'إرفاق صورة الإيصال (اختياري)'
                          : 'تم إرفاق الإيصال: $_receiptName',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                    ),
                    child: Text(
                      _submitting ? 'جاري الإرسال…' : 'حوّلت — أرسل للمطعم',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const EndnaAlert(
            title: 'المطعم لازم يؤكد الاستلام',
            message: 'رفع صورة الإيصال لوحده مش معناه إن الدفع اتأكد. الطلب هيبدأ تجهيزه بعد ما المطعم يراجع محفظته.',
            tone: StatusTone.warning,
            icon: Icons.verified_user_outlined,
          ),
        ],
      ),
    );
  }

  Widget _step(int number, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.orange,
            foregroundColor: Colors.white,
            child: Text(
              '$number',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(child: Text(text, style: const TextStyle(height: 1.6))),
        ],
      ),
    );
  }

  Future<void> _copy(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) _showMessage(message);
  }

  Future<void> _pickReceipt() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 82,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      _showMessage('صورة الإيصال أكبر من 5 ميجا. اختار صورة أصغر.');
      return;
    }
    setState(() {
      _receiptBytes = bytes;
      _receiptName = picked.name;
    });
  }

  Future<void> _submit() async {
    if (_senderController.text.trim().length < 11) {
      _showMessage('اكتب رقم المحفظة اللي حوّلت منها صح');
      return;
    }
    setState(() => _submitting = true);
    UploadedReceipt? receipt;
    try {
      if (_receiptBytes != null) {
        receipt = await sl<ReceiptUploadService>().uploadOrderReceipt(
          orderId: widget.order.id,
          bytes: _receiptBytes!,
          fileName: _receiptName ?? 'receipt.jpg',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
        _showMessage('معرفناش نرفع صورة الإيصال. جرّب تاني.');
      }
      return;
    }
    if (!mounted) return;
    final updatedOrder = await context.read<OrdersCubit>().submitPayment(
      orderId: widget.order.id,
      senderWalletNumber: _senderController.text.trim(),
      transactionReference: _referenceController.text.trim(),
      receiptPath: receipt?.path,
      receiptSha256: receipt?.sha256,
    );
    if (mounted) setState(() => _submitting = false);
    if (!mounted) return;
    if (updatedOrder == null) {
      _showMessage('معرفناش نبعت تأكيد الدفع. جرّب تاني.');
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<OrdersCubit>(),
          child: OrderTrackingPage(order: updatedOrder),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
