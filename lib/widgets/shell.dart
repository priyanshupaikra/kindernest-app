import 'skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/format.dart';
import '../core/api.dart' show ApiError;
import '../core/providers.dart';
import '../core/theme.dart';
import 'common.dart';

class NavItem {
  const NavItem(this.id, this.label, this.icon);
  final String id, label;
  final IconData icon;
}

class QuickAction {
  const QuickAction(this.label, this.icon, this.onTap, {this.color});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
}

final meProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return Map<String, dynamic>.from(await ref.read(apiProvider).get('/me'));
});

final teacherRoomNamesProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  final role = ref.read(authStateProvider).session?.role;
  if (role != 'TEACHER' && role != 'STAFF') return [];
  final r = await ref.read(apiProvider).get('/teacher/rooms');
  return [for (final x in asList(r['rooms'])) '${x['name']}'];
});

final broadcastsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  try {
    final r = await ref.read(apiProvider).get('/broadcasts');
    return asList(r['broadcasts']);
  } catch (_) {
    return [];
  }
});

/// Mobile layout of the web NotebookShell: sticky header, search pill,
/// two drawer pills, and a rounded bordered main canvas.
class NotebookShell extends ConsumerStatefulWidget {
  const NotebookShell({
    super.key,
    required this.portalName,
    required this.roleBadge,
    required this.body,
    this.searchHint,
    this.search = '',
    this.onSearch,
    this.leftTitle = 'Menu',
    this.leftRail,
    this.rightTitle = 'Quick Actions',
    this.rightBanner,
    this.actions = const [],
    this.flush = false,
    this.fullBleed = false,
    this.extraHeader,
    this.onOpenAcademySettings,
  });
  final String portalName, roleBadge;
  final Widget body;
  final String? searchHint;
  final String search;
  final ValueChanged<String>? onSearch;
  final String leftTitle, rightTitle;
  final Widget? leftRail, rightBanner, extraHeader;
  final List<QuickAction> actions;
  final bool flush, fullBleed;
  final VoidCallback? onOpenAcademySettings;

  @override
  ConsumerState<NotebookShell> createState() => _NotebookShellState();
}

