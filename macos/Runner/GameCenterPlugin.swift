#if os(macOS)
  import FlutterMacOS
#else
  import Flutter
#endif
import GameKit

/// The native half of `lib/src/app/game_center.dart`: mirrors badges and
/// standings to Game Center, so they show in Apple's Games app and on the
/// player's profile.
///
/// The same file sits in `ios/`, `tvos/` and `macos/`; keep the three alike.
///
/// Signing in is quiet on purpose: a player signed in to Game Center on the
/// device is taken as they are, and one who is not gets no sign-in sheet in
/// the middle of the game (`authenticateHandler` hands one over, which is
/// left unshown). Everything else fails quietly until a player is there.
class GameCenterPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    #if os(macOS)
      let messenger = registrar.messenger
    #else
      let messenger = registrar.messenger()
    #endif
    let channel = FlutterMethodChannel(name: "wargame/game_center", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(GameCenterPlugin(), channel: channel)
  }

  /// The callers waiting for the first answer of `authenticateHandler`,
  /// which GameKit may call again later (after the player signs in or out
  /// in the settings); later answers only update `isAuthenticated`.
  private var waiting: [FlutterResult] = []
  private var asked = false
  private var answered = false

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "signIn":
      signIn(result)
    case "unlock":
      guard GKLocalPlayer.local.isAuthenticated,
        let ids = args["ids"] as? [String], !ids.isEmpty
      else {
        result(false)
        return
      }
      // Reporting a badge Game Center already holds as complete would show
      // its banner again: the game sends all owned badges at every start.
      GKAchievement.loadAchievements { held, _ in
        let done = Set((held ?? []).filter { $0.isCompleted }.map { $0.identifier })
        let achievements = ids.filter { !done.contains($0) }.map { id -> GKAchievement in
          let achievement = GKAchievement(identifier: id)
          achievement.percentComplete = 100
          achievement.showsCompletionBanner = true
          return achievement
        }
        if achievements.isEmpty {
          DispatchQueue.main.async { result(true) }
          return
        }
        GKAchievement.report(achievements) { error in
          DispatchQueue.main.async { result(error == nil) }
        }
      }
    case "submit":
      guard GKLocalPlayer.local.isAuthenticated,
        let board = args["board"] as? String,
        let value = args["value"] as? Int
      else {
        result(false)
        return
      }
      GKLeaderboard.submitScore(
        value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]
      ) { error in
        DispatchQueue.main.async { result(error == nil) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func signIn(_ result: @escaping FlutterResult) {
    let player = GKLocalPlayer.local
    if player.isAuthenticated || answered {
      result(player.isAuthenticated)
      return
    }
    waiting.append(result)
    if asked {
      return
    }
    asked = true
    player.authenticateHandler = { [weak self] _, _ in
      // A sign-in view controller, if GameKit hands one over, stays
      // unshown: see the comment on the class.
      DispatchQueue.main.async {
        guard let self = self else { return }
        self.answered = true
        let done = self.waiting
        self.waiting = []
        for waiter in done {
          waiter(GKLocalPlayer.local.isAuthenticated)
        }
      }
    }
  }
}
