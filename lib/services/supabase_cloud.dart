import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/database.dart';
import '../data/purchases.dart';
import '../data/record_cloud.dart';
import 'air_api.dart';

class SupabaseCloud implements RecordCloud {
  const SupabaseCloud(this._supabase, {required this._beside});
  final SupabaseClient _supabase;

  /// Makes a client that shares nothing with the first one and saves nothing
  /// on the device, to look into a second account.
  final SupabaseClient Function() _beside;

  /// The most rows Supabase returns per request.
  static const _page = 1000;

  @override
  Future<String> connect() => ensureUser(_supabase);

  @override
  Future<void> push(String account, List<RecordRow> records) async {
    await _supabase
        .from('records')
        .upsert(
          [
            for (final r in records)
              {
                'user_id': account,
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
  Future<List<RecordRow>> pull(String account) async {
    final result = <RecordRow>[];
    while (true) {
      final rows = await _supabase
          .from('records')
          .select()
          .eq('user_id', account)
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
  Future<int?> keepAlerts(String address, List<int> fullDays) => _supabase
      .rpc<int?>(
        'keep_alerts',
        params: {'phone': address, 'busy_days': fullDays},
      )
      .timeout(serverPatience);

  @override
  Future<void> stopAlerts(String address) => _supabase
      .rpc<void>('stop_alerts', params: {'phone': address})
      .timeout(serverPatience);

  @override
  Future<PurchaseAnswer> settlePurchases(
    List<StoreClaim> claims,
    List<HeldPurchase> held, {
    required bool take,
    String? payingAt,
    String? code,
  }) async {
    final response = await _supabase.functions
        .invoke(
          'purchases',
          body: {
            'claims': [for (final c in claims) c.toJson()],
            'held': [
              for (final h in held)
                {
                  'id': h.id,
                  'rev': h.rev,
                  'replaced': h.replaced,
                  'spent': h.spent,
                },
            ],
            'take': take,
            'payingAt': ?payingAt,
            'code': ?code,
          },
        )
        .timeout(serverPatience);
    final answer = response.data as Map<String, dynamic>;
    return PurchaseAnswer(
      purchases: [
        for (final p in answer['purchases'] as List)
          ?Purchase.fromJson(p as Map<String, dynamic>),
      ],
      elsewhere: answer['elsewhere'] == true,
      waiting: answer['waiting'] == true,
      giftWaiting: answer['giftWaiting'] == true,
      unfinished: answer['unfinished'] == true,
      known: {...(answer['known'] as List).cast<String>()},
      gifts: [
        for (final g in answer['gifts'] as List? ?? const [])
          ?GivenGift.fromJson(g as Map<String, dynamic>),
      ],
      code: CodeResult.values.asNameMap()[answer['code']],
    );
  }

  @override
  String? get accountId => _supabase.auth.currentUser?.id;

  @override
  GoogleAccount? get google {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;
    final identity = user.identities
        ?.where((i) => i.provider == OAuthProvider.google.name)
        .firstOrNull;
    final providers = user.appMetadata['providers'];
    final isLinked =
        providers is List && providers.contains(OAuthProvider.google.name);
    if (identity == null && !isLinked) return null;
    final stored = {...?user.userMetadata, ...?identity?.identityData};
    return GoogleAccount(
      email: user.email ?? stored['email'] as String?,
      name: (stored['full_name'] ?? stored['name']) as String?,
      stored: stored,
    );
  }

  @override
  Future<bool> linkGoogle(GoogleProof proof) async {
    await connect();
    try {
      await _supabase.auth
          .linkIdentityWithIdToken(
            provider: OAuthProvider.google,
            idToken: proof.idToken,
            nonce: proof.nonce,
          )
          .timeout(serverPatience);
    } on AuthException catch (e) {
      if (e.code == ErrorCode.identityAlreadyExists.code) return false;
      rethrow;
    }
    // Only a new session knows that the account is not hidden any more, and
    // the email address. It would come by itself within an hour.
    try {
      await _supabase.auth.refreshSession().timeout(serverPatience);
    } on Exception catch (e) {
      debugPrint('Linked, but the session is still the old one: $e');
    }
    return true;
  }

  @override
  Future<RecordCloud> open(GoogleProof proof) async {
    final other = SupabaseCloud(_beside(), beside: _beside);
    try {
      await other._supabase.auth
          .signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: proof.idToken,
            nonce: proof.nonce,
          )
          .timeout(serverPatience);
      return other;
    } catch (_) {
      await other.close();
      rethrow;
    }
  }

  @override
  Future<void> become(SupabaseCloud other) async {
    await _supabase.auth
        .recoverSession(jsonEncode(other._supabase.auth.currentSession))
        .timeout(serverPatience);
  }

  @override
  Future<void> close() => _supabase.dispose();

  @override
  Future<void> deleteAccount() async {
    if (accountId == null) return;
    await _supabase.rpc<void>('delete_my_account').timeout(serverPatience);
    // Its keys are of no use now.
    await leave();
  }

  /// The phone forgets its keys first and then tells the server, which may not
  /// answer, for example for a user who is gone.
  @override
  Future<void> leave() async {
    try {
      await _supabase.auth.signOut().timeout(serverPatience);
    } on Exception catch (e) {
      debugPrint('Signed out on this device only: $e');
    }
  }
}
