// 遊戲核心：純 Dart，不依賴畫面，方便測試。數值與存檔格式和網頁版相同。
import 'dart:convert';
import 'dart:math';

typedef J = Map<String, dynamic>;

/// 從 assets/game.json 讀進來的靜態內容（角色、劇情、家具……）。
class Content {
  Content(J j)
    : dolls = [for (final d in j['dolls'] as List) Doll(d as J)],
      gifts = List<String>.from(j['gifts'] as List),
      rooms = List<String>.from(j['rooms'] as List),
      foes = [for (final f in j['foes'] as List) List<String>.from(f as List)],
      house = [for (final h in j['house'] as List) Furniture(h as J)],
      events = [for (final e in j['events'] as List) Visit(e as J)],
      republic = Republic(j['republic'] as J),
      wishes = [for (final w in j['wishes'] as List) Wish(w[0] as String, w[1] as int, w[2] as int)];
  factory Content.parse(String s) => Content(jsonDecode(s) as J);
  final List<Doll> dolls;
  final List<String> gifts, rooms;
  final List<List<String>> foes;
  final List<Furniture> house;
  final List<Visit> events;
  final List<Wish> wishes;
  final Republic republic;
}

/// 共和國：修憲案、憲法案件和法典摘要。
class Republic {
  Republic(J j)
    : bills = [for (final b in j['bills'] as List) Bill(b as J)],
      cases = [for (final c in j['cases'] as List) Case(c as J)],
      articles = [for (final a in j['articles'] as List) (a[0] as String, a[1] as String)];
  final List<Bill> bills;
  final List<Case> cases;
  final List<(String, String)> articles;
}

class Bill {
  Bill(J j)
    : name = j['n'] as String,
      kind = j['k'] as String,
      value = (j['v'] as num).toDouble(),
      effect = j['d'] as String,
      note = j['e'] as String;
  final String name, kind, effect, note;
  final double value;
}

class Case {
  Case(J j)
    : title = j['t'] as String,
      text = j['x'] as String,
      article = j['r'] as String,
      reason = j['w'] as String,
      unconstitutional = j['bad'] == 1;
  final String title, text, article, reason;
  final bool unconstitutional;
}

/// 國民大會一次表決的結果（共二百席）。
class Vote {
  const Vote(this.bill, this.attend, this.yes);
  final Bill bill;
  final int attend, yes;
  bool get quorum => attend >= 134;
  bool get passed => quorum && yes * 4 >= attend * 3;
}

/// 共和國的存檔狀態；laws 是已通過修憲案的位元遮罩。
class RepublicState {
  bool album = false, citizen = false;
  double hold = 0, billWait = 0, trialWait = 0;
  int campaign = 0, laws = 0, caseNo = 0, right = 0;
  // 不存檔
  Vote? vote;
  (Case, bool, int)? ruling;

  J toJson() => {
    'own': album ? 1 : 0, 'hold': hold, 'cit': citizen ? 1 : 0, 'sup': campaign, 'laws': laws, //
    'bill': billWait, 'trial': trialWait, 'q': caseNo, 'right': right,
  };
  void load(J j) {
    album = _i(j['own'], 0, 1, 0) == 1;
    citizen = _i(j['cit'], 0, 1, 0) == 1;
    hold = max(0, _d(j['hold'], 0));
    billWait = max(0, _d(j['bill'], 0));
    trialWait = max(0, _d(j['trial'], 0));
    campaign = _i(j['sup'], 0, 6, 0);
    laws = _i(j['laws'], 0, 255, 0);
    caseNo = _i(j['q'], 0, 1 << 30, 0);
    right = _i(j['right'], 0, 1 << 30, 0);
  }
}

class Doll {
  Doll(J j)
    : id = j['id'] as String,
      name = j['n'] as String,
      animal = j['k'] as String,
      role = j['r'] as String,
      bio = j['bio'] as String,
      skill = j['sk'] as String,
      skillText = j['sd'] as String,
      atk = (j['atk'] as num).toDouble(),
      hp = (j['hp'] as num).toDouble(),
      speed = (j['sp'] as num).toDouble(),
      cost = (j['cost'] as num).toDouble(),
      cooldown = (j['cd'] as num).toDouble(),
      likes = j['like'] as int,
      say = List<String>.from(j['say'] as List),
      chat = List<String>.from(j['chat'] as List),
      stories = [for (final s in j['st'] as List) Story(s as J)];
  final String id, name, animal, role, bio, skill, skillText;
  final double atk, hp, speed, cost, cooldown;
  final int likes;
  final List<String> say, chat;
  final List<Story> stories;
}

