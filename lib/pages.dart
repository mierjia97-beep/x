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

class WindPage extends StatelessWidget {
  const WindPage({super.key, required this.session});
  final Session session;

  Future<void> _rewind(BuildContext context) async {
    final g = session.game;
    final ok = await showCard<bool>(context, '確定要上弦嗎？', [
      const Text('等級、鈕扣和走過的房間會歸零。親密度、心事、絲線和家具都會留著。'),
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
