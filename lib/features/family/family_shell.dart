import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../widgets/celebration_modal.dart';
import '../../widgets/common.dart';
import 'family_profile.dart';
import 'family_style.dart';
import 'family_data.dart';
import 'tabs/billing_tab.dart';
import 'tabs/chat_tab.dart';
import 'tabs/feed_tab.dart';
import 'tabs/learning_tab.dart';
import 'tabs/weekly_schedule_tab.dart';
import 'tabs/media_tab.dart';
import 'tabs/notes_tab.dart';
import 'tabs/pickups_tab.dart';

const _menu = [
  ('feed', 'Daily Feed', Icons.dynamic_feed),
  ('media', 'Photos & Videos', Icons.photo_library_outlined),
  ('billing', 'Fees & Payments', Icons.account_balance_wallet_outlined),
  ('chat', 'Messages', Icons.forum_outlined),
  ('safety', 'Parent Notes', Icons.note_alt_outlined),
  ('pickups', 'Pickups', Icons.shield_outlined),
  ('learning', 'Menu & Plan', Icons.menu_book_outlined),
  ('schedule', 'Weekly Schedule', Icons.calendar_month_outlined),
];

final familyTabProvider = StateProvider<String>((_) => 'feed');
final familySearchProvider = StateProvider<String>((_) => '');
final _birthdayShownProvider = StateProvider<String?>((_) => null);

bool _isBirthdayToday(dynamic dobRaw) {
  final s = '$dobRaw'.trim();
  if (s.isEmpty) return false;
  final d = DateTime.tryParse(s);
  if (d == null) return false;
  final now = DateTime.now();
  return d.month == now.month && d.day == now.day;
}

String statusLabel(String? s, bool has) => switch (s) {
      'CHECK_IN' || 'TRANSFER_IN' => 'In Class',
      'CHECK_OUT' => 'Checked Out',
      'ABSENT' => 'Absent',
      _ => has ? 'Not Checked In' : '—',
    };

class FamilyShell extends ConsumerWidget {
  const FamilyShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(familyTabProvider);
    final session = ref.watch(authStateProvider).session!;
    final kids = ref.watch(childrenProvider);
    final child = kids.maybeWhen(data: (l) => l.isEmpty ? null : l.first, orElse: () => null);
    final name = child == null ? '' : '${child['first_name']} ${child['last_name'] ?? ''}'.trim();
    final school = session.orgName.isNotEmpty ? session.orgName : (session.branchName.isNotEmpty ? session.branchName : 'Play School');

    final body = switch (tab) {
      'chat' => ChatTab(child: child),
      'billing' => const BillingTab(),
      'pickups' => PickupsTab(child: child),
      'safety' => NotesTab(child: child),
      'media' => const MediaTab(),
      'learning' => const LearningTab(),
      'schedule' => const WeeklyScheduleTab(),
      _ => FeedTab(child: child),
    };

    final childId = '${child?['student_id'] ?? ''}';
    final isBday = child != null && _isBirthdayToday(child['dob']);
    if (isBday && ref.watch(_birthdayShownProvider) != childId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(_birthdayShownProvider) == childId) return;
        ref.read(_birthdayShownProvider.notifier).state = childId;
        showCelebrationModal(
          context,
          birthday: true,
          title: 'Happy Birthday,\n$name!',
          subText: "Today is your kid's birthday!",
          highlightText: 'Wishing $name a joyful year ahead',
          buttonLabel: 'Celebrate!',
        );
      });
    }

    return Theme(
      data: K.theme(Theme.of(context)),
      child: PopScope(
        canPop: tab == 'feed',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) ref.read(familyTabProvider.notifier).state = 'feed';
        },
        child: Scaffold(
          backgroundColor: K.bg,
          drawer: _SideMenu(
            tab: tab,
            name: name.isEmpty ? (kids.isLoading ? 'Loading child…' : 'No linked child') : name,
            room: child?['room'] == null ? 'Unassigned' : '${child!['room']}${child['class_code'] != null ? ' (${child['class_code']})' : ''}',
            status: statusLabel(child?['status'] as String?, child != null),
            relation: switch (session.parentRelation) { 'FATHER' => 'Father', 'MOTHER' => 'Mother', _ => 'Guardian' },
            allergens: List<String>.from((child?['allergens'] as List?) ?? const []),
            onPick: (t) => ref.read(familyTabProvider.notifier).state = t,
          ),
          body: SafeArea(
            bottom: false,
            child: Column(children: [
              if (ref.watch(returnSessionProvider) != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  color: K.lilac,
                  child: Row(children: [
                    const Icon(Icons.visibility_outlined, size: 16, color: K.purple),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Viewing as ${session.fullName.isNotEmpty ? session.fullName : 'Parent'}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: K.font, fontSize: 12, fontWeight: FontWeight.w700, color: K.purple))),
                    TextButton(
                      onPressed: () => ref.read(authControllerProvider).exitImpersonation(),
                      child: const Text('Return to Admin', style: TextStyle(fontFamily: K.font, fontSize: 12, fontWeight: FontWeight.w800, color: K.purple)),
                    ),
                  ]),
                ),
              _Header(school: school, parent: session.fullName, relation: session.parentRelation, onAvatar: () => showFamilyProfile(context)),
              Expanded(child: body),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.school, required this.parent, required this.relation, required this.onAvatar});
  final String school, parent;
  final String? relation;
  final VoidCallback onAvatar;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 20, 8),
        child: Row(children: [
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu_rounded, color: K.ink, size: 28),
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: K.purple, borderRadius: BorderRadius.circular(14)),
            child: Text(school.isEmpty ? 'K' : school[0].toUpperCase(), style: const TextStyle(fontFamily: K.font, color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(school, maxLines: 1, overflow: TextOverflow.ellipsis, style: K.strong(16)),
              const Text('LEARN · PLAY · GROW', style: TextStyle(fontFamily: K.font, fontSize: 10, letterSpacing: 2.2, fontWeight: FontWeight.w800, color: K.muted)),
            ]),
          ),
          GestureDetector(onTap: onAvatar, child: KAvatar(parent, size: 34, bg: K.sun, fg: K.ink, round: true)),
        ]),
      );
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.tab, required this.name, required this.room, required this.status, required this.relation, required this.allergens, required this.onPick});
  final String tab, name, room, status, relation;
  final List<String> allergens;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => Drawer(
        backgroundColor: K.bg,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Row(children: [
                Expanded(child: Text('My children', style: K.h2())),
                KTag(status, bg: const Color(0xFFD7F4EA), fg: const Color(0xFF065F46)),
              ]),
            ),
            KCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: K.strong(15)),
                const SizedBox(height: 4),
                Text('$room · $relation', style: K.body()),
                if (allergens.isNotEmpty) ...[const SizedBox(height: 8), AllergyBadge(allergens.join(', '))],
              ]),
            ),
            const SizedBox(height: 14),
            for (final m in _menu)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.pop(context);
                  onPick(m.$1);
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(color: tab == m.$1 ? K.lilac : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    Icon(m.$3, color: tab == m.$1 ? K.purple : K.muted),
                    const SizedBox(width: 14),
                    Text(m.$2, style: TextStyle(fontFamily: K.font, fontSize: 13, fontWeight: FontWeight.w800, color: tab == m.$1 ? K.purple : K.ink)),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
