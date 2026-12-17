import 'dart:convert';

import 'package:flutter/foundation.dart';

/// `GroupActivityMetadata.ActivityType`: how the system describes the
/// activity in FaceTime and the share sheet.
enum GroupActivityType {
  /// The generic activity type.
  generic,

  /// The listen together activity type.
  listenTogether,

  /// The watch together activity type.
  watchTogether,

  /// Needs an app built with Xcode 27 or later; older Xcode sends [generic].
  playTogether,

  /// The workout together activity type.
  workoutTogether,

  /// The shop together activity type.
  shopTogether,

  /// The read together activity type.
  readTogether,

  /// The explore together activity type.
  exploreTogether,

  /// The learn together activity type.
  learnTogether,

  /// The create together activity type.
  createTogether,
}

/// An activity people do together over SharePlay.
///
/// The plugin registers one native `GroupActivity` type; [id] tells your
/// app's activities apart (for example `'whiteboard'` or `'quiz'`). Every
/// field travels to the other participants, who receive it in
/// [GroupSessionInfo.activity].
@immutable
class GroupActivity {
  /// Creates a [GroupActivity].
  const GroupActivity({
    required this.id,
    required this.title,
    this.subtitle,
    this.type = GroupActivityType.generic,
    this.context,
    this.fallbackUrl,
  });

  /// App-defined name of the activity.
  final String id;

  /// Shown by the system (FaceTime, share sheet).
  final String title;

  /// Shown under [title] by the system.
  final String? subtitle;

  /// How the system describes the activity.
  final GroupActivityType type;

  /// Free-form JSON-encodable data sent with the activity, for example the
  /// document or level to open.
  final Map<String, Object?>? context;

  /// Opened on devices that do not have the app installed.
  final String? fallbackUrl;

  /// Channel representation.
  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'type': type.name,
    'context': context == null ? null : jsonEncode(context),
    'fallbackUrl': fallbackUrl,
  };

  /// Reads the channel representation.
  factory GroupActivity.fromMap(Map<Object?, Object?> map) {
    final context = map['context'] as String?;
    return GroupActivity(
      id: map['id'] as String,
      title: map['title'] as String,
      subtitle: map['subtitle'] as String?,
      type:
          GroupActivityType.values.asNameMap()[map['type']] ??
          GroupActivityType.generic,
      context: context == null
          ? null
          : (jsonDecode(context) as Map).cast<String, Object?>(),
      fallbackUrl: map['fallbackUrl'] as String?,
    );
  }

  @override
  String toString() => 'GroupActivity($id, $title)';
}

/// The answer of `GroupActivity.prepareForActivation()`.
enum ActivationPreference {
  /// The user chose SharePlay (or there was nothing to ask).
  activationPreferred,

  /// The user chose to start the activity only for themselves.
  activationDisabled,

  /// The user dismissed the dialog.
  cancelled,

  /// `prepare: false` was passed, so the system was not asked.
  skipped,
}

/// Result of `GroupActivities.startActivity`.
@immutable
class StartActivityResult {
  /// Creates a [StartActivityResult].
  const StartActivityResult({
    required this.preference,
    required this.activated,
  });

  /// What `prepareForActivation()` returned.
  final ActivationPreference preference;

  /// Whether SharePlay was started. When `false` with
  /// [ActivationPreference.activationDisabled], run the activity locally.
  final bool activated;

  /// Creates a [StartActivityResult] from a platform channel map.
  factory StartActivityResult.fromMap(Map<Object?, Object?> map) =>
      StartActivityResult(
        preference: ActivationPreference.values.byName(map['result'] as String),
        activated: map['activated'] as bool,
      );

  @override
  String toString() =>
      'StartActivityResult($preference, activated: $activated)';
}

/// `GroupSession.State`.
enum GroupSessionState {
  /// Received but not joined yet. Call `join()`.
  waiting,

  /// Joined: messages can be sent and received.
  joined,

  /// Ended. The session cannot be used any more.
  invalidated,
}

/// A snapshot of the current SharePlay session.
@immutable
class GroupSessionInfo {
  /// Creates a [GroupSessionInfo].
  const GroupSessionInfo({
    required this.id,
    required this.state,
    required this.localParticipant,
    required this.participants,
    required this.activity,
    required this.isLocallyInitiated,
  });

  /// `GroupSession.id`.
  final String id;

  /// The state.
  final GroupSessionState state;

  /// Id of this device's participant.
  final String localParticipant;

  /// Ids of the active participants, including [localParticipant] once
  /// joined. Ids are stable for the session only.
  final List<String> participants;

  /// The activity that the session is running.
  final GroupActivity activity;

  /// Whether this device started the session.
  final bool isLocallyInitiated;

