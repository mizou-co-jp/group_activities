import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'group_activities_platform_interface.dart';
import 'src/exceptions.dart';
import 'src/models.dart';

/// An implementation of [GroupActivitiesPlatform] that uses a method channel
/// for calls and a single event channel for session events.
class MethodChannelGroupActivities extends GroupActivitiesPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('jp.co.mizou/group_activities');

  /// The event channel that carries session events.
  @visibleForTesting
  final eventChannel = const EventChannel(
    'jp.co.mizou/group_activities/events',
  );

  Stream<GroupActivitiesEvent>? _events;

  @override
  Stream<GroupActivitiesEvent> get events => _events ??= eventChannel
      .receiveBroadcastStream()
      .map((e) => GroupActivitiesEvent.fromMap(e as Map<Object?, Object?>))
      .where((e) => e != null)
      .cast<GroupActivitiesEvent>()
      .asBroadcastStream();

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await methodChannel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw GroupActivitiesException.fromPlatformException(e);
    }
  }

  @override
  Future<bool> isEligible() async => (await _invoke<bool>('isEligible'))!;

  @override
  Future<String> activityIdentifier() async =>
      (await _invoke<String>('activityIdentifier'))!;

  @override
  Future<StartActivityResult> startActivity(
    GroupActivity activity, {
    required bool prepare,
  }) async {
    final map = await _invoke<Map<Object?, Object?>>('startActivity', {
      'activity': activity.toMap(),
      'prepare': prepare,
    });
    return StartActivityResult.fromMap(map!);
  }

  @override
  Future<GroupSessionInfo?> currentSession() async {
    final map = await _invoke<Map<Object?, Object?>>('currentSession');
    return map == null ? null : GroupSessionInfo.fromMap(map);
  }

  @override
  Future<void> join() => _invoke<void>('join');

  @override
  Future<void> leave() => _invoke<void>('leave');

  @override
  Future<void> end() => _invoke<void>('end');

  @override
  Future<void> send(
    Uint8List data, {
    List<String>? to,
    required bool reliable,
  }) => _invoke<void>('send', {'data': data, 'to': to, 'reliable': reliable});
}
