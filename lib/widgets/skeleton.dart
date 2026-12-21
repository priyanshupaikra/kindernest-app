import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Shimmering placeholder blocks used instead of spinners while data loads.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final base = g.dark ? const Color(0xFF2A2833) : const Color(0xFFEDE9FE);
    final hi = g.dark ? const Color(0xFF3A3746) : const Color(0xFFF8F6FF);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          colors: [base, hi, base],
          stops: const [.1, .5, .9],
          begin: Alignment(-1.5 + 3 * _c.value, 0),
          end: Alignment(-0.5 + 3 * _c.value, 0),
        ).createShader(r),
        child: child,
      ),
    );
  }
}

/// A plain rounded block (colored by [Shimmer]).
class SkBox extends StatelessWidget {
  const SkBox({super.key, this.width, this.height = 14, this.radius = 10, this.circle = false});
  final double? width;
  final double height, radius;
  final bool circle;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      );
}

/// Header + stacked card placeholders.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5, this.banner = true});
  final int count;
  final bool banner;
  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
        if (banner) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              SkBox(width: 140, height: 24, radius: 8),
              SkBox(width: 108, height: 34, radius: 999),
            ],
          ),
          const SizedBox(height: 14),
        ],
        for (var i = 0; i < count; i++) ...[
          const SkBox(height: 76, radius: 20),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}

/// Matches the Admin Overview layout (2-col row + Pending Dues + summary cards).
class SkeletonOverview extends StatelessWidget {
  const SkeletonOverview({super.key});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: const [
                Expanded(child: SkBox(height: 104, radius: 22)),
                SizedBox(width: 12),
                Expanded(child: SkBox(height: 104, radius: 22)),
              ],
            ),
            const SizedBox(height: 12),
            const SkBox(height: 104, radius: 22),
            const SizedBox(height: 16),
            const SkBox(height: 96, radius: 22),
            const SizedBox(height: 16),
            const SkBox(height: 140, radius: 22),
            const SizedBox(height: 16),
            const SkBox(height: 120, radius: 22),
          ],
        ),
      );
}

/// Small inline block of text-line placeholders (replaces thin progress bars).
class SkeletonLines extends StatelessWidget {
  const SkeletonLines({super.key, this.lines = 3});
  final int lines;
  @override
  Widget build(BuildContext context) => Shimmer(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < lines; i++)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: SkBox(height: 12, width: i == lines - 1 ? 140 : double.infinity)),
        ]),
      );
}

/// Chat-bubble placeholders.
class SkeletonChat extends StatelessWidget {
  const SkeletonChat({super.key});
  @override
  Widget build(BuildContext context) {
    Widget b(bool mine, double w) => Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(padding: const EdgeInsets.only(bottom: 10), child: SkBox(width: w, height: 42, radius: 12)),
        );
    return Shimmer(
      child: ListView(physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.all(12), children: [
        b(false, 200), b(true, 150), b(false, 240), b(false, 120), b(true, 220), b(true, 130),
      ]),
    );
  }
}

/// Avatar + two lines rows (thread lists, rosters).
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({super.key, this.count = 5});
  final int count;
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView(physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                const SkBox(width: 40, height: 40, circle: true),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                  SkBox(height: 12, width: 160),
                  SizedBox(height: 8),
                  SkBox(height: 10),
                ])),
              ]),
            ),
        ]),
      );
}

/// Two-column photo grid placeholders.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: GridView.count(
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          padding: const EdgeInsets.all(16),
          children: [for (var i = 0; i < 6; i++) const SkBox(radius: 16, height: 150)],
        ),
      );
}
