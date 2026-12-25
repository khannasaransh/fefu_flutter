import 'dart:async';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'data/app_store.dart';
import 'data/database.dart';
import 'services/air_alerts.dart';
import 'services/air_api.dart';
import 'services/device_air_alerts.dart';
import 'services/device_file_saver.dart';
import 'services/device_google_accounts.dart';
import 'services/device_home_widget.dart';
import 'services/device_picture_sharer.dart';
import 'services/device_places.dart';
import 'services/device_reminders.dart';
import 'services/google_accounts.dart';
import 'services/home_widget.dart';
import 'services/land_file.dart';
import 'services/reminders.dart';
import 'services/supabase_cloud.dart';

// From server.json, with --dart-define-from-file. See README.md.
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');

/// Empty until the owner has set up Google sign-in, which is not offered then.
const _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind Android's bars, as Android 15 and later always do.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  final configured = _url.isNotEmpty && _key.isNotEmpty;
  if (!configured && kReleaseMode) {
    runApp(const _NotConfigured());
    return;
  }

  SupabaseClient? supabase;
  if (configured) {
    await Supabase.initialize(url: _url, publishableKey: _key);
    supabase = Supabase.instance.client;
  }
  final AirApi air = supabase == null
      ? const DevelopmentAirApi()
      : ServerAirApi(supabase);

  runApp(
    LungApp(
      services: Services(
        store: AppStore(
          db: AppDatabase(
            driftDatabase(
              name: 'digital_lung',
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
          ),
          clock: DateTime.now,
          air: air,
          loadLand: loadLand,
        ),
        places: DevicePlaces(air),
        reminders: DeviceReminders.supported
            ? DeviceReminders()
            : const NoReminders(),
        airAlerts: DeviceAirAlerts.supported
            ? DeviceAirAlerts()
            : const NoAirAlerts(),
        homeWidget: DeviceHomeWidget.supported
            ? DeviceHomeWidget()
            : const NoHomeWidget(),
        files: const DeviceFileSaver(),
        pictures: const DevicePictureSharer(),
        googleAccounts:
            DeviceGoogleAccounts.supported && _googleClientId.isNotEmpty
            ? const DeviceGoogleAccounts(_googleClientId)
            : const NoGoogleAccounts(),
        cloud: supabase == null
            ? null
            : SupabaseCloud(supabase, beside: _besideClient),
      ),
    ),
  );
}

/// Keeps its session in memory only.
SupabaseClient _besideClient() => SupabaseClient(
  _url,
  _key,
  authOptions: const AuthClientOptions(
    authFlowType: AuthFlowType.implicit,
    autoRefreshToken: false,
  ),
);

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: Center(
        child: Text('This build has no server settings. See README.md.'),
      ),
    ),
  );
}
