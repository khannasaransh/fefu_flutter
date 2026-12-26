// Checks a connected Supabase project from the outside, as two users and as a
// stranger. Run it after connecting (README.md): dart run tool/check_server.dart
//
// It deletes its two hidden accounts at the end, which is a check of its own. If
// it stops before that, delete them in the dashboard under Authentication.
//
// Another settings file can be named, for example for a test project.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

late final String url, key;
var failures = 0;

typedef Reply = ({int status, Object? body});

Future<void> main(List<String> args) async {
  final file = args.firstOrNull ?? 'server.json';
  final settings =
      jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
  url = settings['SUPABASE_URL'] as String;
  key = settings['SUPABASE_KEY'] as String;
  if (url.isEmpty || key.isEmpty) {
    stderr.writeln('$file is not filled in yet.');
    exit(1);
  }

  final (ann, bob) = (await signIn(), await signIn());
  report(
    'Two users can sign in without a login screen',
    ann != null && bob != null,
    'Send the settings with: npx supabase config push',
  );
  if (ann == null || bob == null) exit(1);

  // Air, for Delhi.
  final hour = DateTime.now().millisecondsSinceEpoch ~/ 3600000;
  Future<Reply> air(String? token) => ask('POST', 'functions/v1/air', token, {
    'action': 'hourly',
    'cell': '28.7,77.2',
    'fromDay': hour ~/ 24,
    'toDay': hour ~/ 24,
  });
  final first = await air(ann.token);
  final now = switch (first.body) {
    {'hours': final Map<String, dynamic> hours} => hours['$hour'],
    _ => null,
  };
  report(
    'The air function gives real air (Delhi now: $now µg/m³)',
    first.status == 200 && now is num,
    'It said: ${first.status} ${first.body}. Send it with: '
        'npx supabase functions deploy air --use-api',
  );
  final second = await air(bob.token);
  report(
    'A second user gets the same answer',
    second.status == 200 && jsonEncode(second.body) == jsonEncode(first.body),
    'It said: ${second.status} ${second.body}',
  );
  // For a lung that comes back on another phone (ADR-0044).
  final old = await ask('POST', 'functions/v1/air', ann.token, {
    'action': 'hourly',
    'cell': '28.7,77.2',
    'fromDay': hour ~/ 24 - 200,
    'toDay': hour ~/ 24 - 199,
  });
  report(
    'Older air is asked of what the server saved',
    old.status == 200,
    'It said: ${old.status} ${old.body}. Send the newest function with: '
        'npx supabase functions deploy air --use-api',
  );
  // Never cached, so this always reaches the provider and the daily count.
  final search = await ask('POST', 'functions/v1/air', ann.token, {
    'action': 'search',
    'query': 'Delhi',
  });
  report('City search works', switch (search.body) {
    {'places': [_, ...]} => true,
    _ => false,
  }, 'It said: ${search.status} ${search.body}');
  report(
    'A stranger gets no air',
    (await air(null)).status == 401,
    'Send the newest air function.',
  );

  // Records.
  const records = 'rest/v1/records';
  Map<String, Object> record(String user, String id) => {
    'user_id': user,
    'id': id,
    'kind': 'check',
    'at': 0,
    'day': 0,
    'payload': <String, Object>{},
  };
  final added = await ask('POST', records, ann.token, record(ann.id, 'check'));
  final mine = await ask('GET', records, ann.token);
  report(
    'A user can save a record and read it back',
    added.status == 201 && rows(mine) == 1,
    'Saving said: ${added.status} ${added.body}. Send the database setup with: '
        'npx supabase db push --remote',
  );
  report(
    'Another user cannot see it',
    rows(await ask('GET', records, bob.token)) == 0,
    'DO NOT RELEASE: users can read each other’s records.',
  );
  // Only a clear no counts: a missing table or a fault is not a refusal.
  Future<bool> refused(
    String method,
    String path,
    String? token, [
    Object? body,
  ]) async =>
      const {401, 403}.contains((await ask(method, path, token, body)).status);
  report(
    'Nobody can write as someone else, change a record or delete one',
    await refused('POST', records, bob.token, record(ann.id, 'forged')) &&
        await refused('PATCH', '$records?id=eq.check', ann.token, {'day': 1}) &&
        await refused('DELETE', '$records?id=eq.check', ann.token),
    'DO NOT RELEASE: the database gives too many rights.',
  );
  report(
    'A stranger sees no records, and users cannot reach the server’s tables',
    await refused('GET', records, null) &&
        await refused('GET', 'rest/v1/air_hours', ann.token) &&
        await refused('GET', 'rest/v1/air_cells', ann.token) &&
        await refused('GET', 'rest/v1/air_calls', ann.token) &&
        await refused('POST', 'rest/v1/rpc/spend_air_calls', ann.token, {
          'spender': bob.id,
          'amount': 1,
        }),
    'DO NOT RELEASE: the database gives too many rights.',
  );

  // Bad-air alerts (ADR-0045).
  const phone = {'phone': 'check', 'busy_days': <int>[]};
  final kept = await ask('POST', 'rest/v1/rpc/keep_alerts', ann.token, phone);
  report(
    'A user can ask for alerts',
    const {200, 204}.contains(kept.status),
    'It said: ${kept.status} ${kept.body}. Send the database setup with: '
        'npx supabase db push --remote',
  );
  report(
    'A stranger cannot, and nobody sees the phones or sends an alert',
    await refused('POST', 'rest/v1/rpc/keep_alerts', null, phone) &&
        await refused('GET', 'rest/v1/alert_phones', ann.token) &&
        await refused('POST', 'rest/v1/rpc/alert_phones_now', ann.token, {}) &&
        await refused('POST', 'rest/v1/rpc/claim_alert', ann.token, {
          'phone': 'check',
          'day': 1,
        }) &&
        await refused('POST', 'rest/v1/rpc/is_alerts_key', ann.token, {
          'given': 'x',
        }),
    'DO NOT RELEASE: the database gives too many rights.',
  );
  final alerts = await ask('POST', 'functions/v1/alerts', ann.token);
  report(
    'The alerts function is ready, and answers only the schedule',
    alerts.status == 401,
    alerts.status == 503
        ? 'It has no FIREBASE_SERVICE_ACCOUNT yet. README.md says how.'
        : 'It said: ${alerts.status} ${alerts.body}. Send it with: '
              'npx supabase functions deploy alerts --use-api',
  );

  // Purchases (ADR-0052). The settings in the app say whether they are on.
  const nothing = {'claims': <int>[], 'held': <int>[], 'take': false};
  final paid = await ask('POST', 'functions/v1/purchases', ann.token, nothing);
  report(
    'A user can ask what counts for them, and a stranger cannot',
    paid.status == 200 &&
        await refused('POST', 'functions/v1/purchases', null, nothing),
    'It said: ${paid.status} ${paid.body}. Send it with: '
        'npx supabase db push --remote, then '
        'npx supabase functions deploy purchases --use-api',
  );
  report(
    'Nobody sees the payments or says that they paid',
    await refused('GET', 'rest/v1/purchases', ann.token) &&
        await refused('PATCH', 'rest/v1/purchases?rev=eq.1', ann.token, {
          'user_id': ann.id,
        }) &&
        await refused('GET', 'rest/v1/purchase_checks', ann.token) &&
        await refused('POST', 'rest/v1/rpc/spend_purchase_checks', ann.token, {
          'spender': bob.id,
          'amount': 1,
        }),
    'DO NOT RELEASE, unless they are only missing. Send the database setup '
        'with: npx supabase db push --remote',
  );
  // Gifts (ADR-0054).
  final typed = await ask('POST', 'functions/v1/purchases', ann.token, {
    ...nothing,
    'code': 'CHECK-CHECK',
  });
  report(
    'The server knows gift codes, and believes no made-up one',
    typed.status == 200 && jsonEncode(typed.body).contains('"code":"wrong"'),
    'It said: ${typed.status} ${typed.body}. Send it with: '
        'npx supabase db push --remote, then '
        'npx supabase functions deploy purchases --use-api',
  );
  report(
    'Nobody uses a gift past the server',
    await refused('POST', 'rest/v1/rpc/use_gift', ann.token, {
      'gift': ann.id,
      'receiver': ann.id,
      'own_code': 'x',
    }),
    'DO NOT RELEASE, unless it is only missing. Send the database setup with: '
        'npx supabase db push --remote',
  );
  // What the server can only find out by asking a store, with a made-up number.
  for (final (store, item, secret) in [
    ('google', 'Google Play', 'GOOGLE_PLAY_SERVICE_ACCOUNT'),
    ('apple', 'the App Store', 'APPLE_PURCHASE_KEY and its two numbers'),
  ]) {
    final made = await ask('POST', 'functions/v1/purchases', ann.token, {
      'claims': [
        {'store': store, 'item': 'lung_1', 'token': '1', 'at': 1},
      ],
      'held': <int>[],
      'take': false,
    });
    report(
      'The server can ask $item, and believes no made-up payment',
      made.status == 200 && jsonEncode(made.body).contains('"purchases":[]'),
      made.status == 503
          ? 'It has no $secret yet. README.md says how (Selling).'
          : 'It said: ${made.status} ${made.body}',
    );
  }

  // Deleting (ADR-0042). Both have a record, to see whose goes.
  const delete = 'rest/v1/rpc/delete_my_account';
  await ask('POST', records, bob.token, record(bob.id, 'check'));
  report(
    'A stranger cannot delete anything',
    await refused('POST', delete, null, const <String, Object>{}),
    'DO NOT RELEASE, unless it is only missing. Send the database setup with: '
        'npx supabase db push --remote',
  );
  final gone = await ask('POST', delete, ann.token, const <String, Object>{});
  // Her token still works for a while, but there is nobody behind it.
  final again = await ask('POST', records, ann.token, record(ann.id, 'late'));
  report(
    'A user can delete their account and every record',
    gone.status == 204 &&
        rows(await ask('GET', records, ann.token)) == 0 &&
        again.status == 409,
    'Deleting said: ${gone.status} ${gone.body}. Send the database setup with: '
        'npx supabase db push --remote',
  );
  report(
    'That leaves the other user’s records alone',
    rows(await ask('GET', records, bob.token)) == 1,
    'DO NOT RELEASE: users can delete each other’s records.',
  );
  await ask('POST', delete, bob.token, const <String, Object>{});

  stdout.writeln(failures == 0 ? '\nAll good.' : '\n$failures failed.');
  exit(failures == 0 ? 0 : 1);
}

