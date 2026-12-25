import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:airapp_flutter/services/air_alerts.dart';
import 'package:airapp_flutter/services/file_saver.dart';
import 'package:airapp_flutter/services/google_accounts.dart';
import 'package:airapp_flutter/services/home_widget.dart';
import 'package:airapp_flutter/services/lung_shop.dart';
import 'package:airapp_flutter/services/picture_sharer.dart';
import 'package:airapp_flutter/services/places.dart';
import 'package:airapp_flutter/services/reminders.dart';
import 'package:lung_model/lung_model.dart';

const delhi = Place(lat: 28.65, lon: 77.23, label: 'Delhi', country: 'IN');
const goa = Place(lat: 15.3, lon: 74.1, label: 'Goa', country: 'IN');

/// As if the [lung] had died like this, [daysAgo].
Future<void> letDie(
  AppDatabase db,
  Lung lung,
  DeathCause cause, {
  required DateTime at,
  int daysAgo = 1,
}) => db
    .into(db.records)
    .insert(
      RecordsCompanion.insert(
        id: 'died-${lung.id}',
        kind: 'died',
        at: at.millisecondsSinceEpoch,
        day: dayOf(at),
        payload:
            '{"lungId":"${lung.id}","cause":"${cause.name}","age":40,'
            '"day":${dayOf(at) - daysAgo},"averageDose":3}',
      ),
    );

/// The store on one phone, with one store account.
class FakeShop implements LungShop {
  FakeShop(this.server, this.clock);
  final FakeServer server;
  final DateTime Function() clock;

  /// How the next payment ends.
  var next = Payment.paid;
  bool offline = false;

  /// What was asked to be paid, in order.
  final asked = <LungItem>[];
  final claims = <StoreClaim>[];
  final finished = <String>{};
  bool agrees = true;
  var trials = 0;

  final late = StreamController<void>.broadcast();

  /// A payment that nobody waits for any more.
  void payLate() {
    claims.add(server.pay(asked.last, clock()));
    late.add(null);
  }

  void _reach() {
    if (offline) throw Exception('No store');
  }

  @override
  String get store => 'google';
  @override
  bool get available => true;

  @override
  Future<Map<LungItem, String>> prices() async {
    _reach();
    return const {
      LungItem.first: '₹200',
      LungItem.second: '₹400',
      LungItem.third: '₹700',
      LungItem.fourth: '₹1,500',
      LungItem.later: '₹1,500',
    };
  }

  @override
  Future<Payment> buy(LungItem item) async {
    _reach();
    asked.add(item);
    if (next == Payment.paid) claims.add(server.pay(item, clock()));
    return next;
  }

  @override
  Future<bool> startTrial() async {
    trials++;
    return agrees;
  }

  @override
  Future<List<StoreClaim>> payments() async {
    _reach();
    return [...claims];
  }

  @override
  Stream<void> get paidLate => late.stream;

  @override
  Future<void> finish(List<StoreClaim> claims) async =>
      finished.addAll([for (final c in claims) c.token]);
}

class FakeAir implements AirSource {
  /// PM2.5 per cell; cells not listed have no data.
  Map<String, double> levels = {delhi.cell: 22};

  /// Multiplies the level by the hour, counted from the epoch.
  double Function(int hour) shape = (_) => 1;
  bool offline = false;

  /// Set to make the answer take until this completes.
  Future<void>? slow;
  final calls = <({String cell, int fromDay, int toDay})>[];

  @override
  Future<Map<int, double>> hourly(
    String cell, {
    required int fromDay,
    required int toDay,
  }) async {
    calls.add((cell: cell, fromDay: fromDay, toDay: toDay));
    await slow;
    if (offline) throw Exception('offline');
    final level = levels[cell];
    return {
      if (level != null)
        for (var h = fromDay * 24; h < (toDay + 1) * 24; h++)
          h: level * shape(h),
    };
  }
}

