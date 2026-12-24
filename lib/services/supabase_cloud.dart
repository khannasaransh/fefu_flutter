import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database.dart';
import '../data/record_cloud.dart';
import 'air_api.dart';

class SupabaseCloud implements RecordCloud {
  const SupabaseCloud(this._supabase);
  final SupabaseClient _supabase;

  /// The most rows Supabase returns per request.
  static const _page = 1000;

  @override
  Future<void> push(List<RecordRow> records) async {
    final user = await ensureUser(_supabase);
    await _supabase
        .from('records')
        .upsert(
          [
            for (final r in records)
              {
                'user_id': user,
                'id': r.id,
                'kind': r.kind,
                'at': r.at,
                'day': r.day,
                'payload': jsonDecode(r.payload),
              },
          ],
          onConflict: 'user_id,id',
          ignoreDuplicates: true,
        )
        .timeout(serverPatience);
  }

  @override
  Future<List<RecordRow>> pull() async {
    await ensureUser(_supabase);
    final result = <RecordRow>[];
    while (true) {
      final rows = await _supabase
          .from('records')
          .select()
          .order('at')
          .order('id')
          .range(result.length, result.length + _page - 1)
          .timeout(serverPatience);
      result.addAll([
        for (final r in rows)
          RecordRow(
            id: r['id'] as String,
            kind: r['kind'] as String,
            at: r['at'] as int,
            day: r['day'] as int,
            payload: jsonEncode(r['payload']),
            synced: true,
          ),
      ]);
      if (rows.length < _page) return result;
    }
  }

  @override
  String? get accountId => _supabase.auth.currentUser?.id;

  @override
  Future<void> deleteAccount() async {
    if (accountId == null) return;
    await _supabase.rpc<void>('delete_my_account').timeout(serverPatience);
    // Its keys are of no use now. The phone forgets them first and then tells
    // the server, which may not answer for a user who is gone.
    try {
      await _supabase.auth.signOut().timeout(serverPatience);
    } on Exception catch (e) {
      debugPrint('Signed out on this device only: $e');
    }
  }
}
