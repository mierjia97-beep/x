import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_dolls/engine.dart';

void main() {
  final c = Content.parse(File('assets/game.json').readAsStringSync());
  Game make() => Game(c, random: Random(1));

  test('內容完整：五個娃娃、每個三段心事', () {
    expect(c.dolls.map((d) => d.name), ['Woonini', 'Minnini', 'Yeonini', 'Sonini', 'Shunini']);
    expect(c.dolls.first.animal, '狗狗');
    for (final d in c.dolls) {
      expect(d.stories.length, 3);
      expect(d.stories.every((s) => s.choices.length == 2), isTrue);
    }
    expect(c.wishes.length, 17);
  });

  test('節奏：積極升級時一小時內能上弦', () {
    final g = make();
    for (var t = 0; t < 36000; t++) {
      g.step(.1);
      if (t % 30 == 0) {
        for (var i = 0; i < 9 && g.buy(g.cheapest, 1); i++) {}
        g.claim();
        for (final f in c.house.take(3)) {
          g.furnish(f);
        }
      }
    }
    expect(g.best, inInclusiveRange(20, 45));
    expect(g.gold.isFinite && g.thread >= 0, isTrue);
    final w = g.windGain, love = g.d['li']!.love;
    expect(g.rewind(), w);
    expect((g.best, g.gold, g.d['li']!.lv, g.d['li']!.love), (1, 0.0, 1, love));
  });

  test('存檔碼來回一致，亂碼不影響進度', () {
    final g = make()
      ..you = '小明'
      ..gold = 1234.5
      ..setJob('li', 'sew');
    g.d['xie']!.lv = 30;
    final o = make();
    expect(o.importCode(g.exportCode(DateTime.now())), isTrue);
    expect((o.you, o.gold, o.d['li']!.job, o.d['xie']!.lv), ('小明', 1234.5, 'sew', 30));
    for (final bad in ['', 'abc', '!!!!', 'e30=', 'W10=']) {
      expect(o.importCode(bad), isFalse);
    }
    expect(o.d['xie']!.lv, 30);
  });

  test('讀得懂網頁版的存檔碼', () {
    final g = make();
    expect(g.importCode(File('test/web_save.txt').readAsStringSync()), isTrue);
    expect((g.you, g.best, g.d['rong']!.lv, g.d['ma']!.ch, g.h['fire']), ('小明', 12, 40, 2, 3));
  });

  test('離線收益有 8 小時上限', () {
    final g = make()..setJob('li', 'sew');
    expect(g.away(3600).thread, greaterThan(0));
    expect(g.away(1e6).seconds, 8 * 3600);
  });

  test('全員休息時不會出錯，太弱會撤退', () {
    final g = make();
    for (final d in c.dolls) {
      g.setJob(d.id, 'rest');
    }
    g.step(.1);
    expect(g.team, isEmpty);
    final w = make()
      ..best = 30
      ..room = 30;
    for (var i = 0; i < 600 && w.room == 30; i++) {
      w.step(.1);
    }
    expect((w.room, w.stuck > 0), (29, true));
  });

  test('數字格式', () {
    expect([fmt(999), fmt(1234), fmt(22200), fmt(3.2e8), fmt(1.23e6)], ['999', '1,234', '2.22萬', '3.20億', '123萬']);
  });
}