class Story {
  Story(J j)
    : title = j['t'] as String,
      lines = List<String>.from(j['l'] as List),
      choices = [for (final c in j['c'] as List) Choice(c[0] as String, c[1] as String, c[2] as String)];
  final String title;
  final List<String> lines;
  final List<Choice> choices;
}

class Choice {
  const Choice(this.text, this.kind, this.reply);
  final String text, kind, reply;
}

class Furniture {
  Furniture(J j)
    : id = j['id'] as String,
      name = j['n'] as String,
      effect = j['d'] as String,
      note = j['e'] as String,
      cost = (j['c'] as num).toDouble();
  final String id, name, effect, note;
  final double cost;
}

/// 敲門事件；選項順序是（文字、結果、獎勵種類）。
class Visit {
  Visit(J j)
    : title = j['t'] as String,
      text = j['l'] as String,
      choices = [for (final c in j['c'] as List) Choice(c[0] as String, c[2] as String, c[1] as String)];
  final String title, text;
  final List<Choice> choices;
}

class Wish {
  const Wish(this.text, this.goal, this.reward);
  final String text;
  final int goal, reward;
}

const jobNames = {'patrol': '夜巡', 'sew': '縫紉', 'rest': '休息'};

/// 單一娃娃的存檔狀態與戰鬥中的暫時狀態。
class DollState {
  int lv = 1, ch = 0, brave = 0, kind = 0, fav = 0;
  String job = 'patrol';
  String? pre;
  double mood = 90, love = 0, talk = 0;
  // 不存檔
  double hp = 0, timer = 0, cd = 0, down = 0;

  J toJson() => {
    'lv': lv, 'job': job, 'mood': mood, 'love': love, 'ch': ch, 'brave': brave, //
    'kind': kind, 'talk': talk, 'fav': fav, 'pre': ?pre,
  };
  void load(J j) {
    lv = _i(j['lv'], 1, 99999, 1);
    ch = _i(j['ch'], 0, 3, 0);
    brave = _i(j['brave'], 0, 99, 0);
    kind = _i(j['kind'], 0, 99, 0);
    fav = _i(j['fav'], 0, 1, 0);
    mood = _d(j['mood'], 90).clamp(0, 100);
    love = max(0, _d(j['love'], 0));
    talk = max(0, _d(j['talk'], 0));
    job = jobNames.containsKey(j['job']) ? j['job'] as String : 'patrol';
    pre = job == 'rest' && (j['pre'] == 'patrol' || j['pre'] == 'sew') ? j['pre'] as String : null;
  }
}

double _d(Object? v, double or) => v is num && v.isFinite ? v.toDouble() : or;
int _i(Object? v, int lo, int hi, int or) => v is num && v.isFinite ? v.floor().clamp(lo, hi) : or;

class Foe {
  Foe(this.kind, this.boss, this.name, this.max) : hp = max;
  final int kind;
  final bool boss;
  final String name;
  final double max;
  double hp, timer = 1.6;
  int count = 0;
}

class Away {
  const Away(this.seconds, this.gold, this.thread);
  final double seconds, gold, thread;
}

class Game {
  Game(this.c, {Random? random}) : rng = random ?? Random() {
    fresh();
  }
  final Content c;
  final Random rng;

  /// 畫面掛上的回呼：飄字（對象、文字、樣式 n/h/k）、攻擊動作、對話泡泡。
  void Function(String who, String text, String style)? onPop;
  void Function(String who)? onMove;
  void Function(String who, String text)? onSay;

  late String you;
  late double gold, thread, ev;
  late int room, best, kill, wind, wish, mul;
  late bool auto, shift, autoLevel;
  late Map<String, int> n, h;
  late Map<String, DollState> d;
  late RepublicState rep;
  DateTime savedAt = DateTime.now();

  Foe? foe;
  double wait = .3, stuck = 0, bossTime = 0, _autoT = 0, _sayT = 6;
  final Map<String, double> buff = {};

  bool on(String b) => (buff[b] ?? 0) > 0;
  Doll doll(String id) => c.dolls.firstWhere((x) => x.id == id);