class _NotebookShellState extends ConsumerState<NotebookShell> {
  final _key = GlobalKey<ScaffoldState>();
  bool _planReadOnly = false;
  int _seatsUsed = 0;
  int _seatLimit = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        final r = await ref.read(apiProvider).get('/subscription/status');
        if (!mounted) return;
        setState(() {
          _planReadOnly = r['read_only'] == true;
          _seatsUsed = (r['seats_used'] as num?)?.toInt() ?? 0;
          _seatLimit = (r['seat_limit'] as num?)?.toInt() ?? 0;
        });
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = context.g;
    final s = ref.watch(authStateProvider).session!;
    final dark = ref.watch(darkModeProvider);
    final bcs = ref.watch(broadcastsProvider).maybeWhen(data: (d) => d, orElse: () => <Map<String, dynamic>>[]);
    final returnSession = ref.watch(returnSessionProvider);
    final hasRight = widget.actions.isNotEmpty || widget.rightBanner != null;
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      key: _key,
      backgroundColor: g.bg,
      drawer: widget.leftRail == null
          ? null
          : _Drawer(title: widget.leftTitle, left: true, child: widget.leftRail!),
      endDrawer: !hasRight
          ? null
          : _Drawer(
              title: widget.rightTitle,
              left: false,
              child: Column(children: [
                if (widget.rightBanner != null) widget.rightBanner!,
                const SizedBox(height: 10),
                for (final a in widget.actions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.pop(context);
                        a.onTap();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: g.elevated,
                          border: Border.all(color: g.border),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(children: [
                          Icon(a.icon, size: 18, color: a.color ?? g.primary),
                          const SizedBox(width: 12),
                          Text(a.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
      body: Stack(children: [
        Column(children: [
          // ---- Header (h-16, border-b, elevated) ----
          Container(
            height: 64 + topInset,
            padding: EdgeInsets.fromLTRB(12, topInset, 12, 0),
            decoration: BoxDecoration(color: g.bg),
            child: Row(children: [
              if (widget.leftRail != null) ...[
                _IconBtn(Icons.menu, () => _key.currentState?.openDrawer()),
                const SizedBox(width: 2),
              ],
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: g.primary, borderRadius: BorderRadius.circular(14)),
                child: Text(
                  (s.orgName.isNotEmpty ? s.orgName : widget.portalName)[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.branchName.isNotEmpty ? s.orgName : widget.portalName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.15)),
                  Text('LEARN · PLAY · GROW',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 2, color: g.muted)),
                ]),
              ),
              _IconBtn(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  () => ref.read(darkModeProvider.notifier).toggle()),
              Stack(children: [
                _IconBtn(Icons.notifications_outlined, () => _showBell(context, bcs)),
                if (bcs.isNotEmpty)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Color(0xFFF43F5E), shape: BoxShape.circle),
                      child: Text(bcs.length > 9 ? '9+' : '${bcs.length}',
                          style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => _showAccount(context, s.fullName),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0xFFFFC93C), shape: BoxShape.circle),
                  child: Text(initials(s.fullName),
                      style: const TextStyle(color: Color(0xFF2A2150), fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
          if (widget.extraHeader != null) widget.extraHeader!,
          // ---- Search pill + drawer pills ----
          if (widget.onSearch != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(children: [
                if (widget.onSearch != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: g.surfaceAlt,
                      border: Border.all(color: g.border),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(children: [
                      Icon(Icons.search, size: 18, color: g.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          onChanged: widget.onSearch,
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            hintText: widget.searchHint ?? 'Search...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
          // ---- Main canvas ----
          Expanded(
            child: Container(
              color: g.bg,
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: Column(
                  children: [
                    if (returnSession != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: g.primary.withValues(alpha: .12),
                          border: Border(bottom: BorderSide(color: g.primary.withValues(alpha: .3))),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.visibility_outlined, size: 15, color: g.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Viewing as ${s.fullName.isNotEmpty ? s.fullName : s.role}',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: g.primary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: () => ref.read(authControllerProvider).exitImpersonation(),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('Return to Admin', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: g.primary)),
                            ),
                          ],
                        ),
                      ),
                    if (_planReadOnly && s.role != 'HQ_SUPER_ADMIN')
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: G.warning.withValues(alpha: .15),
                          border: Border(bottom: BorderSide(color: G.warning.withValues(alpha: .35))),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lock_outline, size: 15, color: G.warning),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Plan Expired — Read-Only Mode. Editing is closed until renewed.',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: G.warning),
                              ),
                            ),
                            if (_seatLimit > 0)
                              Text(
                                '$_seatsUsed/$_seatLimit',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: G.warning),
                              ),
                          ],
                        ),
                      ),
                    Expanded(child: widget.body),
                  ],
                ),
              ),
            ),
          ),
        ]),
        if (hasRight)
          Positioned(
            right: 0,
            top: topInset + 84,
            child: _EdgeHandle(left: false, onTap: () => _key.currentState?.openEndDrawer()),
          ),
        ]),
    );
  }

  void _showBell(BuildContext context, List<Map<String, dynamic>> bcs) {
    final g = context.g;
    showModalBottomSheet(
      context: context,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Notifications', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: g.muted)),
            const SizedBox(height: 8),
            if (bcs.isEmpty)
              Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(child: Text('No announcements yet.', style: TextStyle(fontSize: 12, color: g.muted))))
            else
              for (final b in bcs.take(6))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${b['title'] ?? 'Announcement'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    Text('${b['body'] ?? ''}', style: TextStyle(fontSize: 12, color: g.muted)),
                  ]),
                ),
          ]),
        ),
      ),
    );
  }

  void _showAccount(BuildContext context, String name) {
    final g = context.g;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: g.elevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Consumer(builder: (ctx, ref, _) {
        final me = ref.watch(meProvider);
        final rooms = ref.watch(teacherRoomNamesProvider).maybeWhen(data: (d) => d, orElse: () => <String>[]);
        final m = me.maybeWhen(data: (d) => d, orElse: () => <String, dynamic>{});
        final user = m['user'] is Map ? Map<String, dynamic>.from(m['user']) : <String, dynamic>{};
        final role = '${m['role'] ?? ''}';
        final roleLabel = switch (role) { 'TEACHER' => 'Teacher', 'STAFF' => 'Staff', 'PARENT' => 'Parent', _ => widget.roleBadge };
        final rel = m['parent_relation'];

        Future<void> editField(String label, String key, String current, TextInputType kb) async {
          final c = TextEditingController(text: current);
          final saved = await showDialog<String>(
            context: ctx,
            builder: (dCtx) => AlertDialog(
              title: Text('Edit $label'),
              content: TextField(
                controller: c,
                keyboardType: kb,
                autofocus: true,
                decoration: InputDecoration(hintText: label),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(dCtx, c.text.trim()), child: const Text('Save')),
              ],
            ),
          );
          if (saved == null || saved.isEmpty || saved == current) return;
          try {
            await ref.read(apiProvider).patch('/me', {key: saved});
            ref.invalidate(meProvider);
            if (ctx.mounted) toast(ctx, '$label updated.');
          } on ApiError catch (e) {
            if (ctx.mounted) toast(ctx, e.message, error: true);
          } catch (_) {
            if (ctx.mounted) toast(ctx, 'Unable to update $label.', error: true);
          }
        }

        Widget row(IconData icon, String label, String? value, {VoidCallback? onEdit}) =>
            (value == null || value.isEmpty) && onEdit == null
                ? const SizedBox()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(color: g.surface, borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Icon(icon, size: 18, color: g.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(label, style: TextStyle(fontSize: 11, color: g.muted)),
                            Text((value == null || value.isEmpty) ? 'Not set' : value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                        if (onEdit != null)
                          IconButton(
                            icon: Icon(Icons.edit_outlined, size: 18, color: g.primary),
                            onPressed: onEdit,
                            tooltip: 'Edit $label',
                          ),
                      ]),
                    ),
                  );

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: Column(children: [
                    Avatar('${user['fullName'] ?? name}', size: 64),
                    const SizedBox(height: 10),
                    Text('${user['fullName'] ?? name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                      decoration: BoxDecoration(gradient: G.pillGradient, borderRadius: BorderRadius.circular(999)),
                      child: Text(roleLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white)),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                if (me.isLoading) const Padding(padding: EdgeInsets.only(bottom: 10), child: SkeletonLines(lines: 3)),
                row(
                  Icons.mail_outline,
                  'Email',
                  user['email'] as String?,
                  onEdit: () => editField('Email', 'email', '${user['email'] ?? ''}', TextInputType.emailAddress),
                ),
                row(
                  Icons.call_outlined,
                  'Phone',
                  user['phone'] as String?,
                  onEdit: () => editField('Phone', 'phone', '${user['phone'] ?? ''}', TextInputType.phone),
                ),
                row(Icons.school_outlined, 'School', m['organization_name'] as String?),
                row(Icons.location_on_outlined, 'Branch', m['branch_name'] as String?),
                if (role == 'TEACHER' || role == 'STAFF') row(Icons.meeting_room_outlined, 'Assigned rooms', rooms.isEmpty ? null : rooms.join(', ')),
                if (role == 'PARENT' && rel != null) row(Icons.family_restroom, 'Relation', '${'$rel'[0]}${'$rel'.substring(1).toLowerCase()}'),
                if (widget.onOpenAcademySettings != null) ...[
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onOpenAcademySettings!();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: g.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: g.border),
                      ),
                      child: Row(children: [
                        Icon(Icons.settings_outlined, size: 18, color: g.primary),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('Academy Settings', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        ),
                        Icon(Icons.chevron_right, size: 18, color: g.muted),
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                PillButton(
                  label: 'Sign out',
                  icon: Icons.logout,
                  expand: true,
                  onTap: () {
                    Navigator.pop(ctx);
                    ref.read(authControllerProvider).logout();
                  },
                ),
              ]),
            ),
          ),
        );
      }),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 20, color: context.g.muted)),
      );
}

