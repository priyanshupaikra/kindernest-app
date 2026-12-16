import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/shell.dart';
import 'family_data.dart';
import 'tabs/billing_tab.dart';
import 'tabs/chat_tab.dart';
import 'tabs/feed_tab.dart';
import 'tabs/learning_tab.dart';
import 'tabs/media_tab.dart';
import 'tabs/notes_tab.dart';
import 'tabs/pickups_tab.dart';

const familyNav = [
  NavItem('feed', 'Daily Feed', Icons.dynamic_feed),
  NavItem('media', 'Photos & Videos', Icons.photo_library_outlined),
  NavItem('billing', 'Fees & Payments', Icons.account_balance_wallet_outlined),
  NavItem('chat', 'Messages', Icons.forum_outlined),
  NavItem('safety', 'Parent Notes', Icons.note_alt_outlined),
  NavItem('pickups', 'Pickups', Icons.shield_outlined),
  NavItem('learning', 'Menu & Plan', Icons.menu_book_outlined),
];

final familyTabProvider = StateProvider<String>((_) => 'feed');
final familySearchProvider = StateProvider<String>((_) => '');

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
    final g = context.g;
    final tab = ref.watch(familyTabProvider);
    final session = ref.watch(authStateProvider).session!;
    final kids = ref.watch(childrenProvider);
    final child = kids.maybeWhen(
        data: (l) => l.isEmpty ? null : l.first, orElse: () => null);
    final name = child == null
        ? (kids.isLoading ? 'Loading child…' : 'No linked child')
        : '${child['first_name']} ${child['last_name'] ?? ''}'.trim();
    final room = child?['room'] == null
        ? 'Unassigned'
        : '${child!['room']}${child['class_code'] != null ? ' (${child['class_code']})' : ''}';
    final status = statusLabel(child?['status'] as String?, child != null);
    final allergens =
        List<String>.from((child?['allergens'] as List?) ?? const []);
    final rel = switch (session.parentRelation) {
      'FATHER' => 'Father',
      'MOTHER' => 'Mother',
      _ => 'Guardian'
    };
    void go(String t) => ref.read(familyTabProvider.notifier).state = t;

    final body = switch (tab) {
      'feed' => FeedTab(child: child),
      'media' => const MediaTab(),
      'billing' => const BillingTab(),
      'chat' => ChatTab(child: child),
      'safety' => NotesTab(child: child),
      'pickups' => PickupsTab(child: child),
      _ => const LearningTab(),
    };

    return PopScope(
        canPop: tab == 'feed',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) ref.read(familyTabProvider.notifier).state = 'feed';
        },
        child: NotebookShell(
          portalName: 'Family Portal',
          roleBadge: 'Parent',
          leftTitle: 'My Children',
          flush: tab == 'chat' || tab == 'feed',
          fullBleed: tab != 'feed',
          leftRail:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: g.elevated, borderRadius: BorderRadius.circular(16)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500))),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(
                          color: g.dark
                              ? const Color(0xFF022C22)
                              : const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(status,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: g.dark
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFF065F46))),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('$room · $rel',
                        style: TextStyle(fontSize: 12, color: g.muted)),
                    if (allergens.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      AllergyBadge(allergens.join(', '))
                    ],
                  ]),
            ),
            const SizedBox(height: 16),
            for (final n in familyNav)
              Builder(
                  builder: (ctx) => RailItem(
                      item: n,
                      active: tab == n.id,
                      onTap: () {
                        Navigator.pop(ctx);
                        go(n.id);
                      })),
          ]),
          body: body,
        ));
  }
}