  void fresh() {
    you = '師傅';
    gold = 0;
    thread = 5;
    ev = 40;
    room = best = 1;
    kill = wind = wish = 0;
    mul = 1;
    auto = shift = true;
    autoLevel = false;
    n = {'chat': 0, 'furn': 0, 'gift': 0, 'story': 0, 'event': 0, 'kill': 0};
    h = {for (final f in c.house) f.id: 0};
    d = {for (final x in c.dolls) x.id: DollState()};
    rep = RepublicState();
    startRun();
  }

  void startRun() {
    for (final x in c.dolls) {
      final s = d[x.id]!;
      s
        ..hp = maxHp(x.id)
        ..timer = rng.nextDouble() * x.speed
        ..cd = 5 + rng.nextDouble() * 6
        ..down = 0;
    }
    foe = null;
    wait = .3;
    stuck = 0;
    buff.clear();
  }

  /* ---------- 存檔 ---------- */
  J toJson(DateTime now) => {
    'v': 1, 'you': you, 'gold': gold, 'thread': thread, 'room': room, 'max': best, 'kill': kill, //
    'wind': wind, 'w': wish, 'ev': ev, 't': now.millisecondsSinceEpoch, 'auto': auto, 'shift': shift,
    'lvl': autoLevel, 'mul': mul, 'n': n, 'h': h, 'rep': rep.toJson(), 'd': {for (final e in d.entries) e.key: e.value.toJson()},
  };

  bool load(Object? o) {
    if (o is! J || o['v'] != 1 || o['d'] is! J) return false;
    fresh();
    final name = o['you'];
    if (name is String && name.trim().isNotEmpty) you = name;
    gold = max(0, _d(o['gold'], 0));
    thread = max(0, _d(o['thread'], 5));
    ev = _d(o['ev'], 40);
    best = _i(o['max'], 1, 9999, 1);
    room = _i(o['room'], 1, best, 1);
    kill = _i(o['kill'], 0, 7, 0);
    wind = _i(o['wind'], 0, 1 << 40, 0);
    wish = _i(o['w'], 0, c.wishes.length, 0);
    mul = const [0, 1, 10].contains(o['mul']) ? o['mul'] as int : 1;
    auto = o['auto'] != false;
    shift = o['shift'] != false;
    autoLevel = o['lvl'] == true;
    savedAt = DateTime.fromMillisecondsSinceEpoch(_i(o['t'], 0, 1 << 52, DateTime.now().millisecondsSinceEpoch));
    for (final k in n.keys.toList()) {
      n[k] = _i(o['n'] is J ? o['n'][k] : null, 0, 1 << 52, 0);
    }
    for (final k in h.keys.toList()) {
      h[k] = _i(o['h'] is J ? o['h'][k] : null, 0, 9999, 0);
    }
    if (o['rep'] case final J r) rep.load(r);
    for (final e in d.entries) {
      final v = o['d'][e.key];
      if (v is J) e.value.load(v);
    }
    startRun();
    return true;
  }

  String exportCode(DateTime now) => base64Encode(utf8.encode(jsonEncode(toJson(now))));
  bool importCode(String code) {
    try {
      return load(jsonDecode(utf8.decode(base64Decode(code.replaceAll(RegExp(r'\s'), '')))));
    } on FormatException {
      return false;
    }
  }

  /* ---------- 數值 ---------- */
  double get windBonus => 1 + wind * .1;
  static double grow(int l) => l * pow(2, l ~/ 25).toDouble();
  String heart(String id) {
    final s = d[id]!;
    return s.ch < 3 ? '' : (s.brave >= s.kind ? '勇敢的心' : '溫柔的心');
  }

  double _mood(DollState s) => .7 + .4 * s.mood / 100;
  double atk(String id, {bool plain = false}) {
    final s = d[id]!;
    return doll(id).atk *
        grow(s.lv) *
        _mood(s) *
        (1 + s.love * .004) *
        (1 + h['rack']! * .15) *
        law('atk') *
        windBonus *
        (heart(id) == '勇敢的心' ? 1.5 : 1) *
        (!plain && on('ma') ? 1.8 : 1);
  }

  double maxHp(String id) {
    final s = d[id]!;
    return doll(id).hp *
        grow(s.lv) *
        (1 + s.love * .004) *
        (1 + h['quilt']! * .18) *
        law('hp') *
        windBonus *
        (heart(id) == '溫柔的心' ? 1.5 : 1);
  }

