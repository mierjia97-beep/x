import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'main.dart';
import 'theme.dart';

const _gap = SizedBox(height: 12);
Widget _col(List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: c);
Widget _wrap(List<Widget> c) => Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: c);
Widget _portrait(String id, double height) => Container(
  width: double.infinity,
  height: height,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [kRose, kRose, Color(0xFFFBDFEB), Color(0xFFFBDFEB)],
      stops: [0, .76, .76, 1],
    ),
  ),
  padding: const EdgeInsets.only(top: 10, bottom: 2),
  child: Image.asset('assets/img/doll_$id.png'),
);

/// 娃娃肖像加內容：窄的時候上下排，寬的時候（iPad 直向）左右排。
Widget _withDoll(String id, List<Widget> c) => LayoutBuilder(
  builder: (_, box) => box.maxWidth > 600
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: box.maxWidth * .34, child: _portrait(id, 300)),
            const SizedBox(width: 24),
            Expanded(child: _col(c)),
          ],
        )
      : _col([_portrait(id, 168), const SizedBox(height: 14), ...c]),
);

class GrowPage extends StatelessWidget {
  const GrowPage({super.key, required this.session, required this.id});
  final Session session;
  final String id;
  @override
  Widget build(BuildContext context) {
    final g = session.game, x = g.doll(id), s = g.d[id]!, k = g.quantity(id), p = g.cost(id, k), t = Theme.of(context).textTheme;
    final heart = g.heart(id);
    return _withDoll(id, [
      Text(x.name, style: t.titleLarge),
      Text('${x.animal}・${x.role}${heart.isEmpty ? '' : '・$heart'}'),
      const SizedBox(height: 6),
      Text(x.bio),
      _gap,
      Row(
        children: [
          for (final (l, v) in [('等級', '${s.lv}'), ('攻擊', fmt(g.atk(id))), ('體力', fmt(g.maxHp(id))), ('心情', '${s.mood.round()}')])
            Expanded(
              child: _col([
                Text(l, style: t.bodySmall),
                FittedBox(child: Text(v, style: const TextStyle(fontSize: 22, height: 1.2))),
              ]),
            ),
        ],
      ),
      _gap,
      _wrap([
        FilledButton(
          onPressed: g.gold >= p
              ? () => session.act(() {
                  if (g.buy(id, k)) HapticFeedback.selectionClick();
                })
              : null,
          child: Text('升 $k 級・${fmt(p)} 鈕扣'),
        ),
        for (final m in const [1, 10, 0])
          SoftButton(m == 0 ? '最多' : '×$m', on: g.mul == m, onTap: () => session.act(() => g.mul = m)),
      ]),
      const SizedBox(height: 4),
      Text('${(s.lv ~/ 25 + 1) * 25} 級時，攻擊與體力額外加倍。', style: t.bodySmall),
      _gap,
      _wrap([
        const Text('今晚安排'),
        for (final e in jobNames.entries)
          SoftButton(e.value, on: s.job == e.key, onTap: () => session.act(() => g.setJob(id, e.key))),
      ]),
      const SizedBox(height: 4),
      Text(switch (s.job) {
        'sew' => '每分鐘縫出 ${(g.sewRate(id) * 60).toStringAsFixed(1)} 絲線。',
        'rest' => '恢復心情。心情越好，攻擊越高。',
        _ => '打怪賺鈕扣，心情會慢慢下降。',
      }, style: t.bodySmall),
      _gap,
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(14)),
        child: _col([Text(x.skill, style: t.titleMedium), Text('${x.skillText}。冷卻 ${x.cooldown.round()} 秒，點舞台上的${x.name}也能施放。')]),
      ),
    ]);
  }
}

class TalkPage extends StatefulWidget {
  const TalkPage({super.key, required this.session, required this.id});
  final Session session;
  final String id;
  @override
  State<TalkPage> createState() => _TalkPageState();
}

class _TalkPageState extends State<TalkPage> {
  String? line, reply;
  int? chapter;
  int at = 0;
  bool replay = false;
  Game get g => widget.session.game;
  String _fill(String s) => s.replaceAll('{你}', g.you);
  void _open(int c, bool old) => setState(() {
    chapter = c;
    at = 0;
    reply = null;
    replay = old;
  });

