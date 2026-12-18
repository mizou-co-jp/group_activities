# group_activities

[![CI](https://github.com/mizou-co-jp/group_activities/actions/workflows/ci.yml/badge.svg)](https://github.com/mizou-co-jp/group_activities/actions/workflows/ci.yml)

Use Apple's SharePlay (GroupActivities) from Flutter: start a shared activity
for the people in a FaceTime call and keep app state in sync between their
devices with a few lines of Dart. iOS 26+ and macOS 26+.

What you can build with it:

- Watch or listen together: start a `watchTogether` or `listenTogether`
  activity and sync the play position yourself as small messages.
- Play together: shared game or race state sent to everyone (the example app
  has a tap race).
- Create together: a shared counter or whiteboard (the example app has both).

## How it works

```
A (starts)                          B (in the same FaceTime call)
  |  startActivity(...)  ---------->  system offers SharePlay
  |                                   B accepts
  |<-- SessionReceived (A and B) -->|
  |  join()                           join()
  |<---- sendJson / MessageReceived (both ways) ---->|
  |  end() / leave()                 SessionStateChanged(invalidated)
```

1. Subscribe to `events` early, on every device.
2. A calls `startActivity` while a FaceTime call is active.
3. The system asks the other participants; each one who accepts gets a
   `SessionReceived` event (A gets one too).
4. Every device calls `join()`, then sends state with `sendJson` or `send` and
   receives it as `MessageReceived`.
5. `end()` closes the session for everyone, `leave()` only for this device.

## Platform support

| | iOS | macOS |
|---|---|---|
| Minimum version | 26.0 | 26.0 |
| Build systems | Swift Package Manager, CocoaPods | Swift Package Manager, CocoaPods |
| Entitlement `com.apple.developer.group-session` | required | required |
| Real device, signed with a team | required | required |
| FaceTime call (or a Messages conversation where SharePlay is offered) | required | required |

Android, web, Windows and Linux are not supported. The Simulator cannot test
SharePlay end to end.

## Quick start

1. Add the package and set the deployment target to iOS 26.0 / macOS 26.0:

   ```sh
   flutter pub add group_activities
   ```

2. In Xcode, add the **Group Activities** capability (Signing &
   Capabilities). It writes `com.apple.developer.group-session` = `true` to
   the entitlements file. Set a team: ad-hoc signing fails.
3. Add `NSSupportsGroupActivities` = `true` to `Info.plist`.
4. Paste this (it needs a FaceTime call between two real devices to do
   anything):

```dart
import 'package:flutter/material.dart';
import 'package:group_activities/group_activities.dart';

void main() => runApp(const MaterialApp(home: Counter()));

class Counter extends StatefulWidget {
  const Counter({super.key});
  @override
  State<Counter> createState() => _CounterState();
}

class _CounterState extends State<Counter> {
  static const shareplay = GroupActivities();
  int count = 0;

  @override
  void initState() {
    super.initState();
    shareplay.events.listen((event) async {
      switch (event) {
        case SessionReceived():
          await shareplay.join();
        case MessageReceived(:final message):
          setState(() => count = (message.json as Map)['count'] as int);
        default:
      }
    });
  }

  Future<void> _tap() async {
    setState(() => count++);
    try {
      await shareplay.sendJson({'count': count});
    } on GroupActivitiesException {
      // not in a session yet
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Text('$count')),
        floatingActionButton: Row(mainAxisSize: MainAxisSize.min, children: [
          FloatingActionButton(
            onPressed: () => shareplay.startActivity(
                const GroupActivity(id: 'counter', title: 'Counter')),
            child: const Icon(Icons.group),
          ),
          const SizedBox(width: 12),
          FloatingActionButton(onPressed: _tap, child: const Icon(Icons.add)),
        ]),
      );
}
```

Start a FaceTime call, tap the group button on one device, accept on the
other, then tap `+`: the number follows on both.

## Setup details

For each Apple platform you ship (iOS 26.0 / macOS 26.0 deployment target):

1. Add the **Group Activities** capability (Xcode, Signing & Capabilities).
   It writes this to the entitlements file:

   ```xml
   <key>com.apple.developer.group-session</key>
   <true/>
   ```

   The entitlement needs a development certificate and a provisioning profile,
   so set a team; ad-hoc signing ("Sign to Run Locally") fails.

2. Add to `Info.plist`:

   ```xml
   <key>NSSupportsGroupActivities</key>
   <true/>
   ```

### Activity identifier

The plugin registers one activity type. Its identifier is
`<bundle identifier>.group-activity` unless you set it in `Info.plist`:

```xml
<key>GroupActivityIdentifier</key>
<string>com.example.myapp.board</string>
```

Every build that should join the same session (iPhone, iPad, Mac) must use the
same identifier. Apple recommends shipping the apps under **one bundle
identifier (Universal Purchase)** for SharePlay across platforms.

## Usage

```dart
import 'package:group_activities/group_activities.dart';

const shareplay = GroupActivities();
```

### Listen first

Subscribe early, for example in the root widget's `initState`. A session that
launched the app is delivered here, on every device including the one that
started it.

```dart
shareplay.events.listen((event) async {
  switch (event) {
    case EligibilityChanged(:final eligible):
      // true while a FaceTime call can start SharePlay
    case SessionReceived(:final session):
      await shareplay.join();
    case ParticipantsChanged(:final participants):
      // participant ids (UUID strings)
    case MessageReceived(:final message):
      final state = message.json;
    case SessionStateChanged(:final state, :final reason):
      if (state == GroupSessionState.invalidated) {
        // the session is over; reason?.message says why
      }
    case ActivityChanged():
      break;
  }
});
```

### Start an activity

```dart
final result = await shareplay.startActivity(
  const GroupActivity(
    id: 'board-1',
    title: 'Whiteboard',
    type: GroupActivityType.createTogether,
    context: {'boardId': 1},
  ),
);
// result.preference: activationPreferred, activationDisabled, cancelled,
// or skipped (prepare: false). result.activated: whether it started.
```

`context` is any JSON value; the others receive it in
`session.activity.context`.

### Send state

```dart
await shareplay.sendJson({'count': 3});
await shareplay.send(bytes, to: [participantId], reliable: false);
```

Sending needs a joined session. Bring newcomers up to date on
`ParticipantsChanged`: the messenger does not replay past messages.

- You do not receive your own messages. Update your local state when you send.
- One message has a size cap that Apple does not document. Keep messages
  small (the example app stays under 48 KB) and split large state into parts.

### Leave or end

```dart
await shareplay.leave(); // only this device
await shareplay.end();   // everyone
```

### Errors

| Exception | When |
|---|---|
| `NoSessionException` | No current session |
| `NotJoinedException` | Sending before `join` (`state`) |
| `UnknownParticipantException` | `to` has an id that is not in the session |
| `ActivationFailedException` | `activate()` failed (`nativeDomain`, `nativeCode`) |
| `SendFailedException` | The messenger failed (`nativeDomain`, `nativeCode`) |
| `InvalidArgumentsException` | Bad arguments |
| `GroupActivitiesFailedException` | Any other native error |

## Notes

- SharePlay needs a FaceTime call (or a Messages conversation where SharePlay
  is offered) and real devices. The Simulator cannot test it end to end.
- One session at a time: a new session replaces the previous one.

## License

MIT
