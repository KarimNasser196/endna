import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

enum RealtimeTable {
  orders('orders'),
  payments('payments'),
  refunds('refunds'),
  commissionWallets('restaurant_commission_wallets'),
  topupRequests('topup_requests'),
  restaurants('restaurants'),
  menuItems('menu_items'),
  offers('offers');

  const RealtimeTable(this.tableName);

  final String tableName;
}

/// Listens to Supabase Postgres changes and exposes them as table-level
/// signals. Consumers reload their authoritative data instead of trusting
/// partial realtime payloads.
class RealtimeSyncService {
  RealtimeSyncService(this._client);

  final SupabaseClient _client;
  final _controller = StreamController<RealtimeTable>.broadcast();
  RealtimeChannel? _channel;
  String? _activeKey;

  Stream<RealtimeTable> get changes => _controller.stream;

  Future<void> start({required String userId, required String appRole}) async {
    final key = '$appRole:$userId';
    if (_activeKey == key && _channel != null) return;
    await stop();
    _activeKey = key;

    var channel = _client.channel('endna-sync-$appRole-$userId');
    for (final table in RealtimeTable.values) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table.tableName,
        callback: (_) {
          if (!_controller.isClosed) _controller.add(table);
        },
      );
    }
    _channel = channel..subscribe();
  }

  Future<void> stop() async {
    final channel = _channel;
    _channel = null;
    _activeKey = null;
    if (channel != null) {
      await _client.removeChannel(channel);
    }
  }
}
