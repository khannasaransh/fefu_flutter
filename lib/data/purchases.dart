import 'package:lung_model/lung_model.dart';

/// How long a new user has a lung for free (ADR-0035).
const trialDays = 7;

/// A crisis within this many days of buying is made good once.
const replacementDays = 30;

/// What the stores sell. The ids are the same in both stores and on the server
/// (supabase/functions/purchases).
enum LungItem {
  first('lung_1'),
  second('lung_2'),
  third('lung_3'),
  fourth('lung_4'),

  /// Every one after that. It can be bought again and again.
  later('lung_more'),

  /// A first lung for someone else (ADR-0054). It never counts for whoever pays
  /// for it, and can be bought again and again.
  gift('lung_gift');

  const LungItem(this.id);
  final String id;

  /// Those for the user's own lungs, by how often one was bought before.
  static const own = [first, second, third, fourth, later];

  static LungItem? byId(Object? id) =>
      values.where((item) => item.id == id).firstOrNull;

  LungItem get next => values[index < later.index ? index + 1 : index];

  /// Whether no later lung costs more.
  bool get hasLastPrice => index >= fourth.index;
}

enum PurchaseState {
  active,

  /// The store gave the money back.
  refunded,

  /// Brought back with another account of ours, so it counts there now.
  moved,
}

/// One payment for a lung, as our server last knew it.
class Purchase {
  const Purchase({
    required this.id,
    required this.item,
    required this.boughtAt,
    this.state = PurchaseState.active,
    this.replaced = false,
    this.spent = false,
    this.rev = 1,
    this.isGift = false,
    this.code,
  });

  /// Null for an item that only a newer version knows.
  static Purchase? fromJson(Map<String, dynamic> j) {
    final item = LungItem.byId(j['item']);
    final state = PurchaseState.values.asNameMap()[j['state']];
    if (item == null || item == LungItem.gift || state == null) return null;
    return Purchase(
      id: j['id'] as String,
      item: item,
      state: state,
      boughtAt: DateTime.fromMillisecondsSinceEpoch(j['boughtAt'] as int),
      replaced: j['replaced'] == true,
      spent: j['spent'] == true,
      rev: j['rev'] as int,
      isGift: j['gift'] == true,
      code: j['code'] as String?,
    );
  }

  /// Given by the server.
  final String id;
  final LungItem item;
  final PurchaseState state;

  /// For a gift, when its code was used.
  final DateTime boughtAt;

  /// Whether someone else paid for it.
  final bool isGift;

  /// What brings a gift back after a new install, where "Restore purchase"
  /// cannot, because the store does not know this user as its buyer.
  final String? code;

  /// Whether the free replacement was used.
  final bool replaced;

  /// Whether its lung died of a crisis for good.
  final bool spent;

  /// Goes up each time it moves to another account.
  final int rev;

  /// The same on every phone, so that one answer is kept once.
  String get recordId => [
    'purchase',
    id,
    rev,
    state.name,
    if (replaced) 'replaced',
    if (spent) 'spent',
  ].join('-');

  Map<String, dynamic> toJson() => {
    'id': id,
    'item': item.id,
    'state': state.name,
    'boughtAt': boughtAt.millisecondsSinceEpoch,
    'replaced': replaced,
    'spent': spent,
    'rev': rev,
    if (isGift) 'gift': true,
    'code': ?code,
  };
}

enum GiftState { unused, used, refunded }

/// A lung that this user paid for, for someone else. All that they ever learn
/// about it is its [state].
class GivenGift {
  const GivenGift({
    required this.id,
    required this.code,
    required this.boughtAt,
    this.state = GiftState.unused,
    this.rev = 1,
  });

  static GivenGift? fromJson(Map<String, dynamic> j) {
    final state = GiftState.values.asNameMap()[j['state']];
    if (state == null) return null;
    return GivenGift(
      id: j['id'] as String,
      code: j['code'] as String,
      boughtAt: DateTime.fromMillisecondsSinceEpoch(j['boughtAt'] as int),
      state: state,
      rev: j['rev'] as int,
    );
  }

  /// Given by the server.
  final String id;

  /// What the other person types in.
  final String code;
  final DateTime boughtAt;
  final GiftState state;

  /// Goes up each time it moves to another account of the giver.
  final int rev;

  /// The same on every phone, so that one answer is kept once.
  String get recordId => 'gift-$id-$rev-${state.name}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'boughtAt': boughtAt.millisecondsSinceEpoch,
    'state': state.name,
    'rev': rev,
  };
}

