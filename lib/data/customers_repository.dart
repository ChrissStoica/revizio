import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_bootstrap.dart';
import '../models/customer.dart';

class CustomersRepository {
  CustomersRepository({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db {
    final c = client ?? trySupabaseClient();
    if (c == null) {
      throw StateError('Supabase is not configured.');
    }
    return c;
  }

  Future<List<Customer>> list() async {
    final rows = await _db
        .from('customers')
        .select()
        .order('company_name');
    return (rows as List<dynamic>)
        .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<int> count() async {
    final rows = await _db.from('customers').select('id');
    return (rows as List<dynamic>).length;
  }

  /// Creates a customer for [companyId]. Client-supplied id/companyId are ignored.
  Future<Customer> create({
    required String companyId,
    required Customer draft,
  }) async {
    final payload = draft.toSupabaseJson(includeId: false)
      ..['company_id'] = companyId
      ..remove('id');

    final row = await _db
        .from('customers')
        .insert(payload)
        .select()
        .single();
    return Customer.fromJson(Map<String, dynamic>.from(row));
  }

  Future<Customer> update(Customer customer) async {
    final payload = customer.toSupabaseJson(includeId: false)
      ..remove('company_id'); // company_id must not change from client

    final row = await _db
        .from('customers')
        .update(payload)
        .eq('id', customer.id)
        .select()
        .single();
    return Customer.fromJson(Map<String, dynamic>.from(row));
  }

  /// Deletes customer; associated revisions cascade via FK.
  Future<void> delete(String customerId) async {
    await _db.from('customers').delete().eq('id', customerId);
  }
}
