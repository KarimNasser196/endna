import 'package:equatable/equatable.dart';

enum LedgerEntryType {
  topup('شحن رصيد'),
  commissionHold('حجز عمولة'),
  commissionCapture('خصم عمولة'),
  commissionRelease('فك حجز عمولة'),
  manualAdjustment('تسوية أدمن');

  const LedgerEntryType(this.label);
  final String label;
}

class LedgerEntry extends Equatable {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amountPiasters,
    required this.createdAt,
    this.orderNumber,
    this.reason,
  });

  final String id;
  final LedgerEntryType type;
  final int amountPiasters;
  final DateTime createdAt;
  final String? orderNumber;
  final String? reason;

  @override
  List<Object?> get props => [id, type, amountPiasters];
}

class CommissionWallet extends Equatable {
  const CommissionWallet({
    required this.availablePiasters,
    required this.heldPiasters,
    required this.commissionRateBps,
    required this.creditLimitPiasters,
    this.entries = const [],
  });

  final int availablePiasters;
  final int heldPiasters;
  final int commissionRateBps;
  final int creditLimitPiasters;
  final List<LedgerEntry> entries;

  bool get isLow => availablePiasters <= 5000;
  bool get canAcceptOrders => availablePiasters > -creditLimitPiasters;

  CommissionWallet copyWith({
    int? availablePiasters,
    int? heldPiasters,
    List<LedgerEntry>? entries,
  }) {
    return CommissionWallet(
      availablePiasters: availablePiasters ?? this.availablePiasters,
      heldPiasters: heldPiasters ?? this.heldPiasters,
      commissionRateBps: commissionRateBps,
      creditLimitPiasters: creditLimitPiasters,
      entries: entries ?? this.entries,
    );
  }

  @override
  List<Object?> get props => [
    availablePiasters,
    heldPiasters,
    commissionRateBps,
    entries.length,
  ];
}
