import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/providers.dart';
import 'core/session.dart';
import 'features/auth/login_screen.dart';
import 'features/admin/admin_shell.dart';
import 'features/family/family_shell.dart';
import 'features/teacher/teacher_shell.dart';

String _home(AppRole r) => switch (r) {
      AppRole.admin => '/admin',
      AppRole.teacher => '/teacher',
      AppRole.parent => '/family',
      _ => '/login',
    };

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.read(authStateProvider);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!auth.loaded) return loc == '/splash' ? null : '/splash';
      final s = auth.session;
      if (s == null) return loc == '/login' ? null : '/login';
      final home = _home(s.appRole);
      if (loc == '/splash' || loc == '/login') return home;
      if (!loc.startsWith(home)) return home; // role isolation
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const _Splash()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/admin', builder: (_, __) => const AdminShell()),
      GoRoute(path: '/teacher', builder: (_, __) => const TeacherShell()),
      GoRoute(path: '/family', builder: (_, __) => const FamilyShell()),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Image.asset('assets/logo.png', width: 96)),
      );
}
