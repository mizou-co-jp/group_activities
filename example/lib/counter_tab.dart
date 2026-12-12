import 'dart:async';

import 'package:flutter/material.dart';

import 'protocol.dart';
import 'session.dart';

/// A shared counter: every tap on any device updates the number everywhere.
class CounterTab extends StatefulWidget {
  const CounterTab({super.key, required this.session});

  final SharePlaySession session;

  @override
  State<CounterTab> createState() => _CounterTabState();
}

class _CounterTabState extends State<CounterTab> {
  late final StreamSubscription<Incoming> _messages;
  late final StreamSubscription<Newcomers> _newcomers;
  int _count = 0;

  SharePlaySession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _messages = _session.messages.listen(_onMessage);
    _newcomers = _session.newcomers.listen(_onNewcomers);
  }

  @override
  void dispose() {
    _messages.cancel();
    _newcomers.cancel();
    super.dispose();
  }

  Map<String, Object?> get _payload => {'t': Msg.counter, 'count': _count};

  void _onMessage(Incoming m) {
    if (m.type != Msg.counter) return;
    final value = m.body['count'];
    if (value is! int) return;
    setState(() => _count = value);
    _session.add('from ${short(m.from)}: count $value');
  }

  void _onNewcomers(Newcomers n) {
    // Only a device that was already in the session knows the count.
    // The newcomer itself must not send, or its 0 would reset everyone.
    if (n.wasIn) _session.send(_payload, to: n.ids);
  }

  void _increment() {
    setState(() => _count++);
    _session.send(_payload);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$_count', style: Theme.of(context).textTheme.displayLarge),
          const SizedBox(height: 24),
          FilledButton.tonal(onPressed: _increment, child: const Text('+1')),
        ],
      ),
    );
  }
}
