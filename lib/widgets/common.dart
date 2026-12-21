import 'package:flutter/material.dart';
import 'skeleton.dart';
import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Renders an AsyncValue with consistent loading / error (+retry) states.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.builder, this.onRetry, this.skeleton});
  final Widget? skeleton;
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => value.when(
        // Keep showing the current data while a background refresh runs (no skeleton flash).
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        data: builder,
        loading: () => skeleton ?? const SkeletonList(),
        error: (e, _) => ErrorView(error: e, onRetry: onRetry),
      );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final msg = error is ApiError ? (error as ApiError).message : '$error';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off, size: 36, color: context.g.muted),
          const SizedBox(height: 10),
          Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            PillButton(label: 'Retry', onTap: onRetry, small: true),
          ],
        ]),
      ),
    );
  }
}

/// Dashed-border empty card ("No updates yet").
class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: g.elevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: g.border),
      ),
      child: Column(children: [
        Icon(icon, size: 32, color: g.muted),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: g.muted)),
          ),
      ]),
    );
  }
}

/// `bg-gemini-pill` button: purple gradient, fully rounded.
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, this.onTap, this.icon, this.small = false, this.expand = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool small, expand;
  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Opacity(
      opacity: off ? .5 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20, vertical: small ? 8 : 13),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[Icon(icon, size: 15, color: Colors.white), const SizedBox(width: 6)],
                  Text(label,
                      style: TextStyle(color: Colors.white, fontSize: small ? 12 : 14, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter pill: active = gradient, inactive = bordered surface.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.icon, required this.active, required this.onTap});
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: active ? G.pillGradient : null,
          color: active ? null : g.surface,
          border: active ? null : Border.all(color: g.border),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: active ? Colors.white : g.muted),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.white : g.muted)),
        ]),
      ),
    );
  }
}

/// `rounded-3xl border bg-gemini-elevated` card.
class GCard extends StatelessWidget {
  const GCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.gradient, this.color});
  final Widget child;
  final EdgeInsets padding;
  final Gradient? gradient;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? g.elevated) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: g.border),
        boxShadow: gradient != null ? g.cardShadow : null,
      ),
      child: child,
    );
  }
}

/// Hero banner (`hero-banner-gradient`) with a bold title.
class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key, required this.title, this.trailing, this.subtitle, this.rounded = true, this.bordered = true, this.compact = false});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool rounded, bordered, compact;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: rounded ? 24 : 20, vertical: compact ? 4 : (rounded ? 24 : 14)),
      decoration: BoxDecoration(
        gradient: g.heroGradient,
        borderRadius: rounded ? BorderRadius.circular(24) : null,
        border: !bordered
            ? null
            : rounded
            ? Border.all(color: g.border.withValues(alpha: .6))
            : Border(bottom: BorderSide(color: g.border)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 12,
        spacing: 12,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                style: TextStyle(
                    fontSize: rounded ? 24 : 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                    color: g.dark ? Colors.white : const Color(0xFF1E293B))),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(subtitle!, style: TextStyle(fontSize: 12, color: g.muted)),
              ),
          ]),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.kind, required this.label, required this.value, this.sub, this.icon});
  final String kind; // purple | green | amber
  final String label, value;
  final String? sub;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return GCard(
      gradient: g.statGradient(kind),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: g.muted)),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
            if (sub != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(sub!, style: TextStyle(fontSize: 11, color: g.muted)),
              ),
          ]),
        ),
        if (icon != null) Icon(icon, size: 28, color: g.primary),
      ]),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 40});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.g.hover, shape: BoxShape.circle),
        child: Text(initials(name),
            style: TextStyle(color: context.g.primary, fontWeight: FontWeight.w700, fontSize: size * .36)),
      );
}

/// Non-dismissible allergy chip (#DC2626) — AGENTS.md rule 4. Never add a close action.
class AllergyBadge extends StatelessWidget {
  const AllergyBadge(this.label, {super.key, this.prefix = 'Allergy: '});
  final String label;
  final String prefix;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: G.allergy, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.warning_rounded, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
              child: Text('$prefix$label',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500))),
        ]),
      );
}

class StatusDot extends StatelessWidget {
  const StatusDot(this.color, {super.key});
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// Centered date separator pill (font-mono 11px).
class DatePill extends StatelessWidget {
  const DatePill(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(
            color: context.g.surface,
            border: Border.all(color: context.g.border),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(text,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: context.g.muted, fontFamily: 'monospace')),
        ),
      );
}

void toast(BuildContext c, String m, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.warning_rounded : Icons.check_circle, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(m, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500))),
      ]),
      backgroundColor: error ? const Color(0xFFDC2626) : const Color(0xFF059669),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ));
}

List<Map<String, dynamic>> asList(dynamic v) =>
    (v as List? ?? const []).map((e) => Map<String, dynamic>.from(e)).toList();
