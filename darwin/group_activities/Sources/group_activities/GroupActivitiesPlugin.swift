import Combine
import Foundation
import GroupActivities

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

/// Flutter entry point. Calls arrive on the main thread and are handed to
/// async handlers; results and events are always sent back on the main actor.
///
/// The plugin starts waiting for SharePlay sessions as soon as it is
/// registered, so a session that launches the app is not lost. Until Dart
/// listens to the event channel, only the latest session is kept; it is
/// reported when Dart starts listening.
public class GroupActivitiesPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var eventSink: FlutterEventSink?
  private let observer = GroupStateObserver()
  private var eligibilityCancellable: AnyCancellable?
  private var sessionsTask: Task<Void, Never>?
  /// The current session and everything that watches it.
  @MainActor private var current: SessionController?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = GroupActivitiesPlugin()
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    let channel = FlutterMethodChannel(
      name: "jp.co.mizou/group_activities", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(instance, channel: channel)
    let events = FlutterEventChannel(
      name: "jp.co.mizou/group_activities/events", binaryMessenger: messenger)
    events.setStreamHandler(instance)
    instance.start()
  }

  private func start() {
    eligibilityCancellable = observer.$isEligibleForGroupSession
      .removeDuplicates()
      .receive(on: DispatchQueue.main)
      .sink { [weak self] eligible in
        self?.emit(["event": "eligibility", "eligible": eligible])
      }
    sessionsTask = Task { @MainActor [weak self] in
      for await session in FlutterGroupActivity.sessions() {
        self?.adopt(session)
      }
    }
  }

  /// Replaces the current session with [session] and reports it.
  @MainActor
  private func adopt(_ session: GroupSession<FlutterGroupActivity>) {
    if let old = current {
      // The same session again: keep the controller that already watches it.
      if old.session.id == session.id { return }
      // stop() removes the state subscription, so report the end ourselves.
      old.stop()
      emit(["event": "state", "sessionId": old.sessionId, "state": "invalidated"])
      old.session.leave()
    }
    let controller = SessionController(session: session) { [weak self] event in
      self?.emit(event)
    } onInvalidated: { [weak self] id in
      if self?.current?.session.id == id { self?.current = nil }
    }
    current = controller
    emit(["event": "session", "session": controller.snapshot])
    controller.start()
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    Task { @MainActor in
      do {
        guard let value = try await self.route(call.method, args) else {
          result(FlutterMethodNotImplemented)
          return
        }
        result(value is NSNull ? nil : value)
      } catch {
        result(PluginError.wrap(error).flutterError)
      }
    }
  }

  /// Returns `nil` for unknown methods and `NSNull()` for void results.
  @MainActor
  private func route(_ method: String, _ args: [String: Any]) async throws -> Any? {
    switch method {
    case "isEligible":
      return observer.isEligibleForGroupSession
    case "activityIdentifier":
      return FlutterGroupActivity.activityIdentifier
    case "startActivity":
      return try await startActivity(args)
    case "currentSession":
      return current?.snapshot ?? NSNull()
    case "join":
      try requireSession().session.join()
      return NSNull()
    case "leave":
      try requireSession().session.leave()
      return NSNull()
    case "end":
      try requireSession().session.end()
      return NSNull()
    case "send":
      try await requireSession().send(
        try args.bytes("data"),
        to: args["to"] as? [String],
        reliable: args.bool("reliable", default: true))
      return NSNull()
    default:
      return nil
    }
  }

  @MainActor
  private func requireSession() throws -> SessionController {
    guard let c = current else { throw PluginError.noSession() }
    return c
  }

  /// Asks the system how to start the activity, then activates it.
  ///
  /// Returns `{result, activated}`: `result` is the
  /// `prepareForActivation()` answer (or `"skipped"`), `activated` whether
  /// `activate()` started SharePlay.
  @MainActor
  private func startActivity(_ args: [String: Any]) async throws -> [String: Any] {
    let activity = try FlutterGroupActivity(try args.map("activity"))
    var prepared = "skipped"
    if args.bool("prepare", default: true) {
      let r = await activity.prepareForActivation()
      prepared = r.dartName
      if r != .activationPreferred {
        return ["result": prepared, "activated": false]
      }
    }
    do {
      let activated = try await activity.activate()
      return ["result": prepared, "activated": activated]
    } catch {
      throw PluginError.wrap(error, code: "activationFailed")
    }
  }

  // MARK: - Events

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    eventSink = events
    events(["event": "eligibility", "eligible": observer.isEligibleForGroupSession])
    MainActor.assumeIsolated {
      if let c = current { events(["event": "session", "session": c.snapshot]) }
    }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func emit(_ event: [String: Any]) {
    eventSink?(event)
  }
}