  double cost(String id, [int k = 1]) => doll(id).cost * pow(1.1, d[id]!.lv - 1) * (pow(1.1, k) - 1) / .1;
  int quantity(String id) =>
      mul > 0 ? mul : max(1, (log(1 + gold * .1 / (doll(id).cost * pow(1.1, d[id]!.lv - 1))) / log(1.1)).floor());
  int furnitureCost(Furniture f) => (f.cost * pow(1.55, h[f.id]!)).ceil();
  int get giftCost => 5 + best ~/ 3;
  static bool isBoss(int r) => r % 5 == 0;
  static int area(int r) => (r - 1) ~/ 5 % 5;
  static double foeHp(int r) => 45 * pow(1.42, r - 1) * (isBoss(r) ? 6 : 1).toDouble();
  double foeGold(int r) =>
      5 * pow(1.26, r - 1) * (isBoss(r) ? 8 : 1) * (1 + h['fire']! * .2) * law('gold') * (rep.citizen ? 1.1 : 1) * windBonus;
  double sewRate(String id) {
    final s = d[id]!;
    return s.job == 'sew' ? .045 * (1 + s.lv / 40) * _mood(s) * (1 + h['sew']! * .25) * law('thread') : 0;
  }

  List<Doll> get team => [
    for (final x in c.dolls)
      if (d[x.id]!.job == 'patrol') x,
  ];
  int get windGain => best < 20 ? 0 : pow((best - 15) / 3, 1.5).floor();
  static const need = [15, 50, 110];
  bool storyReady(String id) => d[id]!.ch < 3 && d[id]!.love >= need[d[id]!.ch];

  int wishProgress(int i) {
    final v = switch (i) {
      0 => d['xie']!.lv,
      1 || 3 || 9 || 13 || 16 => best,
      2 => n['chat']!,
      4 || 10 => n['furn']!,
      5 => n['gift']!,
      6 || 12 || 15 => n['story']!,
      7 => d.values.map((s) => s.lv).reduce(min),
      8 => n['event']!,
      11 => wind,
      14 => n['kill']!,
      17 => rep.citizen ? 1 : 0,
      18 => lawCount,
      19 => rep.right,
      _ => 0,
    };
    return min(v, c.wishes[i].goal);
  }

  /* ---------- 戰鬥 ---------- */
  void _spawn() {
    final b = isBoss(room), k = area(room);
    foe = Foe(k, b, c.foes[k][b ? 1 : 0], foeHp(room));
    bossTime = b ? 40 : 0;
  }

  void _hit(double v, [String style = 'n']) {
    final f = foe;
    if (f == null) return;
    f.hp -= v;
    onPop?.call('foe', fmt(max(1, v)), style);
    if (f.hp <= 0) _die(f);
  }

  void _die(Foe f) {
    gold += foeGold(room) * (on('zhe') ? 2 : 1);
    n['kill'] = n['kill']! + 1;
    kill++;
    if (f.boss) thread += 4 + room ~/ 2;
    foe = null;
    wait = .7;
    if (f.boss || kill >= 8) {
      kill = 0;
      if (stuck <= 0) {
        room++;
        best = max(best, room);
        for (final x in team) {
          d[x.id]!.hp = max(d[x.id]!.hp, maxHp(x.id) * .6);
        }
      }
    }
  }

  void _healAll() {
    for (final x in c.dolls) {
      d[x.id]!
        ..hp = maxHp(x.id)
        ..down = 0;
    }
  }

  void _retreat() {
    room = max(1, room - 1);
    if (isBoss(room)) room = max(1, room - 1);
    kill = 0;
    stuck = 60;
    foe = null;
    wait = 1.5;
    _healAll();
    if (team.isNotEmpty) onSay?.call(team.first.id, '先撤退！等等再來。');
  }

  void retry() {
    stuck = 0;
    kill = 0;
    room = min(best, room + (isBoss(room + 1) ? 1 : 2));
    _healAll();
    _spawn();
  }

