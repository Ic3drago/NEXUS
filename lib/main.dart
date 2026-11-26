import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/welcome_transition_screen.dart';
import 'features/global/global_home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ReAminoApp());
}

class ReAminoApp extends StatefulWidget {
  const ReAminoApp({super.key});

  @override
  State<ReAminoApp> createState() => _ReAminoAppState();
}

class _ReAminoAppState extends State<ReAminoApp> {
  final AppState _appState = AppState();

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
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            child: !_appState.initialized
                ? const Scaffold(
                    key: ValueKey('loading'),
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 14),
                          Text('Preparando tu espacio...'),
                        ],
                      ),
                    ),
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
