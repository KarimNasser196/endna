import 'package:endna/core/services/realtime_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('realtime tables cover orders payments wallet and catalog', () {
    expect(
      RealtimeTable.values.map((table) => table.tableName),
      containsAll([
        'orders',
        'payments',
        'refunds',
        'restaurant_commission_wallets',
        'topup_requests',
        'restaurants',
        'menu_items',
        'offers',
      ]),
    );
  });
}
