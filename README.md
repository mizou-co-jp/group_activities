# group_activities

[![CI](https://github.com/mizou-co-jp/group_activities/actions/workflows/ci.yml/badge.svg)](https://github.com/mizou-co-jp/group_activities/actions/workflows/ci.yml)

SharePlay for Flutter using Apple's **GroupActivities** framework
(iOS 26+ and macOS 26+).

- Start an activity for the people in a FaceTime call
- Join, leave or end the session
- Participant list and its changes
- Sync state with `GroupSessionMessenger` (bytes or JSON, reliable or
  unreliable, to everyone or to selected participants)
- Session end notification with the reason
- Typed exceptions (`sealed class GroupActivitiesException`)

| Platform | Support |
|---|---|
| iOS 26.0+ | ✅ (Swift Package Manager and CocoaPods) |
| macOS 26.0+ | ✅ (Swift Package Manager and CocoaPods) |
| Android, web, Windows, Linux | ❌ |

## Installation

```sh
flutter pub add group_activities
```

Set the deployment targets to iOS 26.0 / macOS 26.0. Then, for each Apple
platform you ship:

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
