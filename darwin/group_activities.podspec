#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint group_activities.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'group_activities'
  s.version          = '0.1.0'
  s.summary          = 'Flutter bindings for Apple GroupActivities (SharePlay).'
  s.description      = <<-DESC
Flutter bindings for Apple GroupActivities (SharePlay) on iOS and macOS.
                       DESC
  s.homepage         = 'https://github.com/mizou-co-jp/group_activities'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'mizou' => 'https://github.com/mizou-co-jp' }
  s.source           = { :path => '.' }
  s.source_files = 'group_activities/Sources/group_activities/**/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '26.0'
  s.osx.deployment_target = '26.0'
  s.frameworks = 'GroupActivities'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'

  s.resource_bundles = {'group_activities_privacy' => ['group_activities/Sources/group_activities/PrivacyInfo.xcprivacy']}
end
