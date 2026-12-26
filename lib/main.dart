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
import 'services/app_store_shop.dart';
import 'services/device_air_alerts.dart';
import 'services/device_file_saver.dart';
import 'services/device_google_accounts.dart';
import 'services/device_home_widget.dart';
import 'services/device_picture_sharer.dart';
import 'services/device_places.dart';
import 'services/device_reminders.dart';
import 'services/google_accounts.dart';
import 'services/google_play_shop.dart';
import 'services/home_widget.dart';
import 'services/land_file.dart';
import 'services/lung_shop.dart';
import 'services/reminders.dart';
import 'services/supabase_cloud.dart';

// From server.json, with --dart-define-from-file. See README.md.
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');

/// Empty until the owner has set up Google sign-in, which is not offered then.
const _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// Off until the owner has set up both stores (README.md, Selling). While it is
/// off, every new lung is free for life.
const _sellLungs = bool.fromEnvironment('SELL_LUNGS');

/// Where the web app is, with the page that the link of a gift opens. Empty
/// until the owner has put it there: cards then only have the code.
const _webAddress = String.fromEnvironment('WEB_ADDRESS');

/// Lungs are sold on phones only (ADR-0035), and only where our server can
/// check what was paid.
LungShop _shop({required bool hasServer}) => switch (defaultTargetPlatform) {
  _ when kIsWeb || !_sellLungs || !hasServer => const NoLungShop(),
  TargetPlatform.android => GooglePlayShop(),
  TargetPlatform.iOS => AppStoreShop(),
  _ => const NoLungShop(),
};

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
  final shop = _shop(hasServer: configured);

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
          sells: shop.available,
        ),
        shop: shop,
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
        webAddress: _webAddress,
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
