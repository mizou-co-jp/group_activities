import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'group_activities_platform_interface.dart';

/// An implementation of [GroupActivitiesPlatform] that uses method channels.
class MethodChannelGroupActivities extends GroupActivitiesPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('group_activities');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
