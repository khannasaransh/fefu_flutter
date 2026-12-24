import 'dart:async';
import 'dart:convert';

import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/services/air_api.dart';
import 'package:airapp_flutter/services/supabase_cloud.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<http.Request> requests;
  late int signIns;
  late bool signInWorks;
  Future<void>? signInWaitsFor;
  late http.Response Function(http.Request) answer;
  late SupabaseClient supabase;

  http.Response json(Object? body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  /// What Supabase's sign-in answers: a new user every time.
  http.Response newUser() {
    if (!signInWorks) return json({'msg': 'Too many requests'}, status: 429);
    signIns++;
    String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
    final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return json({
      'access_token':
          '${part({'alg': 'ES256'})}.'
          '${part({'sub': 'user$signIns', 'exp': expires})}.c2ln',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'r$signIns',
      'user': {
        'id': 'user$signIns',
        'aud': 'authenticated',
        'role': 'authenticated',
        'created_at': '2026-12-24T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
        'is_anonymous': true,
      },
    });
  }

  setUp(() {
    requests = [];
    signIns = 0;
    signInWorks = true;
    signInWaitsFor = null;
    answer = (_) => json(null);
    supabase = SupabaseClient(
      'https://abc.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/signup') {
          await signInWaitsFor;
          return newUser();
        }
        requests.add(request);
        final reply = answer(request);
        return http.Response.bytes(
          reply.bodyBytes,
          reply.statusCode,
          headers: reply.headers,
          request: request,
        );
      }),
    );
  });
  tearDown(() => supabase.dispose());

  test('two questions at once make only one hidden account', () async {
    answer = (r) => json(
      r.body.contains('search') ? {'places': <Object>[]} : {'hours': {}},
    );
    final air = ServerAirApi(supabase);
    await Future.wait([
      air.search('Delhi'),
      air.hourly('28.7,77.2', fromDay: 1, toDay: 2),
    ]);
    expect(signIns, 1);
    expect(requests, hasLength(2));
  });

  test('a sign-in that failed is tried again next time', () async {
    final air = ServerAirApi(supabase);
    answer = (_) => json({'places': <Object>[]});
    signInWorks = false;
    await expectLater(air.search('Delhi'), throwsA(isA<Exception>()));
    signInWorks = true;
    expect(await air.search('Delhi'), isEmpty);
  });

  test('a slow sign-in is waited for again, not started twice', () {
    fakeAsync((async) {
      final slow = Completer<void>();
      signInWaitsFor = slow.future;
      Object? failure;
      ensureUser(supabase).then(
        (_) {},
        onError: (Object e) {
          failure = e;
        },
      );
      async.elapse(serverPatience * 2);
      expect(failure, isA<TimeoutException>());
      String? user;
      ensureUser(supabase).then((id) => user = id);
      async.flushMicrotasks();
      slow.complete();
      async.elapse(const Duration(seconds: 1));
      expect(user, 'user1');
      expect(signIns, 1);
    });
  });

  test('asks for air as the signed-in user', () async {
    answer = (_) => json({
      'hours': {'480000': 12.5, '480001': 13},
    });
    final hours = await ServerAirApi(
      supabase,
    ).hourly('28.7,77.2', fromDay: 20000, toDay: 20000);
    expect(hours, {480000: 12.5, 480001: 13.0});
    final asked = requests.single;
    expect(asked.url.path, '/functions/v1/air');
    expect(
      asked.headers['Authorization'],
      'Bearer ${supabase.auth.currentSession!.accessToken}',
    );
    expect(asked.headers['apikey'], 'sb_publishable_test');
  });

  test('a refusal is an exception, so the app keeps what it has', () async {
    answer = (_) => json({'error': 'Too many requests today'}, status: 429);
    await expectLater(
      ServerAirApi(supabase).hourly('28.7,77.2', fromDay: 1, toDay: 1),
      throwsA(isA<Exception>()),
    );
  });

  RecordRow record(String id) => RecordRow(
    id: id,
    kind: 'smoke',
    at: 1,
    day: 20000,
    payload: '{"n":1}',
    synced: false,
  );

  test('records are added under the user and never overwritten', () async {
    await SupabaseCloud(supabase).push([record('a')]);
    final sent = requests.single;
    expect(sent.method, 'POST');
    expect(sent.url.path, '/rest/v1/records');
    expect(sent.headers['Prefer'], contains('resolution=ignore-duplicates'));
    expect(jsonDecode(sent.body), [
      {
        'user_id': 'user1',
        'id': 'a',
        'kind': 'smoke',
        'at': 1,
        'day': 20000,
        'payload': {'n': 1},
      },
    ]);
  });

  group('deleting the account', () {
    test('asks for nobody in particular, then forgets the account', () async {
      final cloud = SupabaseCloud(supabase);
      await cloud.push([record('a')]);
      final token = supabase.auth.currentSession!.accessToken;
      expect(cloud.accountId, 'user1');
      requests.clear();

      await cloud.deleteAccount();
      final asked = requests.first;
      expect(asked.method, 'POST');
      expect(asked.url.path, '/rest/v1/rpc/delete_my_account');
      expect(asked.headers['Authorization'], 'Bearer $token');
      expect(asked.body, isNot(contains('user1')));
      expect(cloud.accountId, isNull);
    });

    test('keeps the account when the server refuses or is away', () async {
      final cloud = SupabaseCloud(supabase);
      await cloud.push([record('a')]);
      answer = (_) => json({'message': 'no'}, status: 500);
      await expectLater(cloud.deleteAccount(), throwsException);
      answer = (_) => throw http.ClientException('offline');
      await expectLater(cloud.deleteAccount(), throwsException);
      expect(cloud.accountId, 'user1');
    });

    test('is done once the server says so, whatever comes after', () async {
      final cloud = SupabaseCloud(supabase);
      await cloud.push([record('a')]);
      answer = (r) => r.url.path.startsWith('/auth')
          ? throw http.ClientException('offline')
          : json(null);
      await cloud.deleteAccount();
      expect(cloud.accountId, isNull);
    });

    test('makes no account only to delete it', () async {
      await SupabaseCloud(supabase).deleteAccount();
      expect(signIns, 0);
      expect(requests, isEmpty);
    });
  });

  test('fetches every record when there are more than one page', () async {
    answer = (r) {
      final from = int.parse(r.url.queryParameters['offset']!);
      return json([
        for (var i = from; i < 1500 && i < from + 1000; i++)
          {
            'user_id': 'user1',
            'id': '$i',
            'kind': 'smoke',
            'at': i,
            'day': 20000,
            'payload': {'n': 1},
          },
      ]);
    };
    final rows = await SupabaseCloud(supabase).pull();
    expect(rows, hasLength(1500));
    expect(rows.last.id, '1499');
    expect(rows.last.payload, '{"n":1}');
    expect(rows.last.synced, isTrue);
  });
}
