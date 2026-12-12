import 'dart:typed_data';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'group_activities_method_channel.dart';
import 'src/models.dart';

/// The interface that platform implementations of `group_activities` extend.
///
/// Apps should use `GroupActivities` instead. This class is public so tests
/// can replace [instance] with a fake.
abstract class GroupActivitiesPlatform extends PlatformInterface {
  /// Constructs a GroupActivitiesPlatform.
  GroupActivitiesPlatform() : super(token: _token);

  static final Object _token = Object();

  static GroupActivitiesPlatform _instance = MethodChannelGroupActivities();

  /// The default instance of [GroupActivitiesPlatform] to use.
  ///
  /// Defaults to [MethodChannelGroupActivities].
  static GroupActivitiesPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [GroupActivitiesPlatform] when
  /// they register themselves.
  static set instance(GroupActivitiesPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// See `GroupActivities.events`.
  Stream<GroupActivitiesEvent> get events =>
      throw UnimplementedError('events has not been implemented.');

  /// See `GroupActivities.isEligible`.
  Future<bool> isEligible() =>
      throw UnimplementedError('isEligible() has not been implemented.');

  /// See `GroupActivities.activityIdentifier`.
  Future<String> activityIdentifier() => throw UnimplementedError(
    'activityIdentifier() has not been implemented.',
  );

  /// See `GroupActivities.startActivity`.
  Future<StartActivityResult> startActivity(
    GroupActivity activity, {
    required bool prepare,
  }) => throw UnimplementedError('startActivity() has not been implemented.');

  /// See `GroupActivities.currentSession`.
  Future<GroupSessionInfo?> currentSession() =>
      throw UnimplementedError('currentSession() has not been implemented.');

  /// See `GroupActivities.join`.
  Future<void> join() =>
      throw UnimplementedError('join() has not been implemented.');

  /// See `GroupActivities.leave`.
  Future<void> leave() =>
      throw UnimplementedError('leave() has not been implemented.');

  /// See `GroupActivities.end`.
  Future<void> end() =>
      throw UnimplementedError('end() has not been implemented.');

  /// See `GroupActivities.send`.
  Future<void> send(
    Uint8List data, {
    List<String>? to,
    required bool reliable,
  }) => throw UnimplementedError('send() has not been implemented.');
}