/// The backend, which any number of phones can use.
class FakeServer {
  /// The records of each account, by its id.
  final accounts = <String, Map<String, RecordRow>>{};

  /// The phones that get bad-air alerts, by their address.
  final alerts =
      <String, ({String account, List<int> fullDays, AlertDay told})>{};

  /// What the stores were paid, by their tokens, and for whom it counts. One
  /// that is not in here is still waited for.
  final payments = <String, ({Purchase purchase, String? account})>{};

  /// A payment arrives at the store.
  StoreClaim pay(LungItem item, DateTime at) {
    final token = 'token${payments.length}';
    payments[token] = (
      purchase: Purchase(id: 'p${payments.length}', item: item, boughtAt: at),
      account: null,
    );
    return StoreClaim(store: 'google', item: item, token: token);
  }

  void refund(StoreClaim claim) =>
      _change(claim.token, (p) => _copy(p, state: PurchaseState.refunded));

  /// Its lung died of a crisis for good.
  void spend(StoreClaim claim) =>
      _change(claim.token, (p) => _copy(p, spent: true));

  void _change(String token, Purchase Function(Purchase) change) {
    final (:purchase, :account) = payments[token]!;
    payments[token] = (purchase: change(purchase), account: account);
  }

  static Purchase _copy(
    Purchase p, {
    PurchaseState? state,
    bool replaced = false,
    bool spent = false,
    int? rev,
  }) => Purchase(
    id: p.id,
    item: p.item,
    boughtAt: p.boughtAt,
    state: state ?? p.state,
    replaced: p.replaced || replaced,
    spent: p.spent || spent,
    rev: rev ?? p.rev,
  );

  /// The account that each Google account opens.
  final googles = <String, String>{};
  var _made = 0;

  /// What fails, by the name of the method.
  final broken = <String>{};

  String add() {
    final id = 'account${++_made}';
    accounts[id] = {};
    return id;
  }
}

/// The last day a phone got an alert.
class AlertDay {
  int? day;
}

/// The proof that Google gives for the account with this name.
GoogleProof proofOf(String google) => (idToken: google, nonce: 'n');

/// What one phone has of the backend.
class FakeCloud implements RecordCloud {
  FakeCloud([FakeServer? server]) : server = server ?? FakeServer();
  final FakeServer server;
  bool offline = false;

  /// Null before the first contact and after deleting. Set it to null to make
  /// the phone lose its account.
  @override
  String? accountId;

  Map<String, RecordRow> get rows => server.accounts[accountId] ?? {};

  /// Set to make every answer take until this completes.
  Future<void>? slow;

  /// The other accounts that were opened and not closed yet.
  var opened = 0;
  FakeCloud? _opener;

  /// Every method that asked the server something.
  final asked = <String>[];

  Future<void> _reach(String what) async {
    asked.add(what);
    await slow;
    if (offline || server.broken.contains(what)) throw Exception('no $what');
  }

  Map<String, RecordRow> _records(String account) {
    if (account != accountId) throw Exception('not your account');
    return server.accounts[account] ?? (throw Exception('it is gone'));
  }

  @override
  GoogleAccount? get google {
    final name = server.googles.entries
        .where((e) => e.value == accountId)
        .firstOrNull
        ?.key;
    return name == null
        ? null
        : GoogleAccount(
            email: '$name@example.com',
            name: name,
            stored: {'full_name': name, 'picture': 'https://x/$name.jpg'},
          );
  }

  @override
  Future<String> connect() async {
    await _reach('connect');
    return accountId ??= server.add();
  }

  @override
  Future<void> push(String account, List<RecordRow> records) async {
    await _reach('push');
    final kept = _records(account);
    for (final r in records) {
      kept.putIfAbsent(r.id, () => r);
    }
  }

