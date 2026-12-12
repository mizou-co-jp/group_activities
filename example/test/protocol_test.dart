import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:group_activities_example/protocol.dart';

void main() {
  test('decode keeps known types and drops the rest', () {
    expect(Incoming.decode('a', {'t': 'counter', 'count': 3})?.type, 'counter');
    expect(Incoming.decode('a', {'t': 'nope'}), isNull);
    expect(Incoming.decode('a', [1, 2]), isNull);
    expect(Incoming.decode('a', {'count': 3}), isNull);
  });

  test('sync chunks stay under the limit and round-trip every stroke', () {
    final strokes = [
      for (var i = 0; i < 40; i++)
        Stroke('s$i', 'owner', [for (var k = 0; k < 4000; k++) k % 1000]),
    ];
    final chunks = syncChunks(
      strokes,
      maxBytes: 20000,
      maxPointsPerStroke: 500,
    );
    expect(chunks.length, greaterThan(1));
    final back = <Stroke>[];
    for (final c in chunks) {
      expect(utf8.encode(jsonEncode(c)).length, lessThanOrEqualTo(20000));
      final decoded = Incoming.decode('x', jsonDecode(jsonEncode(c)))!;
      expect(decoded.type, Msg.sync);
      back.addAll(
        (decoded.body['strokes'] as List).map(Stroke.fromJson).nonNulls,
      );
    }
    expect(back.map((s) => s.id), [for (var i = 0; i < 40; i++) 's$i']);
    // Thinned to 500 points, first and last kept.
    expect(back.first.points.length, 1000);
    expect(back.first.points.take(2), [0, 1]);
    expect(back.first.points.skip(998), [998, 999]);
  });
}