/// A code in groups that are easy to read and type: "K7QD-4MXP-9TRA".
String codeInGroups(String code) => code
    .replaceAllMapped(RegExp('.{4}'), (m) => '${m[0]}-')
    .replaceFirst(RegExp(r'-$'), '');

/// What became of a code that was typed in.
enum CodeResult {
  done,

  /// There is no such code.
  wrong,

  /// Someone else used it.
  used,

  /// The giver got the money back.
  refunded,

  /// This user has paid for a lung or used a gift already.
  bought,

  /// Too many tries today.
  limit,
}

/// A payment that the store on this phone knows of, for our server to check.
class StoreClaim {
  const StoreClaim({
    required this.store,
    required this.item,
    required this.token,
    this.at,
  });

  /// "google" or "apple".
  final String store;
  final LungItem item;

  /// What the store finds it by. A secret: never kept in a record.
  final String token;

  /// When it was paid, in milliseconds. Apple's numbers alone can be guessed.
  final int? at;

  Map<String, dynamic> toJson() => {
    'store': store,
    'item': item.id,
    'token': token,
    'at': ?at,
  };
}

/// A payment that this user's records know of, and what became of its lung. The
/// server needs it after the records are gone.
typedef HeldPurchase = ({String id, int rev, bool replaced, bool spent});

/// What our server says about the payments of a user.
class PurchaseAnswer {
  const PurchaseAnswer({
    this.purchases = const [],
    this.elsewhere = false,
    this.waiting = false,
    this.giftWaiting = false,
    this.unfinished = false,
    this.known = const {},
    this.gifts = const [],
    this.code,
  });
  final List<Purchase> purchases;

  /// Those that the user paid for.
  final List<GivenGift> gifts;

  /// Null when no code was typed in.
  final CodeResult? code;

  /// The store knows a payment that counts for another account of ours: on
  /// another phone, or here before the app was installed again.
  final bool elsewhere;

  /// The store still waits for the money for a lung.
  final bool waiting;

  /// The same for a gift. It does not keep the user from buying a lung.
  final bool giftWaiting;

  /// The store has not taken our confirmation of one yet, so it has to be asked
  /// again soon. Google gives the money back otherwise.
  final bool unfinished;

  /// The tokens of the claims that the server found to be true.
  final Set<String> known;
}

/// Why a lung stands still.
enum PauseReason { notBought, refunded, moved }

/// What the user has paid for, as the screens need it.
class Ownership {
  const Ownership({
    this.sells = false,
    this.paused,
    this.trialEnd,
    this.isBought = false,
    this.hasRight = false,
    this.offersTrial = true,
    this.next = LungItem.first,
    this.isGift = false,
    this.giftCode,
    this.isFree = false,
  });

  /// Whether this version of the app sells lungs.
  final bool sells;

  /// Null while the lung lives on.
  final PauseReason? paused;

  /// When the free days end. Null once the lung is bought, and for one that
  /// never had any.
  final DateTime? trialEnd;

  /// Whether the living lung is paid for.
  final bool isBought;

  /// Whether a new lung can start without paying.
  final bool hasRight;

  /// Whether a first lung would have free days. Not for someone who has paid
  /// for one before.
  final bool offersTrial;

  /// What the next lung is in the store.
  final LungItem next;

  /// Whether someone else paid for the living lung, also if it was given back.
  final bool isGift;

  /// What brings the right to a gifted lung back on a new phone. Null without
  /// one that can still be used.
  final String? giftCode;

  /// Whether the living lung never has to be paid for, because it was born
  /// where none were sold.
  final bool isFree;

  /// Whether the user can use a gift, which is only for a first lung
  /// (ADR-0051). On a free one it would be wasted.
  bool get canUseGift =>
      sells && next == LungItem.first && !isBought && !isFree;

  bool get isPaused => paused != null;

  /// Whether there is a living lung that is not paid for, and has to be sooner
  /// or later.
  bool get needsPaying => paused != null || trialEnd != null;

  /// Whether a new lung has to be bought first.
  bool get mustBuy => sells && !hasRight;
}

/// Works out from the records which payment belongs to which lung (ADR-0052).
/// Everything has to be told in the order in which it happened.
class LungRights {
  final _paid = <String, _Paid>{};
  _Life? _life;

  /// A lung with no [trial] and no [purchase] at all is free until it dies:
  /// it is older than the prices, or was born where none are sold.
  void born(DateTime at, {bool? trial, String? purchase}) {
    final life = _life = _Life(
      freeUntil: trial ?? false
          ? at.add(const Duration(days: trialDays))
          : trial == null && purchase == null
          ? null
          : at,
    );
    if (_paid[purchase] case final paid?) life.payWith(paid, at);
  }

