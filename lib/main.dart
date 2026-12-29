import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'home.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Huninn'], await rootBundle.loadString('assets/OFL.txt'));
  });
  final content = Content.parse(await rootBundle.loadString('assets/game.json'));
  runApp(DollApp(session: Session(Game(content), await SharedPreferences.getInstance())));
}

/// 把遊戲核心接上時鐘與存檔。
class Session extends ChangeNotifier {
  Session(this.game, this.prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        if (game.load(jsonDecode(raw))) _catchUp(DateTime.now().difference(game.savedAt));
      } on FormatException {
        // 存檔損毀：從頭開始，不讓 App 打不開。
      }
    }
  }
  static const _key = 'midnight-dolls-v1';
  final Game game;
  final SharedPreferences prefs;
  Timer? _timer;
  DateTime _last = DateTime.now();
  double _lag = 0, _saveIn = 5;

  /// 等著顯示的「歡迎回來」。
  Away? welcome;

  void start() {
    _last = DateTime.now();
    _timer ??= Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now(), gap = now.difference(_last);
    _last = now;
    if (gap.isNegative) return;
    if (gap.inSeconds >= 5) {
      _catchUp(gap); // 從背景回來
    } else {
      final dt = gap.inMicroseconds / 1e6;
      for (_lag += dt; _lag >= .1; _lag -= .1) {
        game.step(.1);
      }
      if ((_saveIn -= dt) <= 0) save();
    }
    notifyListeners();
  }

  void _catchUp(Duration gap) {
    if (gap.inSeconds < 5) return;
    final a = game.away(gap.inSeconds.toDouble());
    if (gap.inSeconds > 90) welcome = a;
  }

  /// 執行一個操作後立刻更新畫面。
  void act(void Function() f) {
    f();
    notifyListeners();
  }

  Future<void> save() {
    _saveIn = 5;
    return prefs.setString(_key, jsonEncode(game.toJson(DateTime.now())));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class DollApp extends StatelessWidget {
  const DollApp({super.key, required this.session});
  final Session session;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '午夜娃娃屋',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: Home(session: session),
  );
}
