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
  late SupabaseClient Function() client;
  SupabaseCloud cloudOf(SupabaseClient supabase) =>
      SupabaseCloud(supabase, beside: client);

  /// What was asked with a proof from Google, and as whom.
  late List<(Map<String, dynamic>, String?)> googled;

  /// The user that the Google account opens already.
  String? linkedTo;

  http.Response json(Object? body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: {
      'content-type': 'application/json',
      'x-supabase-api-version': '2024-01-01',
    },
  );

  http.Response session(String user, {bool google = false}) {
    String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
    final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return json({
      'access_token':
          '${part({'alg': 'ES256'})}.'
          '${part({'sub': user, 'exp': expires})}.c2ln',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'r-$user',
      'user': {
        'id': user,
        'aud': 'authenticated',
        'role': 'authenticated',
        'created_at': '2026-12-24T00:00:00Z',
        if (google) 'email': 'ann@example.com',
        'app_metadata': {
          if (google) 'providers': ['google'],
        },
        'user_metadata': {if (google) 'full_name': 'Ann'},
        'is_anonymous': !google,
      },
    });
  }

  /// What Supabase's sign-in answers: a new user every time.
  http.Response newUser() {
    if (!signInWorks) return json({'msg': 'Too many requests'}, status: 429);
    return session('user${++signIns}');
  }

  /// What it answers to a proof from Google, or when a session is renewed.
  http.Response token(Map<String, dynamic> body) {
    if (body['refresh_token'] case final String t) {
      final user = t.substring(2);
      return session(user, google: linkedTo == user);
    }
    if (body['link_identity'] != true) return session(linkedTo!, google: true);
    if (linkedTo != null) {
      return json({
        'code': 'identity_already_exists',
        'msg': 'Identity is already linked to another user',
      }, status: 422);
    }
    linkedTo = 'user$signIns';
    // The first answer knows little about the Google account yet.
    return session(linkedTo!);
  }

  setUp(() {
    requests = [];
    signIns = 0;
    signInWorks = true;
    signInWaitsFor = null;
    answer = (_) => json(null);
    linkedTo = null;
    client = () => SupabaseClient(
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
        if (request.url.path == '/auth/v1/token') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body.containsKey('id_token')) {
            googled.add((body, request.headers['Authorization']));
          }
          return token(body);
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
    supabase = client();
    googled = [];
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
    final cloud = cloudOf(supabase);
    await cloud.push(await cloud.connect(), [record('a')]);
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

  test('alerts are asked for by address, and give the last one', () async {
    final cloud = cloudOf(supabase);
    await cloud.connect();
    answer = (_) => json(20513);
    expect(await cloud.keepAlerts('my phone', [20514]), 20513);
    expect(requests.last.url.path, '/rest/v1/rpc/keep_alerts');
    expect(jsonDecode(requests.last.body), {
      'phone': 'my phone',
      'busy_days': [20514],
    });
    answer = (_) => http.Response('', 204);
    expect(await cloud.keepAlerts('my phone', []), isNull);
    await cloud.stopAlerts('my phone');
    expect(requests.last.url.path, '/rest/v1/rpc/stop_alerts');
    expect(jsonDecode(requests.last.body), {'phone': 'my phone'});
  });

  group('deleting the account', () {
    test('asks for nobody in particular, then forgets the account', () async {
      final cloud = cloudOf(supabase);
      await cloud.push(await cloud.connect(), [record('a')]);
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
      final cloud = cloudOf(supabase);
      await cloud.push(await cloud.connect(), [record('a')]);
      answer = (_) => json({'message': 'no'}, status: 500);
      await expectLater(cloud.deleteAccount(), throwsException);
      answer = (_) => throw http.ClientException('offline');
      await expectLater(cloud.deleteAccount(), throwsException);
      expect(cloud.accountId, 'user1');
    });

    test('is done once the server says so, whatever comes after', () async {
      final cloud = cloudOf(supabase);
      await cloud.push(await cloud.connect(), [record('a')]);
      answer = (r) => r.url.path.startsWith('/auth')
          ? throw http.ClientException('offline')
          : json(null);
      await cloud.deleteAccount();
      expect(cloud.accountId, isNull);
    });

    test('makes no account only to delete it', () async {
      await cloudOf(supabase).deleteAccount();
      expect(signIns, 0);
      expect(requests, isEmpty);
    });
  });

  group('signing in with Google', () {
    const proof = (idToken: 'from Google', nonce: 'once');

    test('links it to the hidden account, whose id stays', () async {
      final cloud = cloudOf(supabase);
      final hidden = await cloud.connect();
      expect(cloud.google, isNull);
      final token = supabase.auth.currentSession!.accessToken;
      expect(await cloud.linkGoogle(proof), isTrue);
      final (body, asked) = googled.single;
      expect(body['provider'], 'google');
      expect(body['id_token'], 'from Google');
      expect(body['nonce'], 'once');
      expect(asked, 'Bearer $token');
      expect(cloud.accountId, hidden);
      expect(cloud.google!.email, 'ann@example.com');
      expect(cloud.google!.name, 'Ann');
      expect(cloud.google!.stored, containsPair('full_name', 'Ann'));
    });

    test('leaves the hidden account alone when it opens another', () async {
      final cloud = cloudOf(supabase);
      await cloud.connect();
      linkedTo = 'old';
      expect(await cloud.linkGoogle(proof), isFalse);
      expect(cloud.accountId, 'user1');
      expect(cloud.google, isNull);
    });

    test('says when it did not work', () async {
      final cloud = cloudOf(supabase);
      signInWorks = false;
      await expectLater(cloud.linkGoogle(proof), throwsException);
    });

    test('opens the other account beside this one, then becomes it', () async {
      final cloud = cloudOf(supabase);
      await cloud.connect();
      linkedTo = 'old';
      final other = await cloud.open(proof);
      expect(other.accountId, 'old');
      expect(cloud.accountId, 'user1');
      answer = (_) => json([]);
      await other.pull('old');
      expect(
        requests.last.headers['Authorization'],
        isNot('Bearer ${supabase.auth.currentSession!.accessToken}'),
      );
      await cloud.become(other as SupabaseCloud);
      await other.close();
      expect(cloud.accountId, 'old');
      expect(cloud.google!.email, 'ann@example.com');
      await cloud.push('old', [record('a')]);
      expect(jsonDecode(requests.last.body), [containsPair('user_id', 'old')]);
    });

    test('records never go to an account that took its place', () async {
      final cloud = cloudOf(supabase);
      await cloud.push('old', [record('a')]);
      // The database refuses this, because the user is another one.
      expect(jsonDecode(requests.last.body), [containsPair('user_id', 'old')]);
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
    final cloud = cloudOf(supabase);
    final rows = await cloud.pull(await cloud.connect());
    expect(requests.first.url.queryParameters['user_id'], 'eq.user1');
    expect(rows, hasLength(1500));
    expect(rows.last.id, '1499');
    expect(rows.last.payload, '{"n":1}');
    expect(rows.last.synced, isTrue);
  });
}
