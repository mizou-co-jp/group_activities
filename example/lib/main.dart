import 'dart:async';

import 'package:flutter/material.dart';
import 'package:group_activities/group_activities.dart';

void main() => runApp(const MaterialApp(home: CounterPage()));

/// A shared counter: start SharePlay in a FaceTime call, then every tap on
/// any device updates the number everywhere.
class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  static const _shareplay = GroupActivities();
  static const _activity = GroupActivity(
    id: 'counter',
    title: 'Shared counter',
    subtitle: 'group_activities example',
    type: GroupActivityType.playTogether,
  );

  StreamSubscription<GroupActivitiesEvent>? _sub;
  final _log = <String>[];
  String _identifier = '';
  bool _eligible = false;
  GroupSessionInfo? _session;
  GroupSessionState? _state;
  List<String> _participants = const [];
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _sub = _shareplay.events.listen(_onEvent);
    _shareplay.activityIdentifier().then((id) {
      if (mounted) setState(() => _identifier = id);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _add(String line) => setState(() {
    _log.insert(0, line);
    if (_log.length > 30) _log.removeLast();
  });

  Future<void> _onEvent(GroupActivitiesEvent event) async {
    switch (event) {
      case EligibilityChanged(:final eligible):
        setState(() => _eligible = eligible);
        _add('eligible: $eligible');
      case SessionReceived(:final session):
        setState(() {
          _session = session;
          _state = session.state;
          _participants = session.participants;
        });
        _add('session ${_short(session.id)} (${session.activity.title})');
        await _run(_shareplay.join);
      case SessionStateChanged(:final state, :final reason):
        setState(() => _state = state);
        _add('state: ${state.name}${reason == null ? '' : ' ($reason)'}');
        if (state == GroupSessionState.invalidated) {
          setState(() {
            _session = null;
            _participants = const [];
          });
        }
      case ParticipantsChanged(:final participants):
        final me = _session?.localParticipant;
        // Only a device that was already in the session knows the count.
        // The newcomer itself must not send, or its 0 would reset everyone.
        final wasIn = me != null && _participants.contains(me);
        final newcomers = [
          for (final p in participants)
            if (p != me && !_participants.contains(p)) p,
        ];
        setState(() => _participants = participants);
        _add('participants: ${participants.length}');
        if (wasIn && newcomers.isNotEmpty) {
          await _run(() => _shareplay.sendJson(_payload, to: newcomers));
        }
      case ActivityChanged(:final activity):
        _add('activity: ${activity.title}');
      case MessageReceived(:final message):
        final value = (message.json as Map)['count'] as int;
        setState(() => _count = value);
        _add('from ${_short(message.from)}: $value');
    }
  }

  Map<String, Object?> get _payload => {'count': _count};

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on GroupActivitiesException catch (e) {
      _add('error: $e');
    }
  }

  Future<void> _start() async {
    try {
      final r = await _shareplay.startActivity(_activity);
      _add('start: ${r.preference.name}, activated: ${r.activated}');
    } on GroupActivitiesException catch (e) {
      _add('error: $e');
    }
  }

  Future<void> _increment() async {
    setState(() => _count++);
    if (_state == GroupSessionState.joined) {
      await _run(() => _shareplay.sendJson(_payload));
    }
  }

  static String _short(String id) => id.length > 8 ? id.substring(0, 8) : id;

  @override
  Widget build(BuildContext context) {
    final inSession = _session != null;
    return Scaffold(
      appBar: AppBar(title: const Text('SharePlay counter')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Activity identifier: $_identifier'),
          Text('In a FaceTime call: $_eligible'),
          Text('Session: ${_state?.name ?? 'none'}'),
          Text('Participants: ${_participants.length}'),
          const SizedBox(height: 16),
          Center(
            child: Text(
              '$_count',
              style: Theme.of(context).textTheme.displayLarge,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: inSession ? null : _start,
                child: const Text('Start SharePlay'),
              ),
              FilledButton.tonal(
                onPressed: _increment,
                child: const Text('+1'),
              ),
              OutlinedButton(
                onPressed: inSession ? () => _run(_shareplay.leave) : null,
                child: const Text('Leave'),
              ),
              OutlinedButton(
                onPressed: inSession ? () => _run(_shareplay.end) : null,
                child: const Text('End for everyone'),
              ),
            ],
          ),
          const Divider(height: 32),
          for (final line in _log) Text(line),
        ],
      ),
    );
  }
}
