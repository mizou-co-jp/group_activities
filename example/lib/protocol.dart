/// The JSON messages the example sends. Every message is an object with a
/// type in `t`; anything else is ignored so old and new versions of the app
/// can share a session.
library;

/// Message types.
abstract final class Msg {
  static const counter = 'counter';
  static const stroke = 'stroke';
  static const strokeEnd = 'strokeEnd';
  static const clear = 'clear';
  static const sync = 'sync';
  static const race = 'race';
  static const raceResult = 'raceResult';

  static const all = {
    counter,
    stroke,
    strokeEnd,
    clear,
    sync,
    race,
    raceResult,
  };
}

/// A message from another participant.
class Incoming {
  const Incoming(this.from, this.type, this.body);

  /// The sender's participant id.
  final String from;

  /// One of [Msg.all].
  final String type;

  /// The whole JSON object, `t` included.
  final Map<String, Object?> body;

  /// Returns `null` for anything that is not an object with a known `t`.
  static Incoming? decode(String from, Object? json) {
    if (json is! Map) return null;
    final type = json['t'];
    if (type is! String || !Msg.all.contains(type)) return null;
    return Incoming(from, type, json.cast<String, Object?>());
  }
}