  Widget _bubble(String s) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 116),
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(18)),
      child: Text(_fill(s), style: const TextStyle(fontSize: 18, height: 1.65)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final x = g.doll(widget.id), s = g.d[widget.id]!, t = Theme.of(context).textTheme;
    if (chapter case final c?) {
      final st = x.stories[c];
      Widget wide(String text, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: f, child: Text(text)),
        ),
      );
      return _withDoll(x.id, [
        Text(st.title, style: t.titleLarge),
        _bubble(reply ?? st.lines[at]),
        if (reply != null)
          wide('收好這段回憶', () => setState(() => chapter = null))
        else if (at < st.lines.length - 1)
          wide('繼續', () => setState(() => at++))
        else
          for (final o in st.choices)
            wide(o.text, () {
              setState(() => reply = o.reply);
              if (!replay) widget.session.act(() => g.finishStory(x.id, o));
            }),
      ]);
    }
    final next = s.ch < 3 ? Game.need[s.ch] : null;
    return _withDoll(x.id, [
      Text('和${x.name}談心', style: t.titleLarge),
      Text('親密度 ${s.love.floor()}${next == null ? '，已聽完全部心事，擁有${g.heart(x.id)}' : '，$next 時會說出下一段心事'}'),
      const SizedBox(height: 6),
      Meter(next == null ? 1 : s.love / next, height: 10, back: kPink),
      _bubble(line ?? '${x.name}抬起頭，等你先開口。'),
      _wrap([
        if (g.storyReady(x.id)) FilledButton(onPressed: () => _open(s.ch, false), child: Text('聽心事：${x.stories[s.ch].title}')),
        FilledButton(
          onPressed: s.talk > 0 ? null : () => widget.session.act(() => setState(() => line = g.chat(x.id, line) ?? line)),
          child: Text(s.talk > 0 ? '${s.talk.ceil()} 秒後再聊' : '聊聊天'),
        ),
      ]),
      const SizedBox(height: 18),
      Text('送禮物（${g.giftCost} 絲線）', style: t.titleMedium),
      Text(s.fav == 1 ? '${x.name}最喜歡${g.c.gifts[x.likes]}。' : '每個娃娃都有一樣最喜歡的東西，送對了親密度會多很多。', style: t.bodySmall),
      const SizedBox(height: 8),
      _wrap([
        for (final (i, n) in g.c.gifts.indexed)
          SoftButton(
            n,
            onTap: g.thread < g.giftCost ? null : () => widget.session.act(() => setState(() => line = g.gift(x.id, i) ?? line)),
          ),
      ]),
      if (s.ch > 0) ...[
        const SizedBox(height: 18),
        Text('聽過的心事', style: t.titleMedium),
        const SizedBox(height: 8),
        _wrap([for (var i = 0; i < s.ch; i++) SoftButton(x.stories[i].title, onTap: () => _open(i, true))]),
      ],
    ]);
  }
}

class HousePage extends StatelessWidget {
  const HousePage({super.key, required this.session});
  final Session session;
  @override
  Widget build(BuildContext context) {
    final g = session.game, t = Theme.of(context).textTheme;
    return _col([
      Text('佈置娃娃屋', style: t.titleLarge),
      const Text('用絲線添購家具，效果永久保留。絲線來自縫紉、首領和願望。'),
      for (final f in g.c.house) ...[
        const Divider(color: kLine, height: 26),
        Row(
          children: [
            Expanded(
              child: _col([
                Text('${f.name}${g.h[f.id]! > 0 ? '　${g.h[f.id]} 級' : ''}', style: t.titleMedium),
                Text('每級${f.effect}'),
                Text(f.note, style: t.bodySmall),
              ]),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: g.thread >= g.furnitureCost(f) ? () => session.act(() => g.furnish(f)) : null,
              child: Text('${g.furnitureCost(f)} 絲線'),
            ),
          ],
        ),
      ],
    ]);
  }
}

class RepublicPage extends StatelessWidget {
  const RepublicPage({super.key, required this.session});
  final Session session;

