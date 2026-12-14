import 'dart:async';
import 'dart:convert';

import 'package:flame/components.dart';
import 'package:flutter/widgets.dart';
import 'package:wargame/src/app/overlay_ids.dart';
import 'package:wargame/src/db/account_service.dart';
import 'package:wargame/src/db/profile_service.dart';
import 'package:wargame/src/db/room_slots.dart';
import 'package:wargame/src/db/score_service.dart';
import 'package:wargame/src/db/supabase_schema.g.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/net/replay_store.dart';
import 'package:wargame/src/store/commander_offer.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/l10n/l10n.dart';
import 'package:wargame/src/net/net_events.dart';
import 'package:wargame/src/net/net_service.dart';
import 'package:wargame/src/net/payloads/lobby_presence.dart';
import 'package:wargame/src/net/room_directory.dart';
import 'package:wargame/src/net/room_key.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

User _user({required bool guest}) => User(
  id: guest ? 'guest' : 'account',
  audience: 'authenticated',
  createdAt: DateTime.utc(2026, 10, 8),
  email: guest ? null : 'peter@example.com',
  isAnonymous: guest,
);

/// Stands in for Supabase: signed into an account, signing out leaves a
/// fresh guest behind, or fails when told to.
class FakeAccounts implements AccountService {
  FakeAccounts({this.fails = false});

  final bool fails;
  var signOuts = 0;

  @override
  final user = ValueNotifier<User?>(_user(guest: false));

  @override
  final providers = ValueNotifier<List<(OAuthProvider, String)>>(const []);

  @override
  Future<void> loadProviders() async {}

  @override
  bool get isGuest => user.value?.isAnonymous ?? true;

  @override
  String? get email => user.value?.email;

  @override
  AppLang? language;

  @override
  Future<void> rememberLanguage(AppLang lang) async => language = lang;

  @override
  bool get olderThanTutorial => false;

  @override
  bool tutorialSeen({required bool touch}) => true;

  @override
  Future<void> rememberTutorialSeen({required bool touch}) async {}