  bool cast(String id) {
    final s = d[id]!, x = doll(id);
    if (s.cd > 0 || s.down > 0 || s.job != 'patrol' || foe == null) return false;
    s.cd = x.cooldown;
    onPop?.call(id, x.skill, 'h');
    onMove?.call(id);
    switch (id) {
      case 'rong':
        buff['rong'] = 6;
      case 'ma':
        buff['ma'] = 8;
      case 'xie':
        _hit(atk(id) * 9, 'k');
      case 'zhe':
        buff['zhe'] = 8;
        _hit(atk(id) * 5, 'k');
      case 'li':
        for (final o in team) {
          final t = d[o.id]!;
          t.down = 0;
          t.hp = min(maxHp(o.id), t.hp + maxHp(o.id) * .45);
        }
    }
    return true;
  }

  void poke() {
    if (foe != null) _hit(team.fold(0.0, (a, x) => a + atk(x.id)) * .15);
  }

  void _hurt(String id, double v) {
    final s = d[id]!;
    s.hp -= v * (on('rong') ? .3 : 1);
    if (s.hp <= 0) {
      s.hp = 0;
      s.down = 14;
    }
  }

  bool _wantsSkill(String id) => switch (id) {
    'li' => team.any((o) => d[o.id]!.down > 0 || d[o.id]!.hp < maxHp(o.id) * .5),
    'rong' => team.any((o) => d[o.id]!.hp < maxHp(o.id) * .7),
    _ => true,
  };

  void step(double dt) {
    buff.updateAll((_, v) => v - dt);
    if (stuck > 0) stuck -= dt;
    ev -= dt;
    _years(dt);
    for (final x in c.dolls) {
      final s = d[x.id]!, m = maxHp(x.id);
      s.cd -= dt;
      s.talk = max(0, s.talk - dt);
      if (s.job == 'rest') {
        s.mood = min(100, s.mood + dt * .7 * (1 + h['crib']! * .3) * law('rest'));
        s.hp = min(m, s.hp + m * .05 * dt);
      } else {
        s.mood = max(0, s.mood - dt * (s.job == 'sew' ? .05 : .07));
        s.love += dt * .01;
      }
      thread += sewRate(x.id) * dt;
      if (s.job == 'sew') s.hp = m;
      if (shift) {
        if (s.job != 'rest' && s.mood < 20 && team.length > (s.job == 'patrol' ? 4 : 0)) {
          s.pre = s.job;
          s.job = 'rest';
        } else if (s.job == 'rest' && s.pre != null && s.mood >= 95) {
          s.job = s.pre!;
          s.pre = null;
        }
      }
      if (s.down > 0) {
        s.down -= dt;
        if (s.down <= 0) {
          s.down = 0;
          s.hp = m * .5;
        }
      } else {
        s.hp = min(m, s.hp + m * .004 * dt);
      }
    }
    if (autoLevel && wind > 0 && (_autoT += dt) > .5) {
      _autoT = 0;
      for (var i = 0; i < 20 && buy(cheapest, 1); i++) {}
    }
    if ((_sayT -= dt) < 0) {
      _sayT = 9 + rng.nextDouble() * 7;
      if (team.isNotEmpty) {
        final x = team[rng.nextInt(team.length)];
        onSay?.call(x.id, x.say[rng.nextInt(x.say.length)]);
      }
    }
    _fight(dt);
  }

  String get cheapest => c.dolls.map((x) => x.id).reduce((a, b) => cost(b) < cost(a) ? b : a);

  void _fight(double dt) {
    final t = team;
    if (t.isEmpty) {
      foe?.hp = foe!.max;
      return;
    }
    if (foe == null) {
      if ((wait -= dt) <= 0) _spawn();
      return;
    }
    for (final x in t) {
      final s = d[x.id]!;
      if (s.down > 0) continue;
      if (auto && s.cd <= 0 && _wantsSkill(x.id)) cast(x.id);
      if (foe == null) return;
      if ((s.timer -= dt) > 0) continue;
      s.timer += x.speed;
      onMove?.call(x.id);
      if (x.id == 'li') {
        final o = t
            .where((o) => d[o.id]!.down <= 0)
            .map((o) => o.id)
            .reduce((a, b) => d[b]!.hp / maxHp(b) < d[a]!.hp / maxHp(a) ? b : a);
        if (d[o]!.hp < maxHp(o) * .95) {
          final v = maxHp('li') * .12;
          d[o]!.hp = min(maxHp(o), d[o]!.hp + v);
          onPop?.call(o, '+${fmt(v)}', 'h');
        }
      }
      final crit = rng.nextDouble() < (x.id == 'zhe' ? .25 : .08);
      _hit(atk(x.id) * (crit ? 2.2 : 1), crit ? 'k' : 'n');
      if (foe == null) return;
    }
    final f = foe!;
    if ((f.timer -= dt) <= 0) {
      f.timer += 1.8;
      f.count++;
      onMove?.call('foe');
      final a = 7 * pow(1.265, room - 1) * (f.boss ? 1.7 : 1.0);
      final up = ['rong', 'xie', 'ma', 'zhe', 'li'].where((i) => d[i]!.job == 'patrol' && d[i]!.down <= 0).toList();
      if (f.boss && f.count % 3 == 0) {
        for (final i in up) {
          _hurt(i, a * .45);
        }
      } else if (up.isNotEmpty) {
        _hurt(up.first, a);
        onPop?.call(up.first, '-${fmt(a * (on('rong') ? .3 : 1))}', 'n');
      }
      if (t.every((x) => d[x.id]!.down > 0)) return _retreat();
    }
    if (f.boss && (bossTime -= dt) <= 0) _retreat();
  }

