/// Flutter bindings for Apple's GroupActivities (SharePlay) on iOS and macOS.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'group_activities_platform_interface.dart';
import 'src/models.dart';

export 'src/exceptions.dart';
export 'src/models.dart';

/// SharePlay for Flutter.
///
/// A typical flow:
///
/// 1. Listen to [events] early (for example in `initState` of the root
///    widget). A session that launched the app is reported there.
/// 2. Call [startActivity] while a FaceTime call is active ([isEligible]).
/// 3. On [SessionReceived] (on every device, including the starter) call
///    [join].
/// 4. Keep state in sync with [sendJson] and [MessageReceived].
/// 5. [SessionStateChanged] with [GroupSessionState.invalidated] means the
///    session is over.
class GroupActivities {
  /// Creates the API object. It holds no state; create it anywhere.
  const GroupActivities();

  static GroupActivitiesPlatform get _platform =>
      GroupActivitiesPlatform.instance;

  /// Session events. Broadcast: listen as many times as you like.
  ///
  /// When the first listener subscribes, the current eligibility and the
  /// current session (if any) are sent. Later listeners do not get them
  /// again: call [isEligible] and [currentSession] to catch up.
  Stream<GroupActivitiesEvent> get events => _platform.events;

  /// Whether a conversation that can start SharePlay (a FaceTime call) is
  /// active. `GroupStateObserver.isEligibleForGroupSession`.
  Future<bool> isEligible() => _platform.isEligible();

  /// The `activityIdentifier` both devices must agree on. Set it with the
  /// `GroupActivityIdentifier` key in Info.plist; the default is
  /// `<bundle identifier>.group-activity`.
  Future<String> activityIdentifier() => _platform.activityIdentifier();

  /// Starts [activity] for the people in the current call.
  ///
  /// With [prepare] (the default) the system may ask whether to SharePlay
  /// or to start only here; see [StartActivityResult.preference].
  /// Throws [ActivationFailedException] if activation fails.
  Future<StartActivityResult> startActivity(
    GroupActivity activity, {
    bool prepare = true,
  }) => _platform.startActivity(activity, prepare: prepare);

  /// The current session, or `null`.
  Future<GroupSessionInfo?> currentSession() => _platform.currentSession();

  /// Joins the current session. Throws [NoSessionException] if there is none.
  Future<void> join() => _platform.join();

  /// Leaves the current session; the others keep going.
  Future<void> leave() => _platform.leave();

  /// Ends the current session for everyone.
  Future<void> end() => _platform.end();

  /// Sends [data] to everyone, or only to the participant ids in [to].
  ///
  /// [reliable] chooses the reliable (ordered, retried) or the unreliable
  /// (fast, may drop) messenger. Requires a joined session
  /// ([NotJoinedException] otherwise).
  ///
  /// The sender never receives its own message: update local state yourself
  /// when you send.
  ///
  /// SharePlay caps the size of one message, and the cap is not documented by
  /// Apple. Keep each message small (the example app stays under 48 KB) and
  /// split larger state into several messages. An oversized message fails
  /// with [SendFailedException].
  Future<void> send(Uint8List data, {List<String>? to, bool reliable = true}) =>
      _platform.send(data, to: to, reliable: reliable);

  /// Sends [value] encoded as JSON. Read it with [GroupMessage.json].
  Future<void> sendJson(
    Object? value, {
    List<String>? to,
    bool reliable = true,
  }) => send(
    Uint8List.fromList(utf8.encode(jsonEncode(value))),
    to: to,
    reliable: reliable,
  );
}