  /// Creates a [GroupSessionInfo] from a platform channel map.
  factory GroupSessionInfo.fromMap(Map<Object?, Object?> map) =>
      GroupSessionInfo(
        id: map['id'] as String,
        state: GroupSessionState.values.byName(map['state'] as String),
        localParticipant: map['localParticipant'] as String,
        participants: List.unmodifiable(
          (map['participants'] as List).cast<String>(),
        ),
        activity: GroupActivity.fromMap(map['activity'] as Map),
        isLocallyInitiated: map['isLocallyInitiated'] as bool,
      );

  @override
  String toString() =>
      'GroupSessionInfo($id, $state, ${participants.length} participants)';
}

/// The native error carried by [SessionStateChanged.reason].
@immutable
class NativeError {
  /// Creates a [NativeError].
  const NativeError({
    required this.domain,
    required this.code,
    required this.message,
  });

  /// The domain.
  final String domain;

  /// The code.
  final int code;

  /// The message.
  final String message;

  @override
  String toString() => 'NativeError($domain $code: $message)';
}

/// A message received through `GroupSessionMessenger`.
@immutable
class GroupMessage {
  /// Creates a [GroupMessage].
  const GroupMessage({
    required this.sessionId,
    required this.from,
    required this.data,
    required this.reliable,
  });

  /// The session id.
  final String sessionId;

  /// Id of the participant that sent it.
  final String from;

  /// The raw bytes.
  final Uint8List data;

  /// Whether it came through the reliable messenger.
  final bool reliable;

  /// [data] as UTF-8 text.
  String get text => utf8.decode(data);

  /// [data] decoded as JSON (what `sendJson` sends).
  Object? get json => jsonDecode(text);
}

/// Everything the plugin reports through `GroupActivities.events`.
sealed class GroupActivitiesEvent {
  const GroupActivitiesEvent();

  /// Decodes one event-channel map. Returns `null` for unknown events.
  static GroupActivitiesEvent? fromMap(Map<Object?, Object?> map) {
    switch (map['event']) {
      case 'eligibility':
        return EligibilityChanged(map['eligible'] as bool);
      case 'session':
        return SessionReceived(GroupSessionInfo.fromMap(map['session'] as Map));
      case 'state':
        final reason = map['reason'] as Map?;
        return SessionStateChanged(
          sessionId: map['sessionId'] as String,
          state: GroupSessionState.values.byName(map['state'] as String),
          reason: reason == null
              ? null
              : NativeError(
                  domain: reason['domain'] as String,
                  code: reason['code'] as int,
                  message: reason['message'] as String,
                ),
        );
      case 'participants':
        return ParticipantsChanged(
          sessionId: map['sessionId'] as String,
          participants: List.unmodifiable(
            (map['participants'] as List).cast<String>(),
          ),
        );
      case 'activity':
        return ActivityChanged(
          sessionId: map['sessionId'] as String,
          activity: GroupActivity.fromMap(map['activity'] as Map),
        );
      case 'message':
        return MessageReceived(
          GroupMessage(
            sessionId: map['sessionId'] as String,
            from: map['from'] as String,
            data: map['data'] as Uint8List,
            reliable: map['reliable'] as bool? ?? true,
          ),
        );
      default:
        return null;
    }
  }
}

/// Whether a FaceTime call (or Messages conversation) that can start
/// SharePlay is active. Sent when listening starts and on every change.
final class EligibilityChanged extends GroupActivitiesEvent {
  /// Creates a [EligibilityChanged].
  const EligibilityChanged(this.eligible);

  /// The eligible.
  final bool eligible;
}

/// A new session arrived: started here, by another participant, or the one
/// that launched the app. It starts in [GroupSessionState.waiting]; call
/// `join()` to take part.
final class SessionReceived extends GroupActivitiesEvent {
  /// Creates a [SessionReceived].
  const SessionReceived(this.session);

  /// The session.
  final GroupSessionInfo session;
}

/// The session state changed. [GroupSessionState.invalidated] means the
/// session ended (left, ended by someone, or the call finished).
final class SessionStateChanged extends GroupActivitiesEvent {
  /// Creates a [SessionStateChanged].
  const SessionStateChanged({
    required this.sessionId,
    required this.state,
    this.reason,
  });

  /// The session id.
  final String sessionId;

  /// The state.
  final GroupSessionState state;

  /// Why the session was invalidated, if it was.
  final NativeError? reason;
}

/// Participants joined or left.
final class ParticipantsChanged extends GroupActivitiesEvent {
  /// Creates a [ParticipantsChanged].
  const ParticipantsChanged({
    required this.sessionId,
    required this.participants,
  });

  /// The session id.
  final String sessionId;

  /// The participants.
  final List<String> participants;
}

/// Someone replaced the session's activity.
final class ActivityChanged extends GroupActivitiesEvent {
  /// Creates a [ActivityChanged].
  const ActivityChanged({required this.sessionId, required this.activity});

  /// The session id.
  final String sessionId;

  /// The activity.
  final GroupActivity activity;
}

/// A message arrived from another participant.
final class MessageReceived extends GroupActivitiesEvent {
  /// Creates a [MessageReceived].
  const MessageReceived(this.message);

  /// The message.
  final GroupMessage message;
}