  @override
  Future<void> signOut() async {
    signOuts++;
    if (fails) {
      throw Exception('offline');
    }
    user.value = _user(guest: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps nothing, there is no database in the tests.
class FakeProfiles implements ProfileService {
  final saved = <String>[];

  @override
  Future<void> save({required String name, required int style}) async {
    saved.add(name);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeScores implements ScoreService {
  FakeScores({this.top = const []});

  /// What the leaderboard shows.
  final List<ScoresRow> top;

  @override
  String? get myId => null;

  /// Without an account rounds are not recorded.
  @override
  bool get isGuest => true;

  @override
  Future<List<ScoresRow>> topScores({int limit = 20}) async => top;

  @override
  Future<List<TankScoresRow>> myTankScores() async => const [];

  @override
  Future<ScoresRow?> myScore() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Never reaches a server, only counts joining and leaving the room.
class FakeNet extends NetService {
  FakeNet({super.isHost}) : super(myId: 'me', room: 'TEST1');

  var connects = 0;
  var disposes = 0;

  /// What the game last put in its presence.
  LobbyPresence? presence;

  @override
  Future<void> connect(LobbyPresence me) async {
    presence = me;
    connects++;
  }

  @override
  Future<void> updatePresence(LobbyPresence me) async => presence = me;

  @override
  Future<void> dispose() async => disposes++;
}

/// Two games in one test that hear each other as through a room's
/// channel: what one sends reaches the other in a later microtask, the way
/// a broadcast arrives after the frame that sent it.
class LoopbackNet extends NetService {
  LoopbackNet(String id, {super.isHost, super.key})
    : super(myId: id, room: 'TEST1');

  /// A game that speaks with a key of its own, as the apps' games do.
  factory LoopbackNet.keyed({bool isHost = false}) {
    final key = RoomKey.generate();
    return LoopbackNet(key.id, isHost: isHost, key: key);
  }

  LoopbackNet? peer;

  /// Everybody else of a room of more than two, see [group].
  final others = <LoopbackNet>[];
  var connects = 0;

  /// What the game last put in its presence, for the tests to hand to the
  /// others' rosters.
  LobbyPresence? presence;

  @override
  Future<void> updatePresence(LobbyPresence me) async {
    presence = me;
    await super.updatePresence(me);
  }

  /// Links games under [ids] all with all, like one channel.
  static List<LoopbackNet> group(List<String> ids) {
    final nets = [
      for (var i = 0; i < ids.length; i++)
        LoopbackNet(ids[i], isHost: i == 0)..othersPresent = true,
    ];
    for (final net in nets) {
      net.others.addAll(nets.where((other) => other != net));
    }
    return nets;
  }

  /// Takes this game off the channel: it neither hears nor reaches the
  /// others any more.
  void cut() {
    for (final other in others) {
      other.others.remove(this);
    }
    others.clear();
    peer?.peer = null;
    peer = null;
  }

  /// Links two games both ways.
  static (LoopbackNet, LoopbackNet) pair() {
    final host = LoopbackNet('host', isHost: true);
    final guest = LoopbackNet('guest');
    host
      ..peer = guest
      ..othersPresent = true;
    guest
      ..peer = host
      ..othersPresent = true;
    return (host, guest);
  }

  @override
  Future<void> connect(LobbyPresence me) async {
    connects++;
    listenWithoutChannel();
  }

  @override
  void transmit(NetEvent event, Map<String, dynamic> payload) {
    for (final to in [?peer, ...others]) {
      // A copy, as the wire would hand over: the Realtime client writes
      // the type and the event's name into every broadcast it sends, and
      // the receiver gets them with the payload.
      final copy = jsonDecode(
        jsonEncode({...payload, 'type': 'broadcast', 'event': event.name}),
      ) as Map<String, dynamic>;
      scheduleMicrotask(() => to.deliverForTest(event, copy));
    }
  }

  @override
  Future<void> dispose() async {}
}

/// The Realtime budget without a server: every claim gets in unless told
/// otherwise, and counting changes nothing.
class FakeSlots implements RoomSlots {
  FakeSlots({this.free = true});

  bool free;

  /// Every claim: its key and load.
  final claimed = <(String, int)>[];

  List<String> get claims => [for (final c in claimed) c.$1];

  @override
  Future<bool> claim(String key, int messages) async {
    claimed.add((key, messages));
    return free;
  }

  /// The answer of the next queue calls: null takes the slot.
  QueueSpot? spot = const QueueSpot(3, Duration(minutes: 4));

  /// Every queue call: the key and the load.
  final queued = <(String, int)>[];
  var left = 0;

  @override
  Future<QueueSpot?> queue(String key, int messages) async {
    queued.add((key, messages));
    return spot;
  }

  @override
  Future<void> leaveQueue() async => left++;

  @override
  Future<void> count() async {}
}

/// The public room list without a server behind it.
class FakeDirectory extends RoomDirectory {
  FakeDirectory() : super(room: 'TEST1');

  final listings = <RoomListing?>[];

  @override
  void connect() {}

  @override
  Future<void> advertise(RoomListing? listing) async => listings.add(listing);

  @override
  Future<void> dispose() async {}
}

/// A game that never connects: enough for the pages around it.
TankGame offlineGame({
  AccountService? accounts,
  ProfileService? profiles,
  NetService? net,
  RoomSlots? slots,
  ScoreService? scores,
  Shop? shop,
  ReplayStore? replayStore,
  OfferMemory? offerMemory,
}) => TankGame(
  net: net ?? FakeNet(),
  // The game is the player its connection speaks for.
  myId: net?.myId ?? 'me',
  scoreService: scores ?? FakeScores(),
  profiles: profiles ?? FakeProfiles(),
  accounts: accounts ?? FakeAccounts(),
  directory: FakeDirectory(),
  slots: slots ?? FakeSlots(),
  shop: shop,
  replayStore: replayStore,
  offerMemory: offerMemory ?? MemoryOfferMemory(),
);

/// A game loaded and mounted as the app would, with every overlay, so the
/// net callbacks are wired and rounds can run.
Future<TankGame> loadedGame({
  NetService? net,
  RoomSlots? slots,
  Shop? shop,
  ReplayStore? replayStore,
  OfferMemory? offerMemory,
}) async {
  final game = offlineGame(
    net: net,
    slots: slots,
    shop: shop,
    replayStore: replayStore,
    offerMemory: offerMemory,
  )..onGameResize(Vector2(1280, 720));
  for (final id in [
    OverlayIds.lobby,
    OverlayIds.countdown,
    OverlayIds.hud,
    OverlayIds.spectator,
    OverlayIds.roundOver,
    OverlayIds.closed,
    OverlayIds.tutorial,
  ]) {
    game.overlays.addEntry(id, (_, _) => const SizedBox());
  }
  // ignore: invalid_use_of_internal_member
  await game.load();
  // ignore: invalid_use_of_internal_member
  game.mount();
  await game.ready();
  game.update(0);
  return game;
}

/// What a device remembers it bought, in memory.
class MemoryOwnedStore implements OwnedStore {
  MemoryOwnedStore([Set<Product> owned = const {}]) : owned = {...owned};

  Set<Product> owned;

  @override
  Future<Set<Product>> load() async => owned;

  @override
  Future<void> save(Set<Product> owned) async => this.owned = {...owned};
}

/// Whether the commander offer was shown, in memory.
class MemoryOfferMemory implements OfferMemory {
  MemoryOfferMemory({this.shown = false});

  bool shown;

  @override
  Future<bool> load() async => shown;

  @override
  Future<void> save() async => shown = true;
}

/// A store that is there and sells everything at 4,99 €, and remembers
/// what it was asked.
class FakeStoreGateway implements StoreGateway {
  final updates = StreamController<List<StorePurchase>>.broadcast();
  final bought = <Product>[];
  var restored = 0;

  @override
  String get store => 'app_store';

  @override
  Future<bool> available() async => true;

  @override
  Future<List<Offer>> offers(Set<Product> products) async => [
    for (final product in products) Offer(product: product, price: '4,99 €'),
  ];

  @override
  Future<void> buy(Product product) async => bought.add(product);

  @override
  Future<void> restore() async => restored++;

  @override
  Stream<List<StorePurchase>> get purchases => updates.stream;

  @override
  Future<void> finish(StorePurchase purchase) async {}
}
