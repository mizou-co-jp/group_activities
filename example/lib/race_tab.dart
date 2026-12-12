import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'protocol.dart';
import 'session.dart';

enum _Phase { idle, waiting, go, done }

/// Tap race: whoever taps first after "TAP!" wins.
///
/// The starter sends a round id and a random wait. Every device waits that
/// long after it receives the round, shows "TAP!", and measures its own
/// reaction time, so no clock sync between devices is needed.
class RaceTab extends StatefulWidget {
  const RaceTab({super.key, required this.session});

  final SharePlaySession session;

  @override
  State<RaceTab> createState() => _RaceTabState();
}

class _RaceTabState extends State<RaceTab> {
  late final StreamSubscription<Incoming> _messages;
  final _random = Random();
  final _watch = Stopwatch();
  Timer? _timer;

  _Phase _phase = _Phase.idle;
  String? _round;

  /// Rounds count up; when two people press Start at once both send the
  /// same number and the smaller id wins, so everyone ends up in one round.
  int _number = 0;

  /// Who was in the session when the round began.
  List<String> _players = const [];

  /// Results that arrived before their round did (messages from different
  /// senders can overtake each other).
  final _early = <String, Map<String, int?>>{};

  /// Participant id to reaction time in ms; `null` is a false start.
  final _results = <String, int?>{};

  SharePlaySession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _messages = _session.messages.listen(_onMessage);
  }

  @override
  void dispose() {
    _messages.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _onMessage(Incoming m) {
    switch (m.type) {
      case Msg.race:
        final id = m.body['id'];
        final number = m.body['n'];
        final delay = m.body['d'];
        if (id is! String || number is! int || delay is! int) return;
        final current = _round;
        final loses =
            current != null &&
            (number < _number ||
                (number == _number && id.compareTo(current) >= 0));
        if (loses) return;
        _begin(id, number, delay);
        _session.add('from ${short(m.from)}: race (${delay}ms)');
      case Msg.raceResult:
        final id = m.body['id'];
        final ms = m.body['ms'];
        if (id is! String || (ms != null && ms is! int)) return;
        if (id != _round) {
          (_early[id] ??= {})[m.from] = ms as int?;
          return;
        }
        setState(() => _results[m.from] = ms as int?);
    }
  }

  void _begin(String round, int number, int delayMs) {
    _timer?.cancel();
    setState(() {
      _round = round;
      _number = number;
      _players = _session.participants;
      _results
        ..clear()
        ..addAll(_early.remove(round) ?? const {});
      _early.clear();
      _phase = _Phase.waiting;
    });
    _timer = Timer(Duration(milliseconds: delayMs), () {
      setState(() => _phase = _Phase.go);
      _watch
        ..reset()
        ..start();
    });
  }

  void _start() {
    final round = '${short(_session.me)}-${_random.nextInt(1 << 32)}';
    final number = _number + 1;
    final delay = 1500 + _random.nextInt(2501);
    _begin(round, number, delay);
    _session.send({'t': Msg.race, 'id': round, 'n': number, 'd': delay});
  }

  void _tap() {
    final int? ms;
    switch (_phase) {
      case _Phase.waiting:
        _timer?.cancel();
        ms = null;
      case _Phase.go:
        _watch.stop();
        ms = _watch.elapsedMilliseconds;
      case _Phase.idle || _Phase.done:
        return;
    }
    setState(() {
      _phase = _Phase.done;
      _results[_session.me] = ms;
    });
    _session.send({'t': Msg.raceResult, 'id': _round, 'ms': ms});
  }

  /// Fastest first, false starts last.
  List<MapEntry<String, int?>> get _ranking =>
      _results.entries.toList()..sort((a, b) {
        final x = a.value, y = b.value;
        if (x == null) return y == null ? 0 : 1;
        if (y == null) return -1;
        return x.compareTo(y);
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = _results[_session.me];
    final (Color color, String label) = switch (_phase) {
      _Phase.idle => (Colors.grey.shade300, 'Press Start'),
      _Phase.waiting => (Colors.red.shade300, 'Wait for it…'),
      _Phase.go => (Colors.green, 'TAP!'),
      _Phase.done =>
        mine == null && _results.containsKey(_session.me)
            ? (Colors.orange.shade300, 'Too early!')
            : (Colors.blue.shade200, '$mine ms'),
    };
    final ranking = _ranking;
    final winner = ranking.isNotEmpty && ranking.first.value != null
        ? ranking.first.key
        : null;
    final pending = _session.joined && _phase != _Phase.idle
        ? _players
              .where(
                (p) =>
                    _session.participants.contains(p) &&
                    !_results.containsKey(p),
              )
              .length
        : 0;
    final busy = _phase == _Phase.waiting || _phase == _Phase.go;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: FilledButton(
            onPressed: busy ? null : _start,
            child: const Text('Start'),
          ),
        ),
        Expanded(
          flex: 3,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Down, not up: the time is when the finger lands.
            onTapDown: (_) => _tap(),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: color,
              alignment: Alignment.center,
              child: Text(label, style: theme.textTheme.displayMedium),
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final (i, e) in ranking.indexed)
                ListTile(
                  dense: true,
                  leading: e.key == winner
                      ? const Icon(Icons.emoji_events, color: Colors.amber)
                      : Text('${i + 1}'),
                  title: Text(
                    e.key == _session.me ? 'You' : short(e.key),
                    style: e.key == winner
                        ? const TextStyle(fontWeight: FontWeight.bold)
                        : null,
                  ),
                  trailing: Text(
                    e.value == null ? 'false start' : '${e.value} ms',
                    style: e.key == winner
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              if (pending > 0)
                ListTile(dense: true, title: Text('Waiting for $pending…')),
            ],
          ),
        ),
      ],
    );
  }
}
