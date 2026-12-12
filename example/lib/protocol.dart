/// The JSON messages the example sends. Every message is an object with a
/// type in `t`; anything else is ignored so old and new versions of the app
/// can share a session.
library;

import 'dart:convert';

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

/// One line on the shared drawing.
///
/// Points are a flat `[x0, y0, x1, y1, ...]` list in thousandths of the
/// canvas width, so screens of different sizes show the same picture.
class Stroke {
  Stroke(this.id, this.owner, [List<int>? points]) : points = points ?? [];

  final String id;

  /// The participant id of whoever drew it; picks the colour.
  final String owner;

  final List<int> points;

  Map<String, Object?> toJson() => {'id': id, 'o': owner, 'p': points};

  /// Returns `null` unless [json] has a string `id`, a string `o` and an
  /// even-length int list `p`.
  static Stroke? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final owner = json['o'];
    final points = intList(json['p']);
    if (id is! String || owner is! String || points == null) return null;
    return Stroke(id, owner, points);
  }
}

/// [value] as an even-length list of ints, or `null`.
List<int>? intList(Object? value) {
  if (value is! List || value.length.isOdd) return null;
  if (value.any((v) => v is! int)) return null;
  return List<int>.of(value.cast<int>());
}

/// Keeps at most [maxPoints] of the flat [points], always keeping the first
/// and the last point.
List<int> thin(List<int> points, int maxPoints) {
  final n = points.length ~/ 2;
  if (n <= maxPoints || maxPoints < 2) return points;
  final out = <int>[];
  for (var k = 0; k < maxPoints; k++) {
    final i = (k * (n - 1) / (maxPoints - 1)).round();
    out
      ..add(points[2 * i])
      ..add(points[2 * i + 1]);
  }
  return out;
}

/// The most points a line keeps when it is sent whole.
const maxPointsPerStroke = 1500;

/// Splits [strokes] into `sync` messages whose JSON stays under [maxBytes].
///
/// SharePlay messages have a size limit, so a late joiner gets the picture
/// in parts. A stroke longer than [maxPointsPerStroke] is thinned first.
List<Map<String, Object?>> syncChunks(
  Iterable<Stroke> strokes, {
  int maxBytes = 48 * 1024,
  int maxPoints = maxPointsPerStroke,
}) {
  final chunks = <Map<String, Object?>>[];
  var current = <Map<String, Object?>>[];
  var size = 0;
  const overhead = 32; // {"t":"sync","strokes":[]}
  for (final s in strokes) {
    final json = Stroke(s.id, s.owner, thin(s.points, maxPoints)).toJson();
    final bytes = jsonEncode(json).length + 1;
    if (current.isNotEmpty && size + bytes + overhead > maxBytes) {
      chunks.add({'t': Msg.sync, 'strokes': current});
      current = [];
      size = 0;
    }
    current.add(json);
    size += bytes;
  }
  if (current.isNotEmpty) chunks.add({'t': Msg.sync, 'strokes': current});
  return chunks;
}
