import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'protocol.dart';
import 'session.dart';

/// Everyone draws on one sheet.
///
/// While a finger moves, a few points at a time go out on the unreliable
/// (fast) channel. When it lifts, the whole line goes out on the reliable
/// one and replaces whatever arrived, so dropped points are filled in.
class DrawTab extends StatefulWidget {
  const DrawTab({super.key, required this.session});

  final SharePlaySession session;

  @override
  State<DrawTab> createState() => _DrawTabState();
}

class _DrawTabState extends State<DrawTab> {
  static const _palette = [
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
    Colors.pink,
    Colors.brown,
  ];

  /// Points per unreliable message.
  static const _batch = 4;

  late final StreamSubscription<Incoming> _messages;
  late final StreamSubscription<Newcomers> _newcomers;
  final _random = Random();

  /// In drawing order. Re-inserting an id keeps its place.
  final _strokes = <String, Stroke>{};
  Stroke? _current;
  int _sent = 0;
  int _revision = 0;
  double _width = 1;

  SharePlaySession get _session => widget.session;

  static Color colorFor(String participant) {
    var h = 0;
    for (final c in participant.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return _palette[h % _palette.length];
  }

  @override
  void initState() {
    super.initState();
    _messages = _session.messages.listen(_onMessage);
    _newcomers = _session.newcomers.listen(_onNewcomers);
    _session.addListener(_onSession);
  }

  /// A new or ended session starts from a blank sheet, so lines drawn alone
  /// (owned by 'local') never mix with shared ones.
  String? _sessionId;
  void _onSession() {
    final id = _session.session?.id;
    if (id == _sessionId) return;
    _sessionId = id;
    _current = null;
    _strokes.clear();
    _changed();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    _messages.cancel();
    _newcomers.cancel();
    super.dispose();
  }

  void _changed() => setState(() => _revision++);

  void _onMessage(Incoming m) {
    switch (m.type) {
      case Msg.stroke:
        final id = m.body['id'];
        final owner = m.body['o'];
        final offset = m.body['i'];
        final points = intList(m.body['p']);
        if (id is! String || owner is! String) return;
        if (offset is! int || points == null) return;
        final s = _strokes.putIfAbsent(id, () => Stroke(id, owner));
        // Skip what already arrived (or came with strokeEnd). A gap from a
        // dropped message is bridged until strokeEnd fills it in.
        final skip = s.points.length - offset;
        if (skip < 0) {
          s.points.addAll(points);
        } else if (skip < points.length) {
          s.points.addAll(points.sublist(skip));
        }
        _changed();
      case Msg.strokeEnd:
        final s = Stroke.fromJson(m.body);
        if (s == null) return;
        _strokes[s.id] = s;
        _changed();
      case Msg.clear:
        _strokes.clear();
        _changed();
        _session.add('from ${short(m.from)}: clear');
      case Msg.sync:
        final list = m.body['strokes'];
        if (list is! List) return;
        // The picture from before we joined goes underneath our own lines.
        final mine = Map.of(_strokes);
        _strokes.clear();
        for (final json in list) {
          final s = Stroke.fromJson(json);
          if (s != null && !mine.containsKey(s.id)) _strokes[s.id] = s;
        }
        _strokes.addAll(mine);
        _changed();
        _session.add('from ${short(m.from)}: sync ${list.length} strokes');
    }
  }

  Future<void> _onNewcomers(Newcomers n) async {
    if (!n.wasIn || _strokes.isEmpty) return;
    // One device answers: the smallest id among those already in.
    final sender = ([...n.previous]..sort()).first;
    if (sender != _session.me) return;
    final chunks = syncChunks(_strokes.values);
    for (final chunk in chunks) {
      await _session.send(chunk, to: n.ids);
    }
    _session.add('sync: ${_strokes.length} strokes in ${chunks.length} parts');
  }

  void _addPoint(Offset p) {
    final s = _current;
    if (s == null) return;
    // A Clear while drawing removed it; the rest of the line comes back.
    _strokes.putIfAbsent(s.id, () => s);
    s.points
      ..add((p.dx / _width * 1000).round())
      ..add((p.dy / _width * 1000).round());
    _changed();
    if (s.points.length - _sent >= _batch * 2) _flush(s);
  }

  void _flush(Stroke s) {
    final points = s.points.sublist(_sent);
    _session.send({
      't': Msg.stroke,
      'id': s.id,
      'o': s.owner,
      'i': _sent,
      'p': points,
    }, reliable: false);
    _sent = s.points.length;
  }

  void _start(DragStartDetails d) {
    final me = _session.me;
    final id = '${short(me)}-${_random.nextInt(1 << 32)}';
    _current = _strokes[id] = Stroke(id, me);
    _sent = 0;
    _addPoint(d.localPosition);
  }

  void _end() {
    final s = _current;
    if (s == null) return;
    _current = null;
    // Same thinning as the sync, so a long line stays under the size limit.
    final sent = Stroke(s.id, s.owner, thin(s.points, maxPointsPerStroke));
    _session.send({'t': Msg.strokeEnd, ...sent.toJson()});
  }

  void _clear() {
    _strokes.clear();
    _changed();
    _session.send({'t': Msg.clear});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              CircleAvatar(radius: 8, backgroundColor: colorFor(_session.me)),
              const SizedBox(width: 8),
              const Expanded(child: Text('Your colour')),
              TextButton.icon(
                onPressed: _clear,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black26),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                _width = box.maxWidth;
                return GestureDetector(
                  onPanStart: _start,
                  onPanUpdate: (d) => _addPoint(d.localPosition),
                  onPanEnd: (_) => _end(),
                  onPanCancel: _end,
                  child: ClipRect(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _Painter(_strokes.values.toList(), _revision),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.strokes, this.revision);

  final List<Stroke> strokes;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 1000;
    for (final s in strokes) {
      final p = s.points;
      if (p.isEmpty) continue;
      final paint = Paint()
        ..color = _DrawTabState.colorFor(s.owner)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (p.length == 2) {
        canvas.drawCircle(
          Offset(p[0] * scale, p[1] * scale),
          2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(p[0] * scale, p[1] * scale);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i] * scale, p[i + 1] * scale);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Painter old) => old.revision != revision;
}