  @override
  Future<List<RecordRow>> pull(String account) async {
    await _reach('pull');
    // By the time, then by the id, like the real one.
    return _records(account).values.toList()..sort(
      (a, b) => a.at == b.at ? a.id.compareTo(b.id) : a.at.compareTo(b.at),
    );
  }

  @override
  Future<int?> keepAlerts(String address, List<int> fullDays) async {
    await _reach('keepAlerts');
    _records(accountId!);
    final told = server.alerts[address]?.told ?? AlertDay();
    server.alerts[address] = (
      account: accountId!,
      fullDays: fullDays,
      told: told,
    );
    return told.day;
  }

  @override
  Future<void> stopAlerts(String address) async {
    await _reach('stopAlerts');
    if (server.alerts[address]?.account == accountId) {
      server.alerts.remove(address);
    }
  }

  /// Like the real one (supabase/functions/purchases), with one store account.
  @override
  Future<PurchaseAnswer> settlePurchases(
    List<StoreClaim> claims,
    List<HeldPurchase> held, {
    required bool take,
    String? payingAt,
  }) async {
    await _reach('settlePurchases');
    if (payingAt != null && server.broken.contains('store')) {
      throw Exception('The server cannot ask $payingAt');
    }
    final me = accountId!;
    final moved = <Purchase>[];
    var elsewhere = false;
    for (final token in server.payments.keys.toList()) {
      final (:purchase, :account) = server.payments[token]!;
      final mine = held.where((h) => h.id == purchase.id).firstOrNull;
      final claimed = claims.any((c) => c.token == token);
      if (account != me && (mine != null || claimed)) {
        final free = account == null || mine?.rev == purchase.rev;
        if (free || take && claimed) {
          server.payments[token] = (
            purchase: FakeServer._copy(
              purchase,
              rev: purchase.rev + (free ? 0 : 1),
            ),
            account: me,
          );
        } else if (mine != null) {
          moved.add(FakeServer._copy(purchase, state: PurchaseState.moved));
        } else {
          elsewhere = true;
        }
      }
      if (mine != null && server.payments[token]!.account == me) {
        server._change(
          token,
          (p) =>
              FakeServer._copy(p, replaced: mine.replaced, spent: mine.spent),
        );
      }
    }
    return PurchaseAnswer(
      purchases: [
        for (final p in server.payments.values)
          if (p.account == me) p.purchase,
        ...moved,
      ],
      elsewhere: elsewhere,
      waiting: claims.any((c) => !server.payments.containsKey(c.token)),
      known: {
        for (final c in claims)
          if (server.payments.containsKey(c.token)) c.token,
      },
    );
  }

  @override
  Future<bool> linkGoogle(GoogleProof proof) async {
    final id = await connect();
    await _reach('linkGoogle');
    if (server.googles.containsKey(proof.idToken)) return false;
    server.googles[proof.idToken] = id;
    return true;
  }

  @override
  Future<RecordCloud> open(GoogleProof proof) async {
    await _reach('open');
    opened++;
    return FakeCloud(server)
      .._opener = this
      ..accountId = server.googles[proof.idToken] ??= server.add();
  }

  @override
  Future<void> become(FakeCloud other) async {
    await _reach('become');
    accountId = other.accountId;
  }

  @override
  Future<void> leave() async => accountId = null;

  @override
  Future<void> close() async => _opener!.opened--;

  @override
  Future<void> deleteAccount() async {
    await _reach('deleteAccount');
    server.accounts.remove(accountId);
    server.googles.removeWhere((_, account) => account == accountId);
    server.alerts.removeWhere((_, phone) => phone.account == accountId);
    server.payments.updateAll(
      (_, p) =>
          p.account == accountId ? (purchase: p.purchase, account: null) : p,
    );
    accountId = null;
  }
}

class FakeGoogle implements GoogleAccounts {
  @override
  bool available = true;

  /// The account the user picks; null when they cancel.
  String? picks = 'ann';
  bool broken = false;
  int asked = 0, forgotten = 0;

