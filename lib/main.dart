import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/nexus_splash_screen.dart';
import 'features/auth/welcome_transition_screen.dart';
import 'features/global/global_home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFF0F0F11),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Cargando componente...',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  };
  runApp(const ReAminoApp());
}

class ReAminoApp extends StatefulWidget {
  const ReAminoApp({super.key});

  @override
  State<ReAminoApp> createState() => _ReAminoAppState();
}

class _ReAminoAppState extends State<ReAminoApp> {
  final AppState _appState = AppState();
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    _appState.init();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        final custom = _appState.customization;
        return MaterialApp(
          title: 'Nexus',
          debugShowCheckedModeBanner: false,
          themeMode: _appState.themeMode,
          theme: AppTheme.buildTheme(
            brightness: Brightness.light,
            seedColor: custom.accentColor,
            cardRadiusOverride: custom.cardRadius,
          ),
          darkTheme: AppTheme.buildTheme(
            brightness: Brightness.dark,
            seedColor: custom.accentColor,
            cardRadiusOverride: custom.cardRadius,
          ),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: (!_appState.initialized || !_splashDone)
                ? NexusSplashScreen(
                    key: const ValueKey('splash'),
                    readyToDismiss: _appState.initialized,
                    onFinished: () {
                      if (mounted) setState(() => _splashDone = true);
                    },
                  )
                : !_appState.isAuthenticated
                ? AuthScreen(key: const ValueKey('auth'), appState: _appState)
                : !_appState.currentUser!.onboardingCompleted
                ? OnboardingScreen(
                    key: const ValueKey('onboarding'),
                    appState: _appState,
                  )
                : _appState.showWelcomeEntrance
                ? WelcomeTransitionScreen(
                    key: const ValueKey('welcome'),
                    user: _appState.currentUser!,
                    onComplete: _appState.completeWelcomeEntrance,
                  )
                : GlobalHomeScreen(
                    key: const ValueKey('home'),
                    appState: _appState,
                  ),
          ),
        );
      },
    );
  }
}
