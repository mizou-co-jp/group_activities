
import 'group_activities_platform_interface.dart';

class GroupActivities {
  Future<String?> getPlatformVersion() {
    return GroupActivitiesPlatform.instance.getPlatformVersion();
  }
}
