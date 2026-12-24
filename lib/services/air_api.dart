import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/air_source.dart';
import '../data/app_state.dart';

/// Air quality plus the city search that goes with it.
abstract interface class AirApi implements AirSource {
  Future<List<Place>> search(String query);
}

/// How long to wait for one answer. Phones can keep a dead connection open for
/// minutes, and deleting everything has to wait for what is under way.
const serverPatience = Duration(seconds: 20);

/// Signs in without the user seeing it (ADR-0012), unless already signed in.
Future<String> ensureUser(SupabaseClient supabase) async {
  final id = supabase.auth.currentUser?.id;
  if (id != null) return id;
  // Questions asked at the same time share one sign-in. Two would make two
  // hidden accounts, and sign-ins are limited (ADR-0041).
  final signIn = _signingIn ??= supabase.auth.signInAnonymously().whenComplete(
    () => _signingIn = null,
  );
  // Only this question gives up. The sign-in goes on for the next one, or its
  // late answer would take the place of a second account.
  return (await signIn.timeout(serverPatience)).user!.id;
}

Future<AuthResponse>? _signingIn;

/// The normal source: our server function, which caches and hides the provider
/// (ADR-0011).
class ServerAirApi implements AirApi {
  const ServerAirApi(this._supabase);
  final SupabaseClient _supabase;

  Future<Map<String, dynamic>> _ask(Map<String, Object> body) async {
    await ensureUser(_supabase);
    final res = await _supabase.functions
        .invoke('air', body: body)
        .timeout(serverPatience);
    return res.data as Map<String, dynamic>;
  }

  @override
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  }) async {
    final data = await _ask({
      'action': 'hourly',
      'cell': cell,
      'fromDay': fromDay,
      'toDay': toDay,
    });
    return {
      for (final e in (data['hours'] as Map<String, dynamic>).entries)
        int.parse(e.key): (e.value as num).toDouble(),
    };
  }

  @override
  Future<List<Place>> search(String query) async {
    final data = await _ask({'action': 'search', 'query': query});
    return [
      for (final p in data['places'] as List)
        Place.fromJson(p as Map<String, dynamic>),
    ];
  }
}

/// Calls Open-Meteo straight from the app, so that development works before a
/// Supabase project exists. Never used in release builds.
class DevelopmentAirApi implements AirApi {
  const DevelopmentAirApi();

  Future<Map<String, dynamic>> _get(
    String host,
    String path,
    Map<String, String> query,
  ) async {
    final res = await http.get(Uri.https(host, path, query));
    if (res.statusCode != 200) {
      throw http.ClientException('Open-Meteo replied ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  @override
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  }) async {
    String date(int day) => DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true,
    ).toIso8601String().substring(0, 10);

    final [lat, lon] = cell.split(',');
    final data =
        await _get('air-quality-api.open-meteo.com', '/v1/air-quality', {
          'latitude': lat,
          'longitude': lon,
          'hourly': 'pm2_5',
          'timezone': 'UTC',
          'start_date': date(fromDay),
          'end_date': date(toDay),
        });
    final hourly = data['hourly'] as Map<String, dynamic>;
    final values = hourly['pm2_5'] as List;
    return {
      for (final (i, time) in (hourly['time'] as List).indexed)
        if (values[i] case final num pm)
          DateTime.parse('${time}Z').millisecondsSinceEpoch ~/
              Duration.millisecondsPerHour: pm
              .toDouble(),
    };
  }

  @override
  Future<List<Place>> search(String query) async {
    final data = await _get('geocoding-api.open-meteo.com', '/v1/search', {
      'name': query,
      'count': '8',
    });
    return [
      for (final r in (data['results'] as List? ?? const []).cast<Map>())
        Place(
          lat: (r['latitude'] as num).toDouble(),
          lon: (r['longitude'] as num).toDouble(),
          label: [r['name'], r['admin1'], r['country']].nonNulls.join(', '),
          country: r['country_code'] as String?,
        ),
    ];
  }
}
