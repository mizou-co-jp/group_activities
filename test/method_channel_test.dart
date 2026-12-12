import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_activities/group_activities.dart';
import 'package:group_activities/group_activities_method_channel.dart';
import 'package:group_activities/group_activities_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelGroupActivities();
  GroupActivitiesPlatform.instance = platform;
  const api = GroupActivities();
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void handle(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  // Native events are delivered straight to the channel: the plugin keeps a
  // single subscription for its lifetime.
  Future<void> emit(Map<String, Object?> event) async {
    await messenger.handlePlatformMessage(
      platform.eventChannel.name,
      const StandardMethodCodec().encodeSuccessEnvelope(event),
      (_) {},
    );
  }

  const a = '00000000-0000-0000-0000-00000000000A';
  const b = '00000000-0000-0000-0000-00000000000B';
  const activity = GroupActivity(
    id: 'board',
    title: 'Whiteboard',
    type: GroupActivityType.createTogether,
    context: {'level': 3},
  );
  final sessionMap = <String, Object?>{
    'id': 'S1',
    'state': 'waiting',
    'localParticipant': a,
    'participants': <String>[],
    'activity': activity.toMap(),
    'isLocallyInitiated': true,
  };

  setUp(() {
    calls.clear();
    messenger.setMockStreamHandler(
      platform.eventChannel,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(platform.methodChannel, null),
  );

  test('startActivity sends the activity and reads the result', () async {
    handle((_) async => {'result': 'activationPreferred', 'activated': true});

    final r = await api.startActivity(activity);

    expect(r.preference, ActivationPreference.activationPreferred);
    expect(r.activated, isTrue);
    expect(calls.single.method, 'startActivity');
    final args = calls.single.arguments as Map;
    expect(args['prepare'], isTrue);
    expect(args['activity'], {
      'id': 'board',
      'title': 'Whiteboard',
      'subtitle': null,
      'type': 'createTogether',
      'context': '{"level":3}',
      'fallbackUrl': null,
    });
  });

  test('currentSession decodes the snapshot, null when none', () async {
    handle((_) async => sessionMap);
    final s = (await api.currentSession())!;
    expect(s.state, GroupSessionState.waiting);
    expect(s.activity.id, 'board');
    expect(s.activity.type, GroupActivityType.createTogether);
    expect(s.activity.context, {'level': 3});

    handle((_) async => null);
    expect(await api.currentSession(), isNull);
  });

  test('send and sendJson pass bytes, recipients and delivery mode', () async {
    handle((_) async => null);

    await api.send(Uint8List.fromList([1, 2]), to: [b], reliable: false);
    await api.sendJson({'x': 1});

    expect(calls[0].arguments, {
      'data': Uint8List.fromList([1, 2]),
      'to': [b],
      'reliable': false,
    });
    expect(calls[1].arguments['data'], Uint8List.fromList('{"x":1}'.codeUnits));
    expect(calls[1].arguments['to'], isNull);
    expect(calls[1].arguments['reliable'], isTrue);
  });

  test('native errors become typed exceptions', () async {
    handle(
      (call) async => throw PlatformException(
        code: call.method == 'join' ? 'noSession' : 'notJoined',
        message: 'm',
        details: {'state': 'waiting'},
      ),
    );

    await expectLater(api.join(), throwsA(isA<NoSessionException>()));
    await expectLater(
      api.sendJson(1),
      throwsA(
        isA<NotJoinedException>().having((e) => e.state, 'state', 'waiting'),
      ),
    );

    handle(
      (_) async => throw PlatformException(
        code: 'activationFailed',
        message: 'no entitlement',
        details: {'domain': 'com.apple.GroupActivities', 'code': 2},
      ),
    );
    await expectLater(
      api.startActivity(activity),
      throwsA(
        isA<ActivationFailedException>()
            .having((e) => e.nativeCode, 'nativeCode', 2)
            .having(
              (e) => e.nativeDomain,
              'domain',
              'com.apple.GroupActivities',
            ),
      ),
    );
  });

  // The usual flow seen from Dart: a session arrives, the app joins,
  // participants come and go, a message arrives, the session ends.
  test('events: session, join, participants, message, invalidated', () async {
    handle((_) async => null);
    final events = <GroupActivitiesEvent>[];
    final sub = api.events.listen(events.add);
    await pumpEventQueue();

    await emit({'event': 'eligibility', 'eligible': true});
    await emit({'event': 'session', 'session': sessionMap});
    await api.join();
    await emit({'event': 'state', 'sessionId': 'S1', 'state': 'joined'});
    await emit({
      'event': 'participants',
      'sessionId': 'S1',
      'participants': [a, b],
    });
    await emit({
      'event': 'message',
      'sessionId': 'S1',
      'from': b,
      'data': Uint8List.fromList('{"x":1}'.codeUnits),
      'reliable': true,
    });
    await emit({
      'event': 'state',
      'sessionId': 'S1',
      'state': 'invalidated',
      'reason': {'domain': 'GroupSession', 'code': 1, 'message': 'ended'},
    });
    await emit({'event': 'future-event'});
    await pumpEventQueue();
    await sub.cancel();

    expect(calls.single.method, 'join');
    expect(events, hasLength(6));
    expect((events[0] as EligibilityChanged).eligible, isTrue);
    expect((events[1] as SessionReceived).session.id, 'S1');
    expect((events[2] as SessionStateChanged).state, GroupSessionState.joined);
    expect((events[3] as ParticipantsChanged).participants, [a, b]);
    final message = (events[4] as MessageReceived).message;
    expect(message.from, b);
    expect(message.json, {'x': 1});
    final end = events[5] as SessionStateChanged;
    expect(end.state, GroupSessionState.invalidated);
    expect(end.reason?.message, 'ended');
  });
}
