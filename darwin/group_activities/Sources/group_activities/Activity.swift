import Foundation
import GroupActivities

/// The single `GroupActivity` type this plugin registers.
///
/// Dart describes the activity with plain values (`id`, `title`, ...); they
/// travel to the other devices inside this struct. Apps that need several
/// kinds of activity tell them apart by `id`.
struct FlutterGroupActivity: GroupActivity {
  /// App-defined name of the activity, e.g. `"whiteboard"`.
  var id: String
  var title: String
  var subtitle: String?
  /// `GroupActivityMetadata.ActivityType` as a Dart enum name.
  var type: String
  /// Free-form JSON string chosen by the app.
  var context: String?
  var fallbackURL: String?

  /// Identifies the activity across devices. Both sides must agree on it.
  ///
  /// Read from the `GroupActivityIdentifier` key in Info.plist; defaults to
  /// `<bundle identifier>.group-activity`.
  static var activityIdentifier: String {
    if let id = Bundle.main.object(forInfoDictionaryKey: "GroupActivityIdentifier") as? String,
      !id.isEmpty
    {
      return id
    }
    return "\(Bundle.main.bundleIdentifier ?? "app").group-activity"
  }

  var metadata: GroupActivityMetadata {
    var m = GroupActivityMetadata()
    m.title = title
    m.subtitle = subtitle
    m.type = Self.metadataType(type)
    if let url = fallbackURL { m.fallbackURL = URL(string: url) }
    return m
  }

  init(_ args: [String: Any]) throws {
    id = try args.string("id")
    title = try args.string("title")
    subtitle = args.optionalString("subtitle")
    type = args.optionalString("type") ?? "generic"
    context = args.optionalString("context")
    fallbackURL = args.optionalString("fallbackUrl")
  }

  var dartMap: [String: Any] {
    [
      "id": id, "title": title, "subtitle": subtitle ?? NSNull(), "type": type,
      "context": context ?? NSNull(), "fallbackUrl": fallbackURL ?? NSNull(),
    ]
  }

  static func metadataType(_ name: String) -> GroupActivityMetadata.ActivityType {
    switch name {
    case "listenTogether": return .listenTogether
    case "watchTogether": return .watchTogether
    #if compiler(>=6.4)
    // Only in the Xcode 27 SDKs; older Xcode falls back to .generic.
    case "playTogether": return .playTogether
    #endif
    case "workoutTogether": return .workoutTogether
    case "shopTogether": return .shopTogether
    case "readTogether": return .readTogether
    case "exploreTogether": return .exploreTogether
    case "learnTogether": return .learnTogether
    case "createTogether": return .createTogether
    default: return .generic
    }
  }
}

extension GroupActivityActivationResult {
  var dartName: String {
    switch self {
    case .activationPreferred: return "activationPreferred"
    case .activationDisabled: return "activationDisabled"
    case .cancelled: return "cancelled"
    @unknown default: return "cancelled"
    }
  }
}