  Widget _box(List<Widget> c) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(16)),
    child: _col(c),
  );

  Future<void> _naturalize(BuildContext context) async {
    var ok = false;
    session.act(() => ok = session.game.naturalize());
    if (!ok) return;
    HapticFeedback.mediumImpact();
    await showCard<void>(context, '歡迎，新國民', [
      const Text('Sonini 蓋章，Yeonini 獻花，Woonini 大笑，Minnini 唱國歌，Shunini 說：「嗯。」手續完成。'),
      const SizedBox(height: 18),
      Builder(
        builder: (c) => FilledButton(onPressed: () => Navigator.pop(c), child: const Text('宣誓完畢')),
      ),
    ]);
  }

  List<Widget> _citizen(BuildContext context, TextTheme t) {
    final g = session.game, r = g.rep;
    if (r.citizen) {
      return [Text('你是共和國國民', style: t.titleMedium), const Text('享有選舉權與提案權，鈕扣掉落 +10%。不買第二張專輯也不會怎麼樣。')];
    }
    return [
      Text('申請歸化', style: t.titleMedium),
      if (r.album) ...[
        Text('專輯已持有 ${(r.hold / Game.year).toStringAsFixed(1)} 年，滿 2 年可以申請。這裡的一年是 30 分鐘，離線也會計算。'),
        const SizedBox(height: 8),
        Meter(r.hold / Game.year / 2, height: 10, back: Colors.white),
        const SizedBox(height: 10),
        FilledButton(onPressed: g.canNaturalize ? () => _naturalize(context) : null, child: const Text('申請歸化')),
      ] else ...[
        const Text('持有一張正式專輯滿二年，就能成為國民。一張就夠，多買不會比較快。'),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: g.gold >= Game.albumPrice ? () => session.act(g.buyAlbum) : null,
          child: const Text('購買專輯・${Game.albumPrice} 鈕扣'),
        ),
      ],
    ];
  }

  List<Widget> _assembly(TextTheme t) {
    final g = session.game, r = g.rep, v = r.vote, b = g.nextBill;
    return [
      Text('國民大會', style: t.titleMedium),
      Text(
        v == null
            ? '二百席代表就座，等待下一個修憲案。'
            : '出席 ${v.attend} 席，同意 ${v.yes} 席。${v.passed
                  ? '「${v.bill.name}」通過，由議長公布。'
                  : v.quorum
                  ? '同意未達出席的四分之三，未通過。'
                  : '出席未達三分之二，未能表決。'}',
      ),
      const SizedBox(height: 12),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Semantics(
            label: v == null ? '二百席代表' : '同意 ${v.yes}，反對 ${v.attend - v.yes}，缺席 ${200 - v.attend}',
            child: AspectRatio(
              aspectRatio: 2,
              child: CustomPaint(
                painter: _Seats(v?.yes, v?.attend),
                child: Align(
                  alignment: const Alignment(0, .96),
                  child: ExcludeSemantics(
                    child: Text.rich(
                      TextSpan(
                        text: '${v?.yes ?? 200}\n',
                        style: const TextStyle(fontSize: 28, height: 1.1),
                        children: [TextSpan(text: v == null ? '席' : '席同意', style: const TextStyle(fontSize: 14))],
                      ),
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (v != null)
        Center(
          child: Wrap(
            spacing: 16,
            children: [
              for (final (c, l) in [(kAccent, '同意 ${v.yes}'), (_no, '反對 ${v.attend - v.yes}'), (_absent, '缺席 ${200 - v.attend}')])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 12, color: c),
                    const SizedBox(width: 5),
                    Text(l, style: t.bodySmall),
                  ],
                ),
            ],
          ),
        ),
      if (b == null)
        const Padding(padding: EdgeInsets.only(top: 12), child: Text('八條修憲案全數通過。立法院表示：沒有意見，也不能有意見。'))
      else
        _box([
          Text(b.name, style: t.titleMedium),
          Text('通過後${b.effect}'),
          Text(b.note, style: t.bodySmall),
          const SizedBox(height: 10),
          Text('民調支持度 ${(g.support * 100).round()}%。需要三分之二出席、其中四分之三同意。'),
          const SizedBox(height: 10),
          _wrap([
            FilledButton(
              onPressed: g.canPropose
                  ? () => session.act(() {
                      if (g.propose()?.passed ?? false) HapticFeedback.mediumImpact();
                    })
                  : null,
              child: Text(r.billWait > 0 ? '${r.billWait.ceil()} 秒後開議' : '提案・${g.billCost} 絲線'),
            ),
            FilledButton(
              onPressed: g.canCampaign ? () => session.act(g.campaign) : null,
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kInk),
              child: Text(r.campaign >= 6 ? '已走遍全國' : '下鄉宣傳・${fmt(g.campaignCost)} 鈕扣'),
            ),
          ]),
          if (!r.citizen)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('取得國籍後才能提案和宣傳。', style: t.bodySmall),
            ),
        ]),
    ];
  }

  List<Widget> _court(TextTheme t) {
    final g = session.game, r = g.rep, q = g.currentCase, shut = r.trialWait > 0;
    return [
      Text('憲法法庭', style: t.titleMedium),
      if (r.ruling case (final k, final ok, final got)?)
        Semantics(
          liveRegion: true,
          child: _box([
            Text(k.article, style: t.bodySmall),
            Text('${ok ? '裁判正確' : '大法官們搖搖頭'}，本案${k.unconstitutional ? '違憲' : '合憲'}。${k.reason}（絲線 +$got）'),
          ]),
        ),
      _box([
        Text(q.title, style: t.bodySmall),
        Text(shut ? '首席大法官 Shunini 正在午睡，${r.trialWait.ceil()} 秒後開庭。' : q.text),
        const SizedBox(height: 12),
        _wrap([
          for (final (l, bad) in const [('合憲', false), ('違憲', true)])
            FilledButton(onPressed: shut ? null : () => session.act(() => g.judge(bad)), child: Text(l)),
        ]),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final g = session.game, t = Theme.of(context).textTheme;
    Widget entry(List<Widget> c) => _col([const Divider(color: kLine, height: 22), ...c]);
    return _col([
      Text('i-dle 聯合共和國', style: t.titleLarge),
      const Text('主權屬於國民，文化屬於共同記憶。'),
      _box(_citizen(context, t)),
      const SizedBox(height: 22),
      ..._assembly(t),
      const SizedBox(height: 22),
      ..._court(t),
      const SizedBox(height: 22),
      Text('法典摘要', style: t.titleMedium),
      for (final b in g.laws) entry([Text(b.name), Text('已施行，${b.effect}', style: t.bodySmall)]),
      for (final (no, text) in g.c.republic.articles) entry([Text(no, style: t.bodySmall), Text(text)]),
    ]);
  }
}

const _no = Color(0xFF5B7FC4), _absent = Color(0xFFD9C3C8);

/// 二百席半圓議場：先坐滿同意，再坐反對，最後是缺席。
class _Seats extends CustomPainter {
  const _Seats(this.yes, this.attend);
  final int? yes, attend;
  static final _pos = [
    for (final (r, n) in const [22, 26, 30, 36, 41, 45].indexed)
      for (var i = 0; i < n; i++) (pi * (1 - i / (n - 1)), 78.0 + r * 19),
  ]..sort((a, b) => b.$1.compareTo(a.$1));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 400);
    for (final (i, (a, r)) in _pos.indexed) {
      final color = yes == null ? kRose : (i < yes! ? kAccent : (i < attend! ? _no : _absent));
      canvas.drawCircle(Offset(200 + r * cos(a), 190 - r * sin(a)), 6, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Seats old) => old.yes != yes || old.attend != attend;
}

class WindPage extends StatelessWidget {
  const WindPage({super.key, required this.session});
  final Session session;

  Future<void> _rewind(BuildContext context) async {
    final g = session.game;
    final ok = await showCard<bool>(context, '確定要上弦嗎？', [
      const Text('等級、鈕扣和走過的房間會歸零。親密度、心事、絲線、家具、國籍和法律都會留著。'),
      const SizedBox(height: 16),
      Builder(
        builder: (c) => FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('讓今晚重來')),
      ),
      const SizedBox(height: 8),
      Builder(builder: (c) => SoftButton('再等等', onTap: () => Navigator.pop(c))),
    ]);
    if (ok != true) return;
    session.act(g.rewind);
    HapticFeedback.mediumImpact();
    await session.save();
  }

  @override
  Widget build(BuildContext context) {
    final g = session.game, t = Theme.of(context).textTheme;
    Widget big(String l, int v, String note) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: _col([Text(l, style: t.bodySmall), Text('$v', style: const TextStyle(fontSize: 48, height: 1.1)), Text(note)]),
    );
    return _col([
      Text('替屋子上弦', style: t.titleLarge),
      const Text('轉動大鐘，讓今晚重新開始，換來永久的發條之力。'),
      big('現在上弦可得', g.windGain, g.best < 20 ? '走到第 20 間才能上弦，目前最遠第 ${g.best} 間。' : '走得越遠，得到越多。'),
      big('已累積發條', g.wind, '全隊攻擊、體力與鈕扣掉落 +${g.wind * 10}%。${g.wind > 0 ? '' : '第一次上弦後會解鎖自動升級。'}'),
      const SizedBox(height: 16),
      _wrap([
        FilledButton(onPressed: g.windGain > 0 ? () => _rewind(context) : null, child: const Text('上弦')),
        if (g.wind > 0)
          SoftButton(
            '自動升級：${g.autoLevel ? '開' : '關'}',
            on: g.autoLevel,
            onTap: () => session.act(() => g.autoLevel = !g.autoLevel),
          ),
      ]),
    ]);
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.session});
  final Session session;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Session get s => widget.session;
  Game get g => s.game;
  late final _you = TextEditingController(text: g.you);
  final _code = TextEditingController();
  String _msg = '';

  @override
  void dispose() {
    _you.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<bool> _sure(String title, String text, String yes) async =>
      await showCard<bool>(context, title, [
        Text(text),
        const SizedBox(height: 16),
        Builder(
          builder: (c) => FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ),
        const SizedBox(height: 8),
        Builder(builder: (c) => SoftButton('取消', onTap: () => Navigator.pop(c))),
      ]) ??
      false;

  Future<void> _export() async {
    _code.text = g.exportCode(DateTime.now());
    await Clipboard.setData(ClipboardData(text: _code.text));
    if (mounted) setState(() => _msg = '已複製存檔碼。');
  }

  Future<void> _import() async {
    final probe = Game(g.c);
    if (!probe.importCode(_code.text)) return setState(() => _msg = '這段存檔碼讀不出來，請確認有完整貼上。');
    if (!await _sure('讀取存檔碼？', '目前的進度會被換成存檔碼裡的進度（最遠第 ${probe.best} 間）。', '讀取')) return;
    s.act(() => g.importCode(_code.text));
    _you.text = g.you;
    await s.save();
    if (mounted) setState(() => _msg = '讀取完成。');
  }

  Future<void> _wipe() async {
    if (!await _sure('刪除全部進度？', '刪除後無法復原。', '永久刪除')) return;
    s.act(g.fresh);
    _you.text = g.you;
    await s.save();
    if (mounted) setState(() => _msg = '已重新開始。');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return _col([
      Text('設定', style: t.titleLarge),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('自動施放技能'),
        value: g.auto,
        onChanged: (v) => s.act(() => g.auto = v),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('累了自動換班休息'),
        value: g.shift,
        onChanged: (v) => s.act(() => g.shift = v),
      ),
      const Text('娃娃怎麼稱呼你'),
      const SizedBox(height: 6),
      TextField(controller: _you, maxLength: 10, onChanged: (v) => g.you = v.trim().isEmpty ? '師傅' : v.trim()),
      const Text('存檔碼'),
      Text('進度會自動存在這支手機。網頁版和 App 的存檔碼可以互通。', style: t.bodySmall),
      const SizedBox(height: 6),
      TextField(controller: _code, maxLines: 3, autocorrect: false, enableSuggestions: false),
      const SizedBox(height: 10),
      _wrap([
        FilledButton(onPressed: _export, child: const Text('產生並複製')),
        SoftButton('讀取這段存檔碼', onTap: _import),
        SoftButton('刪除進度', onTap: _wipe),
        SoftButton(
          '授權資訊',
          onTap: () => showLicensePage(context: context, applicationName: '午夜娃娃屋'),
        ),
      ]),
      if (_msg.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Semantics(liveRegion: true, child: Text(_msg)),
        ),
      const SizedBox(height: 18),
      Text('非官方粉絲作品。角色出自 i-dle minini；個性、劇情與台詞為粉絲創作，與 i-dle 成員及經紀公司無關。', style: t.bodySmall),
    ]);
  }
}
