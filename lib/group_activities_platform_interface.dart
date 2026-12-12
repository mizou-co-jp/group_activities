import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'group_activities_method_channel.dart';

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

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