  /// [day] is the last one that it lived.
  void died(DeathCause cause, {required int day}) {
    final paid = _life?.paid;
    final since = _life?.paidSince;
    _life = null;
    // Nothing was paid for this one, or only once it was dead already.
    if (paid == null || since == null || dayOf(since) > day) return;
    if (cause == DeathCause.lifespan) return;
    if (!paid.replaced && day - dayOf(paid.last.boughtAt) <= replacementDays) {
      paid.replaced = true;
    } else {
      paid.spent = true;
    }
  }

  void told(Purchase purchase, DateTime at) {
    final paid = _paid[purchase.id] ??= _Paid(purchase);
    paid
      ..last = purchase
      ..replaced |= purchase.replaced;
    final life = _life;
    if (life?.paid != paid) paid.spent |= purchase.spent;
    if (life == null) return;
    if (life.paid == paid && purchase.state != PurchaseState.active) {
      life.stop(at, purchase.state);
    }
    if (life.isUnpaid) {
      if (_unused.firstOrNull case final right?) life.payWith(right, at);
    }
  }

  /// Payments that can still give a lung.
  Iterable<_Paid> get _unused => _paid.values.where(
    (p) => p.last.state == PurchaseState.active && !p.spent && p != _life?.paid,
  );

  /// What a new lung can start with, or null when it has to be bought.
  String? get right => _unused.firstOrNull?.last.id;

  bool get hasPaid => _paid.isNotEmpty;

  /// A payment that was given back does not raise the price.
  LungItem get _next => _paid.values
      .where((p) => p.last.state != PurchaseState.refunded)
      .fold(
        LungItem.first,
        (next, p) => p.last.item.index >= next.index ? p.last.item.next : next,
      );

  /// What the server may not know yet. One that moved is not this user's.
  List<HeldPurchase> get held => [
    for (final p in _paid.values)
      if (p.last.state != PurchaseState.moved)
        (id: p.last.id, rev: p.last.rev, replaced: p.replaced, spent: p.spent),
  ];

  /// The times until [now] in which the living lung stood still.
  List<Pause> pausesUntil(DateTime now) => [
    for (final p in _life?.pauses ?? const <Pause>[])
      if (!p.from.isAfter(now)) p,
  ];

  Ownership at(DateTime now, {required bool sells}) {
    final life = _life;
    final isPaused =
        pausesUntil(now).lastOrNull?.to == null && pausesUntil(now).isNotEmpty;
    return Ownership(
      sells: sells,
      paused: !isPaused
          ? null
          : switch (life!.stoppedBy) {
              PurchaseState.refunded => PauseReason.refunded,
              PurchaseState.moved => PauseReason.moved,
              _ => PauseReason.notBought,
            },
      trialEnd: life != null && life.isUnpaid && !isPaused
          ? life.freeUntil
          : null,
      isBought: life?.paid != null,
      isFree: life != null && life.freeUntil == null && life.paid == null,
      hasRight: right != null,
      offersTrial: !hasPaid,
      next: _next,
      isGift: life?.lastPaid?.last.isGift ?? false,
      giftCode: (life?.paid ?? _unused.firstOrNull)?.last.code,
    );
  }
}

class _Paid {
  _Paid(this.last) : replaced = last.replaced, spent = last.spent;
  Purchase last;
  bool replaced, spent;
}

/// The living lung, and the times it is paid for.
class _Life {
  _Life({required this.freeUntil});

  /// Null when it is free as long as it lives.
  final DateTime? freeUntil;
  final _times = <Pause>[];
  _Paid? paid;

  /// The one that pays for it, or did until it was stopped.
  _Paid? lastPaid;
  PurchaseState? stoppedBy;

  bool get isUnpaid => freeUntil != null && paid == null;
  DateTime? get paidSince => _times.lastOrNull?.from;

  void payWith(_Paid by, DateTime at) {
    paid = lastPaid = by;
    stoppedBy = null;
    _times.add((from: at, to: null));
  }

  void stop(DateTime at, PurchaseState why) {
    paid = null;
    stoppedBy = why;
    _times.add((from: _times.removeLast().from, to: at));
  }

  /// All that is neither free nor paid for.
  List<Pause> get pauses {
    var end = freeUntil;
    if (end == null) return const [];
    final pauses = <Pause>[];
    for (final (:from, :to) in _times) {
      if (from.isAfter(end!)) pauses.add((from: end, to: from));
      if (to == null) return pauses;
      if (to.isAfter(end)) end = to;
    }
    return pauses..add((from: end!, to: null));
  }
}
