import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_dolls/engine.dart';
import 'package:midnight_dolls/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'midnight-dolls-v1';

Future<Session> _open(WidgetTester t, Size size, {Map<String, Object> saved = const {}}) async {
  t.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(saved);
  late Session s;
  await t.runAsync(() async {
    final font = FontLoader('Huninn')
      ..addFont(File('assets/fonts/Huninn-Regular.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    await font.load();
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(icons.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
    final c = Content.parse(File('assets/game.json').readAsStringSync());
    s = Session(Game(c, random: Random(1)), await SharedPreferences.getInstance());
  });
  await t.pumpWidget(DollApp(session: s));
  await t.runAsync(() async {
    for (final f in Directory('assets/img').listSync()) {
      await precacheImage(AssetImage(f.path), t.element(find.byType(Scaffold)));
    }
  });
  await t.pump(const Duration(milliseconds: 200));
  return s;
}

Future<void> _close(WidgetTester t, Session s) async {
  await t.pumpWidget(const SizedBox());
  s.dispose();
}

Future<void> _tapShown(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 50));
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> _shot(String name) async {
  if (Platform.environment['SHOTS'] != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('golden/$name.png'));
}

void main() {
  testWidgets('iPhone：升級、聊天、讀心事、各分頁', (t) async {
    final s = await _open(t, const Size(393, 852));
    final g = s.game;
    for (var i = 0; i < 30; i++) {
      g.step(.1);
    }
    s.act(() => g.gold = 5000);
    await t.pump(const Duration(milliseconds: 100));
    await _shot('grow');
    await _tapShown(t, find.textContaining('升 1 級'));
    expect(g.d['rong']!.lv, 2);
    await t.tap(find.text('談心'));
    s.act(() => g.d['rong']!.love = 20);
    await t.pump(const Duration(milliseconds: 400));
    await _tapShown(t, find.text('聊聊天'));
    expect(g.n['chat'], 1);
    await _tapShown(t, find.textContaining('聽心事'));
    await _tapShown(t, find.text('繼續'));
    await _tapShown(t, find.text('繼續'));
    await _shot('story');
    await _tapShown(t, find.text(g.doll('rong').stories[0].choices[0].text));
    await _tapShown(t, find.text('收好這段回憶'));
    expect((g.d['rong']!.ch, g.d['rong']!.brave), (1, 1));
    for (final p in ['娃娃屋', '上弦', '設定']) {
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(p)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot({'娃娃屋': 'house', '上弦': 'wind', '設定': 'set'}[p]!);
    }
    expect(t.takeException(), isNull);
    await _close(t, s);
  });

  testWidgets('敲門事件', (t) async {
    final s = await _open(t, const Size(393, 852));
    s.act(() => s.game.ev = 0);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('有人敲門'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.byType(FilledButton)).first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(s.game.n['event'], 1);
    await t.tap(find.text('回到屋裡'));
    await t.pump(const Duration(milliseconds: 400));
    await _close(t, s);
  });

  testWidgets('離開兩小時後顯示歡迎回來；壞掉的存檔不會當機', (t) async {
    final c = Content.parse(File('assets/game.json').readAsStringSync());
    final old = Game(c)..best = 30;
    old.room = 5;
    final json = jsonEncode(old.toJson(DateTime.now().subtract(const Duration(hours: 2))));
    final s = await _open(t, const Size(320, 568), saved: {_key: json});
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('2.0 小時'), findsOneWidget);
    await t.tap(find.text('收下'));
    await t.pump(const Duration(milliseconds: 400));
    await _shot('se');
    expect(t.takeException(), isNull);
    await _close(t, s);
    final bad = await _open(t, const Size(393, 852), saved: {_key: '{壞掉'});
    expect(bad.game.best, 1);
    await _close(t, bad);
  });

  testWidgets('iPad 與放大字體不破版', (t) async {
    final s = await _open(t, const Size(834, 1194));
    await _shot('ipad');
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    t.view.physicalSize = const Size(393, 852) * 2;
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    await _shot('big');
    await _close(t, s);
  });

  testWidgets('iPad 橫向，旋轉後讀到一半的心事還在', (t) async {
    final s = await _open(t, const Size(1194, 834));
    final g = s.game;
    s.act(() => g.gold = 5000);
    for (var i = 0; i < 20; i++) {
      g.step(.1);
    }
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(NavigationRail), findsOneWidget);
    await _shot('land');
    s.act(() => g.d['ma']!.love = 20);
    await t.tap(find.text('Sonini').first);
    await t.tap(find.text('談心'));
    await t.pump(const Duration(milliseconds: 400));
    await _tapShown(t, find.textContaining('聽心事'));
    await _tapShown(t, find.text('繼續'));
    await _shot('land_story');
    final line = find.text(g.doll('ma').stories[0].lines[1].replaceAll('{你}', g.you));
    expect(line, findsOneWidget);
    for (final z in const [Size(834, 1194), Size(507, 834), Size(375, 834), Size(1133, 744), Size(1376, 1032), Size(678, 834)]) {
      t.view.physicalSize = z * 2;
      await t.pump(const Duration(milliseconds: 300));
      expect(line, findsOneWidget, reason: '$z');
      expect(t.takeException(), isNull, reason: '$z');
      expect(g.onPop, isNotNull);
      if (z.width == 834) await _shot('port_story');
    }
    await _close(t, s);
  });
}
