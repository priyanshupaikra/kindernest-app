import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/providers.dart';
import 'core/theme.dart';
import 'router.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: XorbayApp()));
}

class XorbayApp extends ConsumerStatefulWidget {
  const XorbayApp({super.key});
  @override
  ConsumerState<XorbayApp> createState() => _XorbayAppState();
}

class _XorbayAppState extends ConsumerState<XorbayApp> with WidgetsBindingObserver {
  late final AuthState _auth = ref.read(authStateProvider);

  void _syncRealtime() {
    final rt = ref.read(realtimeProvider);
    if (_auth.session != null) {
      rt.start();
    } else {
      rt.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth.addListener(_syncRealtime);
    ref.read(authControllerProvider).restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_syncRealtime);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _auth.session != null) {
      ref.read(realtimeProvider).reconnectNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Kindernest',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(false),
      darkTheme: buildTheme(true),
      themeMode: ref.watch(darkModeProvider) ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark, // Android
            statusBarBrightness: dark ? Brightness.dark : Brightness.light, // iOS
            systemNavigationBarColor: dark ? const Color(0xFF131314) : Colors.white,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          child: child!,
        );
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
