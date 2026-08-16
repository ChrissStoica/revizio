import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/notification_outbox_item.dart';

/// Read-only client access to notification outbox (inbox + delivery status).
/// Writes (enqueue / send) are server-side only.
class NotificationOutboxRepository {
  NotificationOutboxRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<NotificationOutboxItem>> listInAppForCompany(
    String companyId, {
    int limit = 100,
  }) async {
    final rows = await _db
        .from('notification_outbox')
        .select()
        .eq('company_id', companyId)
        .eq('channel', 'in_app')
        .order('created_at', ascending: false)
        .limit(limit);
    return (rows as List<dynamic>)
        .map(
          (e) => NotificationOutboxItem.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<int> countUnreadInApp(String companyId) async {
    final rows = await _db
        .from('notification_outbox')
        .select('id')
        .eq('company_id', companyId)
        .eq('channel', 'in_app')
        .isFilter('read_at', null);
    return (rows as List<dynamic>).length;
  }

  Future<void> markRead(String id) async {
    await _db.rpc('mark_notification_outbox_read', params: {'p_id': id});
  }
}
