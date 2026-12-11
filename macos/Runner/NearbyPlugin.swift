#if os(macOS)
  import Cocoa
  import FlutterMacOS
#else
  import Flutter
  import UIKit
#endif
import CryptoKit
import MultipeerConnectivity

/// The native half of `lib/src/net/nearby_link.dart`: devices in the same
/// room talk to each other directly over Multipeer Connectivity (Wi-Fi and
/// Bluetooth, no server), so a phone used as a controller and a room of
/// people on one sofa cost none of the project's Realtime messages.
///
/// The same file sits in `ios/`, `tvos/` and `macos/`; keep the three alike.
///
/// Dart hands over the whole wanted state with `configure`:
///
/// - `advertise`: what this device shows to others (`h` holds hashes of the
///   codes it takes part in, a room adds its code and host for the list of
///   rooms nearby), or nothing to stay hidden.
/// - `accept`: the codes themselves. An invitation only counts with a proof
///   of one of them as its context: a tag of the code over both names,
///   never the code itself. Knowing a hash from the air is not enough, and
///   whoever shows a stolen hash to be invited learns no code either.
/// - `seek`: codes this device looks for. A found device showing the hash
///   is invited. With `m` both ends look for each other (a room), and the
///   one with the smaller name invites, so they do not invite each other
///   at the same moment.
/// - `scan`: also report every device found, for the list of rooms.
///
/// Everybody ends up in one session, and Dart tells the topics apart.
class NearbyPlugin: NSObject, FlutterPlugin, FlutterStreamHandler, MCSessionDelegate,
  MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate
{
  /// The Bonjour service, declared as `_panzer-nah._tcp` and `._udp` in the
  /// Info.plist.
  private static let service = "panzer-nah"

  /// More than a room of four with a phone each never needs; Multipeer
  /// itself stops at eight.
  private static let maxPeers = 7

  static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = NearbyPlugin()
    #if os(macOS)
      let messenger = registrar.messenger
    #else
      let messenger = registrar.messenger()
    #endif
    let methods = FlutterMethodChannel(name: "wargame/nearby", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(plugin, channel: methods)
    FlutterEventChannel(name: "wargame/nearby/events", binaryMessenger: messenger)
      .setStreamHandler(plugin)
  }

  /// A random name: the device's own is "iPhone" for everybody since iOS 16,
  /// and the name is only there to tell peers apart.
  private let me = MCPeerID(
    displayName: String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12)))
  private var session: MCSession?
  private var advertiser: MCNearbyServiceAdvertiser?
  private var advertised: [String: String]?
  private var browser: MCNearbyServiceBrowser?
  private var sink: FlutterEventSink?

  private var accept = Set<String>()
  private var seek: [(hash: String, code: String, mutual: Bool)] = []
  private var scan = false
  private var found: [MCPeerID: [String: String]] = [:]
  private var inviting = Set<MCPeerID>()

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "configure":
      configure(call.arguments as? [String: Any] ?? [:])
      result(me.displayName)
    case "send":
      if let args = call.arguments as? [String: Any], let text = args["d"] as? String,
        let data = text.data(using: .utf8), let session = session,
        !session.connectedPeers.isEmpty
      {
        // Tank states and sticks are outdated by the next one: no waiting
        // for a lost one to be sent again.
        let reliable = args["r"] as? Bool ?? true
        try? session.send(
          data, toPeers: session.connectedPeers, with: reliable ? .reliable : .unreliable)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func configure(_ args: [String: Any]) {
    let info = args["advertise"] as? [String: String]
    accept = Set(args["accept"] as? [String] ?? [])
    seek = (args["seek"] as? [[String: Any]] ?? []).compactMap { entry in
      guard let hash = entry["h"] as? String, let code = entry["c"] as? String else {
        return nil
      }
      return (hash, code, entry["m"] as? Bool ?? false)
    }
    scan = args["scan"] as? Bool ?? false

    if info != advertised {
      advertiser?.stopAdvertisingPeer()
      advertiser = nil
      advertised = info
      if let info = info {
        let next = MCNearbyServiceAdvertiser(
          peer: me, discoveryInfo: info, serviceType: NearbyPlugin.service)
        next.delegate = self
        next.startAdvertisingPeer()
        advertiser = next
      }
    }

    let browse = scan || !seek.isEmpty
    if browse && browser == nil {
      let next = MCNearbyServiceBrowser(peer: me, serviceType: NearbyPlugin.service)
      next.delegate = self
      next.startBrowsingForPeers()
      browser = next
    } else if !browse, let old = browser {
      old.stopBrowsingForPeers()
      browser = nil
      found.removeAll()
      inviting.removeAll()
    } else {
      if scan {
        // The list of rooms opened after these were found.
        for (peer, info) in found {
          emit(["type": "found", "id": peer.displayName, "info": info])
        }
      }
      inviteFound()
    }

    if info == nil && !browse {
      dropSession()
      emit(["type": "peers", "ids": [String]()])
    }
  }

  private func currentSession() -> MCSession {
    if let session = session {
      return session
    }
    let next = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
    next.delegate = self
    session = next
    return next
  }

  private func dropSession() {
    session?.delegate = nil
    session?.disconnect()
    session = nil
    inviting.removeAll()
  }

  private func inviteFound() {
    for (peer, info) in found {
      consider(peer, info)
    }
  }

  /// Invites [peer] when it shows a code this device looks for.
  private func consider(_ peer: MCPeerID, _ info: [String: String]) {
    guard let browser = browser, !inviting.contains(peer) else {
      return
    }
    let session = currentSession()
    if session.connectedPeers.contains(peer)
      || session.connectedPeers.count >= NearbyPlugin.maxPeers
    {
      return
    }
    let hashes = Set((info["h"] ?? "").split(separator: ",").map(String.init))
    for entry in seek where hashes.contains(entry.hash) {
      if entry.mutual && me.displayName >= peer.displayName {
        continue
      }
      inviting.insert(peer)
      browser.invitePeer(
        peer, to: session,
        withContext: NearbyPlugin.proof(entry.code, from: me.displayName, to: peer.displayName),
        timeout: 15)
      return
    }
  }

  /// What an invitation carries instead of [code]: a tag of the code over
  /// the names of both ends. The invited device checks it against the codes
  /// it takes, and a device that drew the invitation with a copied hash
  /// gets nothing it can turn back into the code or use towards another.
  static func proof(_ code: String, from: String, to: String) -> Data {
    Data(HMAC<SHA256>.authenticationCode(for: proofInput(from, to), using: proofKey(code)))
  }

  static func proves(_ tag: Data, _ code: String, from: String, to: String) -> Bool {
    HMAC<SHA256>.isValidAuthenticationCode(
      tag, authenticating: proofInput(from, to), using: proofKey(code))
  }

  private static func proofKey(_ code: String) -> SymmetricKey {
    SymmetricKey(data: Data("panzer-nah-invite:\(code)".utf8))
  }

  private static func proofInput(_ from: String, _ to: String) -> Data {
    Data("\(from)>\(to)".utf8)
  }

  private func emit(_ event: [String: Any]) {
    sink?(event)
  }

  // FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  // MCSessionDelegate, called on a queue of the session's own.

  func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
    DispatchQueue.main.async {
      guard session === self.session else {
        return
      }
      if state == .connecting {
        return
      }
      self.inviting.remove(peerID)
      self.emit(["type": "peers", "ids": session.connectedPeers.map { $0.displayName }])
      if state == .notConnected {
        if session.connectedPeers.isEmpty {
          // A session that lost everybody does not always take new peers:
          // the next invitation gets a fresh one.
          self.dropSession()
        }
        // Still in sight: a short drop, try again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
          self.inviteFound()
        }
      }
    }
  }

  func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
    guard let text = String(data: data, encoding: .utf8) else {
      return
    }
    DispatchQueue.main.async {
      self.emit(["type": "data", "d": text, "from": peerID.displayName])
    }
  }

  func session(
    _ session: MCSession, didReceive stream: InputStream, withName streamName: String,
    fromPeer peerID: MCPeerID
  ) {}

  func session(
    _ session: MCSession, didStartReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID, with progress: Progress
  ) {}

  func session(
    _ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
    fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?
  ) {}

  // MCNearbyServiceAdvertiserDelegate

  func advertiser(
    _ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void
  ) {
    DispatchQueue.main.async {
      let session = self.currentSession()
      let proven =
        context.map { tag in
          self.accept.contains { code in
            NearbyPlugin.proves(tag, code, from: peerID.displayName, to: self.me.displayName)
          }
        } ?? false
      let ok = proven && session.connectedPeers.count < NearbyPlugin.maxPeers
      invitationHandler(ok, ok ? session : nil)
    }
  }

  func advertiser(
    _ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error
  ) {
    DispatchQueue.main.async {
      self.emit(["type": "error", "message": error.localizedDescription])
    }
  }

  // MCNearbyServiceBrowserDelegate

  func browser(
    _ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID,
    withDiscoveryInfo info: [String: String]?
  ) {
    DispatchQueue.main.async {
      guard browser === self.browser else {
        return
      }
      let info = info ?? [:]
      self.found[peerID] = info
      if self.scan {
        self.emit(["type": "found", "id": peerID.displayName, "info": info])
      }
      self.consider(peerID, info)
    }
  }

  func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
    DispatchQueue.main.async {
      guard browser === self.browser else {
        return
      }
      self.found.removeValue(forKey: peerID)
      self.emit(["type": "lost", "id": peerID.displayName])
    }
  }

  func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
    DispatchQueue.main.async {
      self.emit(["type": "error", "message": error.localizedDescription])
    }
  }
}
