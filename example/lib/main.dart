import 'dart:async';

import 'package:flutter/material.dart';

import 'counter_tab.dart';
import 'draw_tab.dart';
import 'protocol.dart';
import 'race_tab.dart';
import 'session.dart';

void main() => runApp(const MaterialApp(home: HomePage()));

/// Start SharePlay in a FaceTime call, then play in any tab together.
///
/// The session controls (start, leave, end) live in the app bar so every
/// tab can use them. [SharePlaySession] is the only listener of the plugin's
/// events and passes messages on to the tabs.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _session = SharePlaySession();
  late final StreamSubscription<Incoming> _races;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // A race started elsewhere: bring everyone to the race tab.
    _races = _session.messages.listen((m) {
      if (m.type == Msg.race) setState(() => _tab = 2);
    });
  }

  @override
  void dispose() {
    _races.cancel();
    _session.dispose();
    super.dispose();
  }

  void _showLog() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: _session,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Activity identifier: ${_session.identifier}'),
            Text('Session: ${_session.state?.name ?? 'none'}'),
            Text('Me: ${short(_session.me)}'),
            const Divider(),
            for (final line in _session.log) Text(line),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final s = _session;
        return Scaffold(
          appBar: AppBar(
            title: const Text('SharePlay playground'),
            actions: [
              if (!s.inSession)
                TextButton(onPressed: s.start, child: const Text('Start'))
              else ...[
                TextButton(onPressed: s.leave, child: const Text('Leave')),
                TextButton(onPressed: s.end, child: const Text('End')),
              ],
              IconButton(
                tooltip: 'Log',
                onPressed: _showLog,
                icon: const Icon(Icons.list_alt),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  s.inSession
                      ? '${s.state?.name} · ${s.participants.length} '
                            'participant${s.participants.length == 1 ? '' : 's'}'
                      : s.eligible
                      ? 'In a FaceTime call · tap Start'
                      : 'Not in a FaceTime call',
                ),
              ),
            ),
          ),
          // IndexedStack keeps every tab alive so none misses a message.
          body: IndexedStack(
            index: _tab,
            children: [
              CounterTab(session: s),
              DrawTab(session: s),
              RaceTab(session: s),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.add), label: 'Counter'),
              NavigationDestination(icon: Icon(Icons.brush), label: 'Draw'),
              NavigationDestination(icon: Icon(Icons.timer), label: 'Tap race'),
            ],
          ),
        );
      },
    );
  }
}