  /// 離線（或 App 在背景）期間的收益。
  Away away(double sec) {
    _years(max(0, sec));
    final t = min(max(0.0, sec), (8 + h['box']! * 2) * 3600.0);
    var g = 0.0, th = 0.0;
    if (team.isNotEmpty) {
      final r = isBoss(room) ? max(1, room - 1) : room;
      final dps = team.fold(0.0, (a, x) => a + atk(x.id, plain: true) / x.speed);
      g = t / (foeHp(r) / dps + 1.2) * foeGold(r) * .5;
    }
    for (final e in d.entries) {
      th += sewRate(e.key) * t * .6;
      e.value.talk = max(0, e.value.talk - max(0, sec));
      if (e.value.job == 'rest') e.value.mood = 100;
    }
    gold += g;
    thread += th;
    ev -= t;
    return Away(t, g, th);
  }

  /* ---------- 操作 ---------- */
  bool buy(String id, int k) {
    final p = cost(id, k), s = d[id]!;
    if (gold < p) return false;
    final f = s.hp / maxHp(id);
    gold -= p;
    s.lv += k;
    s.hp = maxHp(id) * f;
    return true;
  }

  void setJob(String id, String job) => d[id]!
    ..pre = null
    ..job = job;

  String? chat(String id, [String? previous]) {
    final s = d[id]!;
    if (s.talk > 0) return null;
    final lines = doll(id).chat.where((l) => l != previous).toList();
    s.talk = 45;
    s.love += 4;
    s.mood = min(100, s.mood + 8);
    n['chat'] = n['chat']! + 1;
    return lines[rng.nextInt(lines.length)];
  }

  String? gift(String id, int g) {
    if (thread < giftCost) return null;
    thread -= giftCost;
    n['gift'] = n['gift']! + 1;
    final s = d[id]!, x = doll(id), hit = x.likes == g;
    s.love += hit ? 14 : 5;
    s.mood = min(100, s.mood + (hit ? 30 : 12));
    if (hit) s.fav = 1;
    return hit ? '${x.name}盯著${c.gifts[g]}看了好久，然後小心地藏進懷裡。「{你}怎麼知道的？」（親密度 +14）' : '${x.name}收下了${c.gifts[g]}。「謝謝，我會好好用的。」（親密度 +5）';
  }

  void finishStory(String id, Choice pick) {
    final s = d[id]!;
    if (!storyReady(id)) return;
    pick.kind == 'brave' ? s.brave++ : s.kind++;
    s.ch++;
    s.mood = 100;
    n['story'] = n['story']! + 1;
    thread += 10;
  }

  bool furnish(Furniture f) {
    final p = furnitureCost(f);
    if (thread < p) return false;
    thread -= p;
    h[f.id] = h[f.id]! + 1;
    n['furn'] = n['furn']! + 1;
    return true;
  }

  bool claim() {
    if (wish >= c.wishes.length || wishProgress(wish) < c.wishes[wish].goal) return false;
    thread += c.wishes[wish++].reward;
    return true;
  }

