import 'package:flutter/material.dart';

const kInk = Color(0xFF54283A), kPink = Color(0xFFFFE1E6), kRose = Color(0xFFFFB9C8), kPale = Color(0xFFFFFAF8);
const kCard = Color(0xFFFFF3F1), kAccent = Color(0xFFC23A63), kPlum = Color(0xFF8A3553), kMood = Color(0xFFE8587C);
const kOff = Color(0xFFF3D3D8), kLine = Color(0xFFEAB4BB), kMint = Color(0xFF48D3C6);

ThemeData appTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Huninn',
  scaffoldBackgroundColor: kPink,
  colorScheme: ColorScheme.fromSeed(seedColor: kAccent, primary: kAccent, surface: kPale, onSurface: kInk),
  textTheme: const TextTheme(
    titleLarge: TextStyle(fontSize: 26, height: 1.25, color: kInk, fontWeight: FontWeight.w400),
    titleMedium: TextStyle(fontSize: 19, height: 1.35, color: kInk, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 16, height: 1.5, color: kInk),
    bodySmall: TextStyle(fontSize: 14, height: 1.45, color: kInk),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      backgroundColor: kAccent,
      foregroundColor: Colors.white,
      disabledBackgroundColor: kOff,
      disabledForegroundColor: const Color(0xFF7A4A5A),
      textStyle: const TextStyle(fontFamily: 'Huninn', fontSize: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  ),
);

/// 次要按鈕；[on] 表示目前選中。
class SoftButton extends StatelessWidget {
  const SoftButton(this.text, {super.key, this.on = false, this.onTap});
  final String text;
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(backgroundColor: on ? kPlum : kPink, foregroundColor: on ? Colors.white : kInk),
      child: Text(text),
    ),
  );
}

class Meter extends StatelessWidget {
  const Meter(this.value, {super.key, this.color = kMood, this.back = kOff, this.height = 6});
  final double value, height;
  final Color color, back;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: LinearProgressIndicator(value: value.clamp(0, 1), minHeight: height, color: color, backgroundColor: back),
  );
}

Future<T?> showCard<T>(BuildContext context, String title, List<Widget> children, {bool dismiss = true}) => showDialog<T>(
  context: context,
  barrierDismissible: dismiss,
  barrierColor: const Color(0xA08A3553),
  builder: (c) => Dialog(
    backgroundColor: kPale,
    insetPadding: const EdgeInsets.all(20),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    ),
  ),
);
