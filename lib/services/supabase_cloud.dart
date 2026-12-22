import 'dart:convert';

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
        );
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
          .range(result.length, result.length + _page - 1);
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
}