  @override
  Future<GoogleProof?> ask() async {
    asked++;
    if (broken) throw Exception('no answer from Google');
    return picks == null ? null : proofOf(picks!);
  }

  @override
  Future<void> forget() async => forgotten++;
}

class FakePlaces implements PlaceFinder {
  /// What the device reports; null when permission is refused.
  Place? here = delhi;

  /// How often the position was asked for.
  var lookups = 0;

  /// Set to make finding the position take until this completes.
  Future<void>? slow;

  @override
  bool hasSettings = true;
  var settingsOpened = 0;

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<Place?> current({required bool ask}) async {
    lookups++;
    await slow;
    return here;
  }

  @override
  Future<List<Place>> search(String query) async => [
    for (final p in [delhi, goa])
      if (p.label.toLowerCase().contains(query.toLowerCase())) p,
  ];
}

class FakeHomeWidget implements HomeWidget {
  /// Null until the app shows something.
  AppSnapshot? shown;
  bool broken = false;

  @override
  Future<void> show(AppSnapshot app) async {
    if (broken) throw StateError('the widget is broken');
    shown = app;
  }
}

class FakeReminders implements Reminders {
  @override
  bool available = true;
  List<Notice> planned = [];
  int asked = 0;

  /// What the user has decided on the device, and what they say when asked.
  bool isAllowed = true, saysYes = true;
  int openedSettings = 0;

  /// The type of the notification that started the app.
  NoticeType? startedBy;
  final taps = StreamController<NoticeType>.broadcast();
  bool broken = false;

  @override
  Future<bool> askPermission() async {
    asked++;
    if (broken) throw StateError('notifications are broken');
    return isAllowed = isAllowed || saysYes;
  }

  @override
  Future<bool> allowed() async {
    if (broken) throw StateError('notifications are broken');
    return isAllowed;
  }

  @override
  Future<void> openSettings() async => openedSettings++;

  @override
  Stream<NoticeType> tapped() async* {
    if (startedBy case final type?) yield type;
    yield* taps.stream;
  }

  @override
  Future<void> plan(List<Notice> notices) async {
    if (broken) throw StateError('notifications are broken');
    planned = notices;
  }
}

class FakeAirAlerts implements AirAlerts {
  @override
  bool available = true;

  /// Whether Firebase knows this phone.
  bool isOn = false, broken = false;
  int asked = 0;

  /// Holds back the next answer of Firebase.
  Completer<void>? answer;

  @override
  Future<String> turnOn() async {
    asked++;
    await answer?.future;
    if (broken) throw StateError('Firebase is away');
    isOn = true;
    return 'my phone';
  }

  @override
  Future<void> turnOff() async {
    asked++;
    if (broken) throw StateError('Firebase is away');
    isOn = false;
  }

  NoticeType? startedBy;
  final taps = StreamController<NoticeType>.broadcast();

  @override
  Stream<NoticeType> tapped() async* {
    if (startedBy case final type?) yield type;
    yield* taps.stream;
  }
}

class FakeFileSaver implements FileSaver {
  ({String name, Uint8List bytes, String type})? saved;

  /// What the user does when asked where to keep the file.
  bool cancels = false;
  bool broken = false;
  int asked = 0;

  @override
  Future<bool> save(
    String name,
    Uint8List bytes, {
    required String type,
  }) async {
    asked++;
    if (broken) throw StateError('no space left');
    if (cancels) return false;
    saved = (name: name, bytes: bytes, type: type);
    return true;
  }
}

class FakePictureSharer implements PictureSharer {
  /// The pictures that went to the share menu, as PNG files.
  final shared = <Uint8List>[];

  /// Some browsers have none.
  bool hasMenu = true;
  int forgotten = 0;

  @override
  Future<bool> share(Uint8List png, {required Rect from}) async {
    if (hasMenu) shared.add(png);
    return hasMenu;
  }

  @override
  Future<void> forget() async => forgotten++;
}
