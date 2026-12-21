import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../widgets/shell.dart';
import 'admin_data.dart';
import 'views/admissions_view.dart';
import 'views/billing_view.dart';
import 'views/broadcast_view.dart';
import 'views/calendar_view.dart';
import 'views/chats_view.dart';
import 'views/enquiry_view.dart';
import 'views/gateway_view.dart';
import 'views/operations_views.dart';
import 'views/overview_view.dart';
import 'views/parents_view.dart';
import 'views/rooms_view.dart';
import 'views/settings_view.dart';
import 'views/staff_view.dart';
import 'views/students_view.dart';
import 'views/subscription_view.dart';

final _mySchoolOpenProvider = StateProvider<bool>((_) => true);

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(adminViewProvider);
    void go(String v) => ref.read(adminViewProvider.notifier).state = v;

    const homeItem = NavItem('overview', 'Home', Icons.home_outlined);
    // Same grouping as the web: "My school" holds the school-record screens.
    const mySchool = [
      NavItem('students', 'Students', Icons.child_care_outlined),
      NavItem('parents', 'Parents', Icons.family_restroom_outlined),
      NavItem('rooms', 'Classes', Icons.meeting_room_outlined),
      NavItem('staff', 'Teachers', Icons.badge_outlined),
      NavItem('calendar', 'Calendar', Icons.calendar_month_outlined),
      NavItem('schedules', 'Schedules', Icons.schedule_outlined),
      NavItem('menus', 'Menus', Icons.restaurant_menu_outlined),
    ];
    const mainItems = [
      NavItem('chats', 'Messages', Icons.forum_outlined),
      NavItem('announcements', 'Broadcast', Icons.campaign_outlined),
      NavItem('billing', 'Fee Collect', Icons.receipt_long_outlined),
      NavItem('expenses', 'Expenses', Icons.account_balance_wallet_outlined),
      NavItem('paperwork', 'Paperwork', Icons.folder_outlined),
      NavItem('admissions', 'Enquiry', Icons.person_add_alt_1_outlined),
      NavItem('subscription', 'Subscription', Icons.workspace_premium_outlined),
      NavItem('export', 'Export', Icons.picture_as_pdf_outlined),
    ];
    int? n(AsyncValue<List<J>> v) => v.maybeWhen(data: (l) => l.length, orElse: () => null);
    final students = ref.watch(adminStudentsProvider);
    final counts = <String, int?>{
      'students': n(students),
      'parents': students.maybeWhen(data: (l) => l.fold<int>(0, (a, s) => a + ((s['parents'] as List?)?.length ?? 0)), orElse: () => null),
      'rooms': n(ref.watch(adminRoomsProvider)),
      'staff': n(ref.watch(adminStaffProvider)),
      'billing': n(ref.watch(adminInvoicesProvider)),
      'admissions': n(ref.watch(adminInquiriesProvider)),
    };
    final mySchoolOpen = ref.watch(_mySchoolOpenProvider);

    final body = switch (view) {
      'students' => const AdminStudentsView(),
      'parents' => const AdminParentsView(),
      'rooms' => const AdminRoomsView(),
      'staff' => const AdminStaffView(),
      'calendar' => const AdminCalendarView(),
      'schedules' => const AdminSchedulesView(),
      'menus' => const AdminMenusView(),
      'settings' => const AdminSettingsView(),
      'enquiry' => const AdminEnquiryView(),
      'export' => const AdminExportView(),
      'chats' => const AdminChatsView(),
      'announcements' => const AdminBroadcastView(),
      'billing' => const AdminBillingView(),
      'expenses' => const AdminExpensesView(),
      'paperwork' => const AdminPaperworkView(),
      'admissions' => const AdminAdmissionsView(),
      'subscription' => const AdminSubscriptionView(),
      'gateways' => const AdminGatewayView(),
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
        onOpenAcademySettings: () => go('settings'),
        searchHint: view == 'students'
            ? 'Search students...'
            : view == 'parents'
                ? 'Search parents...'
                : view == 'staff'
                    ? 'Search teachers...'
                    : view == 'billing'
                        ? 'Search invoices...'
                        : view == 'chats'
                            ? 'Search chats...'
                            : 'Search...',
        onSearch: const {'students', 'parents', 'staff', 'billing', 'chats'}.contains(view)
            ? (v) => ref.read(adminSearchProvider.notifier).state = v
            : null,
        leftTitle: 'Menu',
        flush: view == 'chats',
        fullBleed: view == 'chats',
        leftRail: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(builder: (ctx) {
              final g = ctx.g;
              Widget item(NavItem i, {bool sub = false}) => Padding(
                    padding: EdgeInsets.only(left: sub ? 22 : 0),
                    child: RailItem(
                      item: i,
                      active: view == i.id,
                      trailing: counts[i.id] == null
                          ? null
                          : Text('${counts[i.id]}', style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: view == i.id ? Colors.white70 : g.muted)),
                      onTap: () {
                        Navigator.pop(ctx);
                        go(i.id);
                      },
                    ),
                  );
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      go('admissions');
                    },
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: g.elevated, border: Border.all(color: g.border), borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add, size: 18, color: g.text),
                        const SizedBox(width: 8),
                        Text('New Inquiry', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: g.text)),
                      ]),
                    ),
                  ),
                ),
                item(homeItem),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => ref.read(_mySchoolOpenProvider.notifier).state = !ref.read(_mySchoolOpenProvider),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      Icon(Icons.school_outlined, size: 18, color: g.text),
                      const SizedBox(width: 10),
                      Expanded(child: Text('My school', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: g.text))),
                      Icon(mySchoolOpen ? Icons.expand_less : Icons.expand_more, size: 20, color: g.muted),
                    ]),
                  ),
                ),
                if (mySchoolOpen) for (final i in mySchool) item(i, sub: true),
                for (final i in mainItems) item(i),
              ]);
            }),
          ],
        ),
        body: body,
      ),
    );
  }
}
