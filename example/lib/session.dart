import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:group_activities/group_activities.dart';

import 'protocol.dart';

/// Participants who just joined, as seen by a device that may already have
/// been in the session.
class Newcomers {
  const Newcomers({
    required this.ids,
    required this.previous,
    required this.wasIn,
  });

  /// The participant ids that were not in the session before.
  final List<String> ids;

  /// The participants before the change (sorted, includes this device when
  /// [wasIn]).
  final List<String> previous;

  /// Whether this device was already in the session. A newcomer itself must
  /// not push its (empty) state onto the others.
  final bool wasIn;
}

/// The one place that listens to [GroupActivities.events].
///
/// Events are only replayed to the first listener (see
/// [GroupActivities.events]), so the app subscribes once here and hands
/// decoded messages and newcomers to each tab.
class SharePlaySession extends ChangeNotifier {
  SharePlaySession() {
    _sub = _shareplay.events.listen(_onEvent);
    _shareplay.activityIdentifier().then((id) {
      if (_disposed) return;
      identifier = id;
      notifyListeners();
    });
  }

  static const _shareplay = GroupActivities();
  static const activity = GroupActivity(
    id: 'playground',
    title: 'SharePlay playground',
    subtitle: 'group_activities example',
    type: GroupActivityType.playTogether,
  );

  late final StreamSubscription<GroupActivitiesEvent> _sub;
  final _messages = StreamController<Incoming>.broadcast();
  final _newcomers = StreamController<Newcomers>.broadcast();

  String identifier = '';
  bool eligible = false;
  GroupSessionInfo? session;
  GroupSessionState? state;
  List<String> participants = const [];
  final log = <String>[];

  /// Messages from other participants. Unknown types are already dropped.
  Stream<Incoming> get messages => _messages.stream;

  /// Fired when participants join.
  Stream<Newcomers> get newcomers => _newcomers.stream;

  bool get joined => state == GroupSessionState.joined;
  bool get inSession => session != null;

  /// This device's participant id, or `'local'` outside a session.
  String get me => session?.localParticipant ?? 'local';

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    _messages.close();
    _newcomers.close();
    super.dispose();
  }

  void add(String line) {
    log.insert(0, line);
    if (log.length > 50) log.removeLast();
    notifyListeners();
  }

  Future<void> _onEvent(GroupActivitiesEvent event) async {
    switch (event) {
      case EligibilityChanged(:final eligible):
        this.eligible = eligible;
        add('eligible: $eligible');
      case SessionReceived(:final session):
        this.session = session;
        state = session.state;
        participants = session.participants;
        add('session ${short(session.id)} (${session.activity.title})');
        await run(_shareplay.join);
      case SessionStateChanged(:final state, :final reason):
        this.state = state;
        if (state == GroupSessionState.invalidated) {
          session = null;
          participants = const [];
        }
        add('state: ${state.name}${reason == null ? '' : ' ($reason)'}');
      case ParticipantsChanged(:final participants):
        final local = session?.localParticipant;
        // Only a device that was already in the session knows the state.
        final previous = this.participants;
        final wasIn = local != null && previous.contains(local);
        final ids = [
          for (final p in participants)
            if (p != local && !previous.contains(p)) p,
        ];
        this.participants = participants;
        add('participants: ${participants.length}');
        if (ids.isNotEmpty) {
          _newcomers.add(Newcomers(ids: ids, previous: previous, wasIn: wasIn));
        }
      case ActivityChanged(:final activity):
        add('activity: ${activity.title}');
      case MessageReceived(:final message):
        final Incoming? incoming;
        try {
          incoming = Incoming.decode(message.from, message.json);
        } on FormatException {
          add('from ${short(message.from)}: not JSON');
          return;
        }
        if (incoming != null) _messages.add(incoming);
    }
  }

  /// Sends [message] when joined; does nothing otherwise, so every tab also
  /// works alone.
  Future<void> send(
    Map<String, Object?> message, {
    List<String>? to,
    bool reliable = true,
  }) async {
    if (!joined) return;
    await run(() => _shareplay.sendJson(message, to: to, reliable: reliable));
  }

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
    } on GroupActivitiesException catch (e) {
      add('error: $e');
    }
  }

  Future<void> start() async {
    try {
      final r = await _shareplay.startActivity(activity);
      add('start: ${r.preference.name}, activated: ${r.activated}');
    } on GroupActivitiesException catch (e) {
      add('error: $e');
    }
  }

  Future<void> leave() => run(_shareplay.leave);
  Future<void> end() => run(_shareplay.end);
}

String short(String id) => id.length > 8 ? id.substring(0, 8) : id;
