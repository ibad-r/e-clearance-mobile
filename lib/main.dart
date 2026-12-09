import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'core/routes.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppState _state = AppState();
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _ready = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
    _restoreSession();
  }

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  /// Checks a saved login token with the server while showing the branded splash.
  Future<void> _restoreSession() async {
    final minSplash = _isWidgetTest
        ? Future<void>.value()
        : Future<void>.delayed(const Duration(milliseconds: 1400));
    try {
      await Future.wait([
        _state.restoreSession().timeout(const Duration(seconds: 20)),
        minSplash,
      ]);
    } catch (_) {
      // The saved session could not be confirmed (no network, server down).
      // Start from the role selection screen instead of guessing.
      try {
        await _state.logout();
      } catch (_) {}
      await minSplash;
    }
    if (!mounted) return;
    _state.sessionExpired = false;
    setState(() => _ready = true);
  }

  /// When the server says the token has expired, return to role selection.
  void _onStateChanged() {
    if (!_state.sessionExpired) return;
    _state.sessionExpired = false;
    if (!_ready) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.roleSelection,
        (route) => false,
      );
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Your session has expired. Please log in again.'),
        ),
      );
    });
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _state.removeListener(_onStateChanged);
    _state.dispose();
    super.dispose();
  }

  String get _initialRoute {
    if (_state.employee != null) return AppRoutes.dashboard;
    if (_state.isStudentSignedIn) return AppRoutes.studentHome;
    return AppRoutes.roleSelection;
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: _state,
      child: Consumer<AppState>(
        builder: (context, state, _) => MaterialApp(
          title: 'E-Clearance',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: state.themeMode,
          navigatorKey: _navigatorKey,
          scaffoldMessengerKey: _messengerKey,
          initialRoute: _initialRoute,
          routes: AppRoutes.table,
          builder: (context, child) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: _ready ? child! : const _SplashScreen(),
          ),
        ),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF3B82F6)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.85, end: 1.0),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: Colors.white,
                      size: 44,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'E-Clearance',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Riphah International University',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Digital Clearance · Fast · Verified',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Preparing your portal…',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
