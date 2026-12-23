import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Env {
  static const defaultSupabaseUrl = 'https://wowtrfleffnfaiadhujj.supabase.co';
  static const defaultSupabaseKey =
      'sb_publishable__f2Lb3vqafUovQCsYilkiQ_nVNkoNhS';

  /// The project the game talks to. A define that is no address falls back
  /// to the live project: build 4 shipped with all three defines glued into
  /// this one value by a misquoted command, and could not reach any server.
  static final supabaseUrl = checkedUrl(
    const String.fromEnvironment('SUPABASE_URL'),
    fallback: defaultSupabaseUrl,
  );

  static final supabaseKey = checkedKey(
    const String.fromEnvironment('SUPABASE_KEY'),
    fallback: defaultSupabaseKey,
  );

  /// [value] if it is a bare http(s) address, else [fallback]. Empty means
  /// not defined and falls back without a word.
  static String checkedUrl(String value, {required String fallback}) {
    if (value.isEmpty) {
      return fallback;
    }
    final uri = Uri.tryParse(value);
    final valid =
        !value.contains(RegExp(r'\s')) &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        !uri.hasQuery;
    if (valid) {
      return value;
    }
    debugPrint('SUPABASE_URL "$value" is no address, using $fallback');
    return fallback;
  }

  /// [value] unless it holds whitespace or a stray `--dart-define`.
  static String checkedKey(String value, {required String fallback}) {
    if (value.isEmpty) {
      return fallback;
    }
    if (value.contains(RegExp(r'\s')) || value.contains('--')) {
      debugPrint('SUPABASE_KEY is malformed, using the default key');
      return fallback;
    }
    return value;
  }

  /// Fixed room for local testing, so two instances meet. Without it every
  /// start opens a fresh private room, as in the browser.
  static const room = String.fromEnvironment('ROOM');

  /// The browser game. Room links from the apps point here, so the code
  /// scanned or opened anywhere leads into the same room. The landing page
  /// one level up passes on links of older apps that still lack `play/`.
  static const webUrl = String.fromEnvironment(
    'WEB_URL',
    defaultValue: 'https://panzergefecht.de/play/',
  );

  /// Securing the guest account and signing in on another device. Off until
  /// the project sends mails through its own SMTP server, see docs/development.md.
  /// Build with `--dart-define=ACCOUNTS=true` to switch it on.
  static const accounts = bool.fromEnvironment('ACCOUNTS');

  /// In-app purchases, the switch every Kalkar IT app shares
  /// (tool/werkbank/STANDARD.md, "In-app purchases"): `PURCHASES=true` sells
  /// the commander pack (the store builds, tool/release_env.sh),
  /// `PURCHASES=false` sells nothing and gives every perk to everyone, and
  /// without the define (debug, tests, web, forks) there is neither a shop nor
  /// a perk. See docs/purchases.md.
  static const _purchases = String.fromEnvironment('PURCHASES');

  /// Whether this build sells (`PURCHASES=true`).
  static const purchases = _purchases == 'true';

  /// Whether this build gives everything for free (`PURCHASES=false`).
  static const allFree = _purchases == 'false';

  /// Pilots a room holds, and the Realtime messages a second all rooms and
  /// phone controllers of the project may use together. Both follow the
  /// Supabase plan, whose limits count for the whole project. The project
  /// is on Pro: 2500 a second, planned with 2000, about eight rooms of four
  /// (docs/netcode.md, "Rooms and room sizes"). Back on the free plan, build
  /// with `MAX_PILOTS=2` and `REALTIME_BUDGET=80`.
  /// Screenshot mode for the store pictures (store/ios/README.md): the own
  /// tank takes no damage, it stays day without fog, the difficulty starts
  /// on easy (endless ammunition), and a defense round opens at
  /// [shotWave] with a grown base and funds for guns. Playing a scene by
  /// hand in the simulator lost the tank within seconds and the light to
  /// chance. Never set it for a build that goes out.
  static const shots = bool.fromEnvironment('SHOTS');
  static const shotWave = int.fromEnvironment('SHOT_WAVE', defaultValue: 3);

  /// A CPU brain drives the own tank of a screenshot build, so a scene can
  /// be filmed as a round that is played (tool/streuwerk/record_scenes.sh)
  /// instead of a tank that stands still. Only with [shots].
  static const shotDrive = bool.fromEnvironment('SHOT_DRIVE');

  /// Draws both touch sticks held over to one side while nobody touches
  /// them, for the picture of the controls. The battle and the phone
  /// controller scenes of tool/store_shots.sh pose them as well.
  static bool get shotSticks =>
      !shotDrive &&
      (const bool.fromEnvironment('SHOT_STICKS') ||
          shotScene == 'battle' ||
          shotScene == 'pad');

  /// The scene tool/store_shots.sh asks a screenshot build for, passed as
  /// a launch argument (`-SHOT_SCENE battle`), which iOS, tvOS and macOS
  /// put into the user defaults, so one build takes every picture: the game
  /// walks there by itself and saves its own frame to [shotOut]. Taking
  /// them by hand cost 10 to 20 tries a picture. Dart sees no environment
  /// variables on iOS, hence the arguments. Set by [loadShots].
  static String? shotScene;

  /// `de` or `en` for the scene, the language of the device otherwise.
  static String? shotLang;

  static const _sceneDefine = String.fromEnvironment('SHOT_SCENE');
  static const _langDefine = String.fromEnvironment('SHOT_LANG');
  static String? _defined(String value) => value.isEmpty ? null : value;

  /// Where the finished frame goes, a path the app may write to.
  static String? shotOut;

  /// The ground (`MapTheme.all` index) and the vehicle (`TankType` index)
  /// for the scene, a random ground and the Hermelin otherwise.
  static int? shotMap;
  static int? shotTank;

  /// The defense layout (`DefenseMap` index) for the scene.
  static int? shotLayout;

  /// Reads the launch arguments of a screenshot build, see [shotScene].
  /// Android has no launch arguments that reach the preferences, so a Wear
  /// OS build takes scene and language as defines instead
  /// (`--dart-define=SHOT_SCENE=battle`, store/android/README.md).
  static Future<void> loadShots() async {
    if (!shots || kIsWeb) {
      return;
    }
    final prefs = SharedPreferencesAsync();
    shotScene = await prefs.getString('SHOT_SCENE') ?? _defined(_sceneDefine);
    shotLang = await prefs.getString('SHOT_LANG') ?? _defined(_langDefine);
    shotOut = await prefs.getString('SHOT_OUT');
    shotMap = int.tryParse(await prefs.getString('SHOT_MAP') ?? '');
    shotTank = int.tryParse(await prefs.getString('SHOT_TANK') ?? '');
    shotLayout = int.tryParse(await prefs.getString('SHOT_LAYOUT') ?? '');
  }

  static const maxPilots = int.fromEnvironment('MAX_PILOTS', defaultValue: 4);
  static const realtimeBudget = int.fromEnvironment(
    'REALTIME_BUDGET',
    defaultValue: 2000,
  );
}