void report(String what, bool ok, String hint) {
  stdout.writeln(ok ? 'ok      $what' : 'FAILED  $what\n        $hint');
  if (!ok) failures++;
}

Future<({String token, String id})?> signIn() async {
  final reply = await ask('POST', 'auth/v1/signup', null, <String, Object>{});
  if (reply.body case {
    'access_token': final String token,
    'user': {'id': final String id},
  }) {
    return (token: token, id: id);
  }
  stdout.writeln('Sign-in said: ${reply.status} ${reply.body}');
  return null;
}

/// How many rows came back, or null if the answer was not a list.
int? rows(Reply reply) => switch (reply.body) {
  final List<dynamic> list => list.length,
  _ => null,
};

/// Without a [token] this is a stranger who only has the key from the app.
Future<Reply> ask(
  String method,
  String path,
  String? token, [
  Object? body,
]) async {
  final request = http.Request(method, Uri.parse('$url/$path'));
  request.headers.addAll({
    'apikey': key,
    'authorization': 'Bearer ${token ?? key}',
    'content-type': 'application/json',
  });
  if (body != null) request.body = jsonEncode(body);
  final reply = await http.Response.fromStream(await request.send());
  Object? answer = reply.body;
  try {
    answer = jsonDecode(reply.body);
  } on FormatException {
    // Not JSON: show it as it is.
  }
  return (status: reply.statusCode, body: answer);
}
