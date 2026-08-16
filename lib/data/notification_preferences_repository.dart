import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/notification_preferences.dart';

/// Cloud access for company notification preferences.
class NotificationPreferencesRepository {
  NotificationPreferencesRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<NotificationPreferences> ensureMine() async {
    final row = await _db.rpc('ensure_my_notification_preferences');
    return NotificationPreferences.fromJson(
      Map<String, dynamic>.from(row as Map),
    );
  }

  Future<NotificationPreferences?> fetchCompanyDefault(String companyId) async {
    final row = await _db
        .from('notification_preferences')
        .select()
        .eq('company_id', companyId)
        .isFilter('user_id', null)
        .maybeSingle();
    if (row == null) return null;
    return NotificationPreferences.fromJson(Map<String, dynamic>.from(row));
  }

  Future<NotificationPreferences> update(NotificationPreferences prefs) async {
    final rows = await _db
        .from('notification_preferences')
        .update(prefs.toSupabaseUpdateJson())
        .eq('id', prefs.id)
        .eq('company_id', prefs.companyId)
        .select()
        .single();
    return NotificationPreferences.fromJson(Map<String, dynamic>.from(rows));
  }
}
