import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'main.dart';
import 'pages.dart';
import 'stage.dart';
import 'theme.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.session});
  final Session session;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  static const tabs = [
    ('養成', Icons.auto_awesome),
    ('談心', Icons.favorite),
    ('娃娃屋', Icons.cottage),
    ('共和國', Icons.account_balance),
    ('上弦', Icons.history),
    ('設定', Icons.settings),
  ];
  int tab = 0;
  String sel = 'rong';
  bool _greeting = false;
  Session get s => widget.session;
  Game get g => s.game;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s
      ..addListener(_greet)
      ..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _greet());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    s.removeListener(_greet);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) s.save();
  }

  Future<void> _greet() async {
    final a = s.welcome;
    if (a == null || _greeting || !mounted) return;
    _greeting = true;
    s.welcome = null;
    final time = a.seconds >= 3600 ? '${(a.seconds / 3600).toStringAsFixed(1)} 小時' : '${(a.seconds / 60).round()} 分鐘';
    await showCard<void>(context, '歡迎回來，${g.you}', [
      Text('你離開的這段時間，娃娃們忙了 $time，把屋子顧得好好的。'),
      const SizedBox(height: 8),
      Text('撿到 ${fmt(a.gold)} 鈕扣，縫好 ${fmt(a.thread)} 絲線。'),
      const SizedBox(height: 18),
      Builder(
        builder: (c) => FilledButton(onPressed: () => Navigator.pop(c), child: const Text('收下')),
      ),
    ]);
    _greeting = false;
  }

  Future<void> _knock() async {
    final e = g.c.events[Random().nextInt(g.c.events.length)];
    final pick = await showCard<Choice>(context, e.title, [
      Text(e.text),
      const SizedBox(height: 14),
      for (final c in e.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Builder(
            builder: (x) => FilledButton(onPressed: () => Navigator.pop(x, c), child: Text(c.text)),
          ),
        ),
    ]);
    if (pick == null || g.ev > 0 || !mounted) return;
    late String got;
    s.act(() => got = g.answer(pick));
    await showCard<void>(context, e.title, [
      Text(pick.reply),
      const SizedBox(height: 10),
      Text(got, style: const TextStyle(color: kAccent)),
      const SizedBox(height: 18),
      Builder(
        builder: (c) => FilledButton(onPressed: () => Navigator.pop(c), child: const Text('回到屋裡')),
      ),
    ]);
  }

  // 旋轉或分割畫面時換版面，用 GlobalKey 保留舞台動畫和讀到一半的心事。
  final _stageKey = GlobalKey(), _panelKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), wide = size.width >= 900 && size.width > size.height;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => Scaffold(body: wide ? _landscape() : _portrait(), bottomNavigationBar: wide ? null : _bar()),
      ),
    );
  }

  /// iPad 橫向：左邊舞台與隊伍，右邊操作面板。
  Widget _landscape() => Column(
    children: [
      _hud(),
      Expanded(
        child: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NavigationRail(
                backgroundColor: kPale,
                indicatorColor: kRose,
                labelType: NavigationRailLabelType.all,
                groupAlignment: 0,
                selectedIndex: tab,
                onDestinationSelected: _go,
                destinations: [
                  for (final (i, t) in tabs.indexed)
                    NavigationRailDestination(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      icon: _icon(i),
                      label: Text(t.$1),
                    ),
                ],
              ),
              Expanded(
                flex: 11,
                child: Column(
                  children: [
                    Expanded(child: _stage()),
                    _band(),
                  ],
                ),
              ),
              Expanded(
                flex: 9,
                child: SingleChildScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, child: _panel()),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  /// iPhone、iPad 直向與分割畫面。
  Widget _portrait() => LayoutBuilder(
    builder: (context, box) => Column(
      children: [
        _hud(),
        SizedBox(height: (box.maxHeight * .36).clamp(220.0, 520.0), child: _stage()),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(children: [_band(), _panel()]),
          ),
        ),
      ],
    ),
  );

  void _go(int i) => setState(() => tab = i);
  Widget _stage() => Stage(key: _stageKey, session: s, onKnock: _knock);
  Widget _band() => Container(width: double.infinity, color: kRose, padding: const EdgeInsets.all(12), child: _wide(_team()));
  Widget _panel() => Padding(
    key: _panelKey,
    padding: const EdgeInsets.all(12),
    child: _wide(
      Material(
        color: kPale,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          child: switch (tab) {
            0 => GrowPage(session: s, id: sel),
            1 => TalkPage(key: ValueKey(sel), session: s, id: sel),
            2 => HousePage(session: s),
            3 => RepublicPage(session: s),
            4 => WindPage(session: s),
            _ => SettingsPage(session: s),
          },
        ),
      ),
    ),
  );

  Widget _icon(int i) => Badge(
    isLabelVisible: _dot(i),
    backgroundColor: kAccent,
    child: Icon(tabs[i].$2, color: kInk),
  );

  Widget _bar() => NavigationBar(
    height: 60,
    backgroundColor: kPale,
    indicatorColor: kRose,
    selectedIndex: tab,
    onDestinationSelected: _go,
    destinations: [for (final (i, t) in tabs.indexed) NavigationDestination(icon: _icon(i), label: t.$1)],
  );

  bool _dot(int i) =>
      i == 1 && g.c.dolls.any((x) => g.storyReady(x.id)) ||
      i == 2 && g.c.house.any((f) => g.thread >= g.furnitureCost(f)) ||
      i == 3 && g.canNaturalize;

  Widget _wide(Widget child) => Center(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: child),
  );

  Widget _hud() => Container(
    color: kPale,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Expanded(
              child: Text('午夜娃娃屋', style: TextStyle(fontSize: 19), overflow: TextOverflow.ellipsis),
            ),
            Text('鈕扣 ${fmt(g.gold)}'),
            const SizedBox(width: 14),
            Text('絲線 ${fmt(g.thread)}'),
          ],
        ),
      ),
    ),
  );

  Widget _team() {
    final done = g.wish >= g.c.wishes.length;
    return Column(
      children: [
        Row(
          children: [
            for (final (i, x) in g.c.dolls.indexed) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: _card(x))],
          ],
        ),
        const SizedBox(height: 10),
        if (done)
          const Text('所有願望都實現了。今晚，只要待在一起就好。')
        else
          Row(
            children: [
              Expanded(child: Text('今晚的願望：${g.c.wishes[g.wish].text}（${g.wishProgress(g.wish)}/${g.c.wishes[g.wish].goal}）')),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: g.wishProgress(g.wish) >= g.c.wishes[g.wish].goal ? () => s.act(g.claim) : null,
                child: Text('領 ${g.c.wishes[g.wish].reward} 絲線'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _card(Doll x) {
    final t = g.d[x.id]!, k = g.quantity(x.id), p = g.cost(x.id, k), on = x.id == sel, can = g.gold >= p;
    return Container(
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: on ? kAccent : Colors.transparent, width: 3),
      ),
      decoration: BoxDecoration(color: on ? Colors.white : kCard, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            selected: on,
            label: '${x.name}，${t.lv} 級，${jobNames[t.job]}，心情 ${t.mood.round()}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => sel = x.id),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 8, 5, 7),
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (_, b) => Image.asset('assets/img/doll_${x.id}.png', height: (b.maxWidth * .75).clamp(56, 96)),
                    ),
                    SizedBox(
                      height: 24,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(x.name, style: const TextStyle(fontSize: 15)),
                      ),
                    ),
                    SizedBox(
                      height: 20,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('${t.lv} 級・${jobNames[t.job]}', style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Meter(t.mood / 100, height: 5),
                  ],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            enabled: can,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: can
                  ? () => s.act(() {
                      if (g.buy(x.id, k)) HapticFeedback.selectionClick();
                    })
                  : null,
              child: Container(
                height: 46,
                color: can ? kAccent : kOff,
                alignment: Alignment.center,
                child: FittedBox(
                  child: Text(
                    '升級\n${fmt(p)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.25, color: can ? Colors.white : const Color(0xFF7A4A5A)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
