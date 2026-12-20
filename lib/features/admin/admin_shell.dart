import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../widgets/shell.dart';
import 'admin_data.dart';
import 'views/billing_view.dart';
import 'views/chats_view.dart';
import 'views/learning_view.dart';
import 'views/overview_view.dart';
import 'views/rooms_view.dart';
import 'views/staff_view.dart';
import 'views/students_view.dart';
import 'views/subscription_view.dart';

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(adminViewProvider);
    void go(String v) => ref.read(adminViewProvider.notifier).state = v;

    const navItems = [
      NavItem('overview', 'Overview', Icons.dashboard_outlined),
      NavItem('students', 'Students & Parents', Icons.child_care_outlined),
      NavItem('rooms', 'Classes', Icons.meeting_room_outlined),
      NavItem('staff', 'Teachers', Icons.badge_outlined),
      NavItem('learning', 'Learning', Icons.menu_book_outlined),
      NavItem('billing', 'Fees & Invoices', Icons.receipt_long_outlined),
      NavItem('subscription', 'Subscription', Icons.workspace_premium_outlined),
      NavItem('chats', 'Messaging', Icons.forum_outlined),
    ];

    final body = switch (view) {
      'students' => const AdminStudentsView(),
      'rooms' => const AdminRoomsView(),
      'staff' => const AdminStaffView(),
      'learning' => const AdminLearningView(),
      'billing' => const AdminBillingView(),
      'subscription' => const AdminSubscriptionView(),
      'chats' => const AdminChatsView(),
      _ => const AdminOverviewView(),
    };

    return PopScope(
      canPop: view == 'overview',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(adminViewProvider.notifier).state = 'overview';
      },
      child: NotebookShell(
        portalName: 'Admin Portal',
        roleBadge: 'Admin',
        searchHint: view == 'students'
            ? 'Search students...'
            : view == 'staff'
                ? 'Search teachers...'
                : view == 'billing'
                    ? 'Search invoices...'
                    : view == 'chats'
                        ? 'Search chats...'
                        : 'Search...',
        onSearch: view == 'overview'
            ? null
            : (v) => ref.read(adminSearchProvider.notifier).state = v,
        leftTitle: 'Administration',
        flush: view == 'chats',
        fullBleed: view == 'chats',
        leftRail: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in navItems)
              Builder(
                builder: (ctx) => RailItem(
                  item: item,
                  active: view == item.id,
                  trailing: item.id == 'overview'
                      ? null
                      : const Icon(Icons.chevron_right, size: 18),
                  onTap: () {
                    Navigator.pop(ctx);
                    go(item.id);
                  },
                ),
              ),
          ],
        ),
        body: body,
      ),
    );
  }
}
