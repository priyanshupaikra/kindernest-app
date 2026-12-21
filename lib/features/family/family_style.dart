import 'package:flutter/material.dart';

/// Warm, kid-friendly look for the parent app (cream canvas, deep-purple ink,
/// chunky rounded cards with a soft bottom edge, Nunito type).
class K {
  static const bg = Color(0xFFFFF7EC);
  static const ink = Color(0xFF2A2150);
  static const muted = Color(0xFF5B5675);
  static const purple = Color(0xFF5B21B6);
  static const lilac = Color(0xFFEDE3FF);
  static const yellow = Color(0xFFFEE8A8);
  static const sun = Color(0xFFFFC93C);
  static const coral = Color(0xFFFF7A59);
  static const mint = Color(0xFF3CC9A0);
  static const edge = Color(0xFFE9DFC8);
  static const font = 'Nunito';

  static TextStyle h1() => const TextStyle(fontFamily: font, fontSize: 20, fontWeight: FontWeight.w800, color: ink, height: 1.15);
  static TextStyle h2() => const TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w800, color: ink);
  static TextStyle body([Color c = muted]) => TextStyle(fontFamily: font, fontSize: 12, color: c, height: 1.3);
  static TextStyle strong([double s = 13]) => TextStyle(fontFamily: font, fontSize: s, fontWeight: FontWeight.w800, color: ink);

  static ThemeData theme(ThemeData base) => base.copyWith(
        brightness: Brightness.light,
        scaffoldBackgroundColor: bg,
        textTheme: base.textTheme.apply(fontFamily: font, bodyColor: ink, displayColor: ink),
        primaryTextTheme: base.primaryTextTheme.apply(fontFamily: font),
      );
}

/// White rounded card with a soft bottom edge.
class KCard extends StatelessWidget {
  const KCard({super.key, required this.child, this.color = Colors.white, this.padding = const EdgeInsets.all(14), this.dashed = false, this.onTap});
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final bool dashed;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: dashed ? Colors.transparent : color,
        borderRadius: BorderRadius.circular(20),
        border: dashed ? Border.all(color: const Color(0xFFD9CCA6), width: 1.5) : null,
        boxShadow: dashed ? null : const [BoxShadow(color: K.edge, offset: Offset(0, 2))],
      ),
      child: child,
    );
    return onTap == null ? box : GestureDetector(onTap: onTap, child: box);
  }
}

/// Solid purple pill button (full width optional).
class KButton extends StatelessWidget {
  const KButton(this.label, {super.key, this.onTap, this.expand = true, this.outline = false, this.small = false});
  final String label;
  final VoidCallback? onTap;
  final bool expand, outline, small;
  @override
  Widget build(BuildContext context) {
    final h = small ? 34.0 : 42.0;
    final child = Container(
      height: h,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
      decoration: BoxDecoration(
        color: outline ? Colors.transparent : K.purple,
        border: outline ? Border.all(color: K.purple, width: 1.8) : null,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(fontFamily: K.font, fontSize: small ? 12 : 13.5, fontWeight: FontWeight.w800, color: outline ? K.purple : Colors.white)),
    );
    return Opacity(
      opacity: onTap == null ? .55 : 1,
      child: GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: expand ? SizedBox(width: double.infinity, child: child) : child),
    );
  }
}

class KTag extends StatelessWidget {
  const KTag(this.text, {super.key, this.bg = K.lilac, this.fg = K.purple, this.center = false});
  final String text;
  final Color bg, fg;
  final bool center;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, textAlign: center ? TextAlign.center : null, style: TextStyle(fontFamily: K.font, fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
      );
}

class KAvatar extends StatelessWidget {
  const KAvatar(this.name, {super.key, this.size = 40, this.bg = K.lilac, this.fg = K.purple, this.round = false});
  final String name;
  final double size;
  final Color bg, fg;
  final bool round;
  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final t = parts.isEmpty ? '?' : parts.length == 1 ? parts[0][0] : '${parts[0][0]}${parts[1][0]}';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(round ? size : size * .32)),
      child: Text(t.toUpperCase(), style: TextStyle(fontFamily: K.font, fontSize: size * .38, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}
