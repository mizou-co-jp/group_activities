import Foundation

#if os(iOS)
  import Flutter
#else
  import FlutterMacOS
#endif

/// An error with a code the Dart side maps to a typed exception.
struct PluginError: Error {
  let code: String
  let message: String
  var details: [String: Any]? = nil

  var flutterError: FlutterError {
    FlutterError(code: code, message: message, details: details)
  }

  static func noSession() -> PluginError {
    PluginError(code: "noSession", message: "There is no SharePlay session.")
  }

  static func notJoined(_ state: String) -> PluginError {
    PluginError(
      code: "notJoined", message: "The session is \(state). Call join() first.",
      details: ["state": state])
  }

  static func unknownParticipant(_ id: String) -> PluginError {
    PluginError(
      code: "unknownParticipant", message: "Participant \(id) is not in the session.",
      details: ["participant": id])
  }

  static func badArguments(_ message: String) -> PluginError {
    PluginError(code: "badArguments", message: message)
  }

  /// Converts any error into a `PluginError` with [code], keeping the
  /// NSError domain and code so Dart can tell native failures apart.
  static func wrap(_ error: Error, code: String = "failed") -> PluginError {
    if let e = error as? PluginError { return e }
    let ns = error as NSError
    return PluginError(
      code: code, message: ns.localizedDescription,
      details: ["domain": ns.domain, "code": ns.code])
  }
}

/// `{domain, code, message}` for errors that travel inside events.
func errorMap(_ error: Error) -> [String: Any] {
  let ns = error as NSError
  return ["domain": ns.domain, "code": ns.code, "message": ns.localizedDescription]
}

extension Dictionary where Key == String, Value == Any {
  func string(_ key: String) throws -> String {
    guard let v = self[key] as? String else {
      throw PluginError.badArguments("Missing string argument '\(key)'.")
    }
    return v
  }

  func optionalString(_ key: String) -> String? { self[key] as? String }

  func bool(_ key: String, default value: Bool) -> Bool { self[key] as? Bool ?? value }

  func map(_ key: String) throws -> [String: Any] {
    guard let v = self[key] as? [String: Any] else {
      throw PluginError.badArguments("Missing map argument '\(key)'.")
    }
    return v
  }

  func bytes(_ key: String) throws -> Data {
    guard let v = self[key] as? FlutterStandardTypedData else {
      throw PluginError.badArguments("Missing bytes argument '\(key)'.")
    }
    return v.data
  }
}
