import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'main.dart';
import 'theme.dart';

class _Pop {
  _Pop(this.who, this.text, this.style, this.at, this.dx);
  final String who, text, style;
  final double at, dx;
}

/// 舞台：房間、五個娃娃、怪物、飄字與對話泡泡。
class Stage extends StatefulWidget {
  const Stage({super.key, required this.session, required this.onKnock});
  final Session session;
  final VoidCallback onKnock;
  @override
  State<Stage> createState() => _StageState();
}

class _StageState extends State<Stage> with SingleTickerProviderStateMixin {
  // 左緣（寬度比例）與離地高度；後排先畫。
  static const pos = {'zhe': (.11, 88.0), 'xie': (.29, 84.0), 'li': (.0, 34.0), 'rong': (.40, 26.0), 'ma': (.20, 24.0)};
  late final Ticker _ticker;
  double _now = 0;
  final _pops = <_Pop>[];
  final _moves = <String, double>{};
  final _rng = Random();
  (String, String, double)? _say;
  Game get g => widget.session.game;

  @override
  void initState() {
    super.initState();
    g
      ..onPop = (who, text, style) {
        if (_pops.length < 14) _pops.add(_Pop(who, text, style, _now, _rng.nextDouble() * .4));
      }
      ..onMove = ((who) => _moves[who] = _now)
      ..onSay = ((who, text) => _say = (who, text, _now));
    _ticker = createTicker(
      (t) => setState(() {
        _now = t.inMicroseconds / 1e6;
        _pops.removeWhere((p) => _now - p.at > .85);
        if (_say != null && _now - _say!.$3 > 3.6) _say = null;
      }),
    )..start();
  }

  @override
  void dispose() {
    g.onPop = null;
    g.onMove = null;
    g.onSay = null;
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final still = MediaQuery.disableAnimationsOf(context);
      final w = box.maxWidth, H = box.maxHeight, field = min(w, 1000.0), x0 = (w - field) / 2;
      final size = min(field * .235, H * .42).clamp(76.0, 210.0), foe = g.foe;
      final unit = size / 92 * (w / H > 1.6 ? .78 : 1); // 以 iPhone 為基準，站位高度跟著娃娃大小縮放
      final foeW = (size * (foe?.boss ?? false ? 1.55 : 1.15)).clamp(90.0, 320.0);
      final spots = <String, Rect>{
        for (final e in pos.entries)
          e.key: Rect.fromLTWH(x0 + field * e.value.$1, H - e.value.$2 * unit - size * 240 / 224, size, size * 240 / 224),
        'foe': Rect.fromLTWH(x0 + field * .97 - foeW, H - 44 * unit - foeW * 156 / 168, foeW, foeW * 156 / 168),
      };
      double lunge(String id) {
        final t = (_now - (_moves[id] ?? -9)) / .26;
        return still || t > 1 ? 0 : sin(t * pi) * (id == 'foe' ? -24 : 16);
      }

      double breathe(int i) => still ? 0 : sin(_now * 2.6 + i) * .012;
      final patrol = g.team.isNotEmpty;
      return ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/img/${w / H > 1.6 ? 'wide' : 'room'}_${Game.area(g.room)}.png',
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
              ),
            ),
            for (final (i, id) in pos.keys.indexed)
              if (g.d[id]!.job == 'patrol') _doll(id, spots[id]!, lunge(id), breathe(i)),
            if (patrol && foe != null) ...[
              Positioned.fromRect(
                rect: spots['foe']!.translate(lunge('foe'), 0),
                child: Semantics(
                  button: true,
                  label: '戳一下${foe.name}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.session.act(g.poke),
                    child: Transform.scale(
                      scaleY: 1 + breathe(6),
                      alignment: Alignment.bottomCenter,
                      child: Image.asset('assets/img/${foe.boss ? 'boss' : 'foe'}_${foe.kind}.png', gaplessPlayback: true),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: spots['foe']!.left + 6,
                top: spots['foe']!.top - 12,
                width: foeW - 12,
                child: Meter(foe.hp / foe.max, color: const Color(0xFFFF7D98), back: const Color(0xFF8A5566), height: 9),
              ),
            ],
            for (final p in _pops) _number(p, spots[p.who]!, still),
            if (_say case (final who, final text, _) when g.d[who]!.job == 'patrol')
              Positioned(
                left: (spots[who]!.left + 6).clamp(8.0, max(8.0, w - 218)),
                bottom: H - spots[who]!.top + 4,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 210),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: Text(text, style: const TextStyle(fontSize: 15, height: 1.4)),
                  ),
                ),
              ),
            Positioned(top: 10, left: 12, right: 12, child: _where(patrol)),
            if (g.ev <= 0)
              Positioned(
                right: 12,
                top: 56,
                child: FilledButton(onPressed: widget.onKnock, child: const Text('有人敲門')),
              ),
          ],
        ),
      );
    },
  );

  Widget _where(bool patrol) {
    final foe = g.foe, k = Game.area(g.room);
    final status = !patrol
        ? '今晚沒有人夜巡'
        : Game.isBoss(g.room)
        ? '${g.c.foes[k][1]}${foe == null ? '' : ' ${g.bossTime.ceil()} 秒'}'
        : '${g.kill}/8';
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: kPale, borderRadius: BorderRadius.circular(99)),
          child: Text('第 ${g.room} 間　${g.c.rooms[k]}　$status'),
        ),
        if (g.stuck > 0) FilledButton(onPressed: () => widget.session.act(g.retry), child: const Text('再挑戰')),
      ],
    );
  }

  Widget _doll(String id, Rect r, double dx, double b) {
    final s = g.d[id]!, x = g.doll(id), down = s.down > 0, ready = s.cd <= 0 && !down;
    return Positioned.fromRect(
      rect: r.translate(dx, 0),
      child: Semantics(
        button: true,
        label: '${x.name}施放${x.skill}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.session.act(() {
            if (g.cast(id)) HapticFeedback.lightImpact();
          }),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Opacity(
                  opacity: down ? .6 : 1,
                  child: Transform.rotate(
                    angle: down ? -1.4 : 0,
                    child: Transform.scale(
                      scaleY: 1 + b,
                      alignment: Alignment.bottomCenter,
                      child: Image.asset('assets/img/doll_$id.png'),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: r.width * .18,
                right: r.width * .18,
                bottom: -8,
                child: Meter(s.hp / g.maxHp(id), color: kMint, back: const Color(0xFF8A5566)),
              ),
              if (ready)
                Positioned(
                  top: -6,
                  left: r.width / 2 - 8,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: kMint,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0B7772), width: 3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _number(_Pop p, Rect r, bool still) {
    final t = ((_now - p.at) / .85).clamp(0.0, 1.0), size = p.style == 'k' ? 27.0 : 19.0;
    final fill = switch (p.style) {
      'h' => const Color(0xFF7DF0E2),
      'k' => const Color(0xFFFFD9DE),
      _ => Colors.white,
    };
    return Positioned(
      left: r.left + r.width * (.2 + p.dx),
      top: r.top + r.height * .1 - (still ? 0 : 46 * t),
      child: IgnorePointer(
        child: Opacity(
          opacity: still ? 1 : 1 - t,
          child: Stack(
            children: [
              Text(
                p.text,
                style: TextStyle(
                  fontSize: size,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 4
                    ..strokeJoin = StrokeJoin.round
                    ..color = kInk,
                ),
              ),
              Text(
                p.text,
                style: TextStyle(fontSize: size, color: fill),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