/// Watches one `GroupSession`: state, participants, activity and messages.
@MainActor
final class SessionController {
  let session: GroupSession<FlutterGroupActivity>
  private let reliable: GroupSessionMessenger
  private let unreliable: GroupSessionMessenger
  private let emit: ([String: Any]) -> Void
  private let onInvalidated: (UUID) -> Void
  private var cancellables: Set<AnyCancellable> = []
  private var tasks: [Task<Void, Never>] = []

  init(
    session: GroupSession<FlutterGroupActivity>,
    emit: @escaping ([String: Any]) -> Void,
    onInvalidated: @escaping (UUID) -> Void
  ) {
    self.session = session
    self.reliable = GroupSessionMessenger(session: session, deliveryMode: .reliable)
    self.unreliable = GroupSessionMessenger(session: session, deliveryMode: .unreliable)
    self.emit = emit
    self.onInvalidated = onInvalidated
  }

  var sessionId: String { session.id.uuidString }

  var snapshot: [String: Any] {
    [
      "id": sessionId,
      "state": Self.stateName(session.state),
      "localParticipant": session.localParticipant.id.uuidString,
      "participants": session.activeParticipants.map { $0.id.uuidString }.sorted(),
      "activity": session.activity.dartMap,
      "isLocallyInitiated": session.isLocallyInitiated,
    ]
  }

  func start() {
    // `$state` below drops its current value, so a session that ended before
    // it was adopted would never be cleaned up.
    if case .invalidated = session.state {
      stateChanged(session.state)
      return
    }
    session.$state
      .dropFirst()
      .receive(on: DispatchQueue.main)
      .sink { [weak self] state in self?.stateChanged(state) }
      .store(in: &cancellables)
    session.$activeParticipants
      .dropFirst()
      .receive(on: DispatchQueue.main)
      .sink { [weak self] participants in
        guard let self else { return }
        self.emit([
          "event": "participants", "sessionId": self.sessionId,
          "participants": participants.map { $0.id.uuidString }.sorted(),
        ])
      }
      .store(in: &cancellables)
    session.$activity
      .dropFirst()
      .receive(on: DispatchQueue.main)
      .sink { [weak self] activity in
        guard let self else { return }
        self.emit(["event": "activity", "sessionId": self.sessionId, "activity": activity.dartMap])
      }
      .store(in: &cancellables)
    for (messenger, isReliable) in [(reliable, true), (unreliable, false)] {
      tasks.append(
        Task { @MainActor [weak self] in
          for await (data, context) in messenger.messages(of: Data.self) {
            guard let self else { return }
            self.emit([
              "event": "message", "sessionId": self.sessionId,
              "from": context.source.id.uuidString,
              "data": FlutterStandardTypedData(bytes: data),
              "reliable": isReliable,
            ])
          }
        })
    }
  }

  func stop() {
    cancellables.removeAll()
    tasks.forEach { $0.cancel() }
    tasks.removeAll()
  }

  func send(_ data: Data, to ids: [String]?, reliable isReliable: Bool) async throws {
    guard case .joined = session.state else {
      throw PluginError.notJoined(Self.stateName(session.state))
    }
    var to = Participants.all
    if let ids {
      let me = session.localParticipant.id.uuidString
      var set = Set<Participant>()
      for id in ids where id != me {
        guard let p = session.activeParticipants.first(where: { $0.id.uuidString == id }) else {
          throw PluginError.unknownParticipant(id)
        }
        set.insert(p)
      }
      // Only this device was addressed: nothing to send.
      if set.isEmpty { return }
      to = .only(set)
    }
    do {
      try await (isReliable ? reliable : unreliable).send(data, to: to)
    } catch {
      throw PluginError.wrap(error, code: "sendFailed")
    }
  }

  private func stateChanged(_ state: GroupSession<FlutterGroupActivity>.State) {
    var event: [String: Any] = [
      "event": "state", "sessionId": sessionId, "state": Self.stateName(state),
    ]
    if case .invalidated(let reason) = state {
      event["reason"] = errorMap(reason)
    }
    emit(event)
    if case .invalidated = state {
      stop()
      onInvalidated(session.id)
    }
  }

  static func stateName(_ state: GroupSession<FlutterGroupActivity>.State) -> String {
    switch state {
    case .waiting: return "waiting"
    case .joined: return "joined"
    case .invalidated: return "invalidated"
    @unknown default: return "invalidated"
    }
  }
}