  /* ---------- 共和國 ---------- */
  /// 遊戲裡的一年是 30 分鐘，離線也會計算。
  static const year = 1800.0, albumPrice = 300;
  bool _law(int i) => rep.laws >> i & 1 == 1;
  List<Bill> get laws => [
    for (final (i, b) in c.republic.bills.indexed)
      if (_law(i)) b,
  ];
  int get lawCount => laws.length;
  double law(String kind) => 1 + laws.where((b) => b.kind == kind).fold(0.0, (a, b) => a + b.value);
  int get _nextBill => [for (var i = 0; i < c.republic.bills.length; i++) i].firstWhere((i) => !_law(i), orElse: () => -1);
  Bill? get nextBill => _nextBill < 0 ? null : c.republic.bills[_nextBill];
  double get support => min(.95, .52 + min(.12, d.values.fold(0.0, (a, s) => a + s.love) / 5000) + .07 * rep.campaign);
  int get billCost => (15 * pow(1.35, lawCount)).ceil();
  double get campaignCost => foeGold(isBoss(best) ? best - 1 : best) * 25;
  bool get canNaturalize => rep.album && !rep.citizen && rep.hold >= 2 * year;
  bool get canCampaign => rep.citizen && rep.campaign < 6 && gold >= campaignCost;
  bool get canPropose => rep.citizen && nextBill != null && rep.billWait <= 0 && thread >= billCost;
  Case get currentCase => c.republic.cases[rep.caseNo % c.republic.cases.length];

  void _years(double t) {
    if (rep.album && !rep.citizen) rep.hold = min(2 * year, rep.hold + t);
    rep.billWait = max(0, rep.billWait - t);
    rep.trialWait = max(0, rep.trialWait - t);
  }

  bool buyAlbum() {
    if (rep.album || gold < albumPrice) return false;
    gold -= albumPrice;
    return rep.album = true;
  }

  bool naturalize() => canNaturalize && (rep.citizen = true);

  bool campaign() {
    if (!canCampaign) return false;
    gold -= campaignCost;
    rep.campaign++;
    return true;
  }

  Vote? propose() {
    if (!canPropose) return null;
    final i = _nextBill, p = support, show = min(.97, .74 + .04 * rep.campaign);
    thread -= billCost;
    var attend = 0, yes = 0;
    for (var k = 0; k < 200; k++) {
      if (rng.nextDouble() >= show) continue;
      attend++;
      if (rng.nextDouble() < p) yes++;
    }
    final v = rep.vote = Vote(c.republic.bills[i], attend, yes);
    if (v.passed) {
      rep.laws |= 1 << i;
      rep.campaign = 0;
      rep.billWait = 120;
    } else {
      rep.campaign = min(6, rep.campaign + 1);
      rep.billWait = 40;
    }
    return v;
  }

  void judge(bool unconstitutional) {
    if (rep.trialWait > 0) return;
    final q = currentCase, ok = q.unconstitutional == unconstitutional, got = ok ? 5 + best ~/ 2 : 1;
    thread += got;
    if (ok) rep.right++;
    rep.ruling = (q, ok, got);
    rep.caseNo++;
    rep.trialWait = 90;
  }

  int rewind() {
    final w = windGain;
    if (w == 0) return 0;
    wind += w;
    gold = 0;
    room = best = 1;
    kill = 0;
    for (final s in d.values) {
      s.lv = 1;
    }
    startRun();
    return w;
  }

  String answer(Choice pick) {
    ev = 200;
    n['event'] = n['event']! + 1;
    switch (pick.kind) {
      case 'gold':
        final g = foeGold(isBoss(best) ? best - 1 : best) * 40;
        gold += g;
        return '得到 ${fmt(g)} 鈕扣';
      case 'thread':
        thread += 8 + best;
        return '得到 ${8 + best} 絲線';
      case 'love':
        for (final s in d.values) {
          s.love += 5;
        }
        return '全員親密度 +5';
      default:
        for (final s in d.values) {
          s.mood = 100;
        }
        return '全員心情回滿';
    }
  }
}

String fmt(num v) {
  if (v < 1e4) {
    return v.floor().toString().replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');
  }
  const u = ['萬', '億', '兆', '京', '垓', '秭', '穰'];
  var x = v.toDouble(), i = -1;
  while (x >= 1e4 && i < u.length - 1) {
    x /= 1e4;
    i++;
  }
  return x >= 1e4 ? v.toDouble().toStringAsExponential(2) : '${x.toStringAsFixed(x < 100 ? 2 : 0)}${u[i]}';
}
