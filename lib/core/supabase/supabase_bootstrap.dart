import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Initializes Supabase when URL + anon key are provided via `--dart-define`.
///
/// If credentials are missing, skips initialization so the local MVP can run.
Future<bool> initSupabaseIfConfigured() async {
  if (!SupabaseConfig.isConfigured) {
    debugPrint(
      'Supabase is not configured. '
      'Pass SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define to enable cloud. '
      'Continuing with local SharedPreferences data.',
    );
    return false;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonKey,
  );
  debugPrint('Supabase initialized.');
  return true;
}

/// Returns the shared client when initialized; otherwise `null`.
SupabaseClient? trySupabaseClient() {
  if (!SupabaseConfig.isConfigured) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
}