/// Slim tab stuck to the screen edge, just under the top bar:
/// ">" on the left opens the left menu, "<" on the right opens the right menu.
class _EdgeHandle extends StatelessWidget {
  const _EdgeHandle({required this.left, required this.onTap});
  final bool left;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 26,
        height: 56,
        decoration: BoxDecoration(
          gradient: G.pillGradient,
          borderRadius: BorderRadius.horizontal(
            left: left ? Radius.zero : const Radius.circular(16),
            right: left ? const Radius.circular(16) : Radius.zero,
          ),
          boxShadow: g.cardShadow,
        ),
        child: Icon(left ? Icons.chevron_right : Icons.chevron_left, color: Colors.white, size: 22),
      ),
    );
  }
}

class _Drawer extends StatelessWidget {
  const _Drawer({required this.title, required this.left, required this.child});
  final String title;
  final bool left;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Drawer(
      backgroundColor: g.surface,
      width: (MediaQuery.of(context).size.width * .86).clamp(280.0, 400.0),
      shape: RoundedRectangleBorder(
        borderRadius: left
            ? const BorderRadius.horizontal(right: Radius.circular(28))
            : const BorderRadius.horizontal(left: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
              InkResponse(onTap: () => Navigator.pop(context), child: Icon(Icons.close, color: g.muted)),
            ]),
            const SizedBox(height: 14),
            Expanded(child: SingleChildScrollView(child: child)),
          ]),
        ),
      ),
    );
  }
}

/// Left-rail nav row: active = pill gradient, else plain.
class RailItem extends StatelessWidget {
  const RailItem({super.key, required this.item, required this.active, required this.onTap, this.trailing});
  final NavItem item;
  final bool active;
  final VoidCallback onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final g = context.g;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            gradient: active ? G.pillGradient : null,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(children: [
            Icon(item.icon, size: 18, color: active ? Colors.white : g.text),
            const SizedBox(width: 10),
            Expanded(
              child: Text(item.label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                      color: active ? Colors.white : g.text)),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}
