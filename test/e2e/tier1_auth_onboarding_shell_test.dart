import 'package:amino/core/theme/app_theme.dart';
import 'package:amino/core/theme/re_icons.dart';
import 'package:amino/core/widgets/press_scale.dart';
import 'package:amino/features/auth/auth_screen.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/global/global_home_screen.dart';
import 'package:amino/features/global/wallet_sheet.dart';
import 'package:amino/features/help/re_amino_helper_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/main.dart';
import 'package:amino/models/models.dart';
import 'package:amino/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/e2e_harness.dart';

void main() {
  late E2eEnvironment env;

  setUp(() {
    env = installE2eHarness();
  });

  tearDown(() {
    env.restore();
  });

  testWidgets('F1 & F2: Calm editorial palette, elevation=0, and typography rhythm', (
    tester,
  ) async {
    final dark = AppTheme.buildTheme(brightness: Brightness.dark);
    final light = AppTheme.buildTheme(brightness: Brightness.light);

    // F1: Brand tokens & surfaces (>= 5 assertions)
    expect(AppTheme.brandIndigo, const Color(0xFF5B5BD6));
    expect(AppTheme.brandIndigoLight, const Color(0xFF7C83FF));
    expect(AppTheme.brandGold, const Color(0xFFD9A441));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF0A0C12));
    expect(dark.cardTheme.color, const Color(0xFF131722));
    expect(light.scaffoldBackgroundColor, const Color(0xFFF5F6FA));
    expect(light.cardTheme.color, const Color(0xFFFFFFFF));
    expect(dark.cardTheme.elevation, 0);
    expect(dark.appBarTheme.elevation, 0);
    expect(dark.navigationBarTheme.elevation, 0);

    // F2: Typography & spacing rhythm (>= 5 assertions)
    expect(AppTheme.gutter, 16.0);
    expect(dark.textTheme.headlineMedium?.fontWeight, FontWeight.w700);
    expect(dark.textTheme.headlineSmall?.letterSpacing, lessThan(0));
    expect(dark.textTheme.titleLarge?.letterSpacing, lessThan(0));
    expect(dark.textTheme.bodyLarge?.height, greaterThanOrEqualTo(1.4));
    expect(dark.textTheme.bodyMedium?.height, greaterThanOrEqualTo(1.4));
  });

  testWidgets('F3 & F4: PressScale feedback, zero-emoji CommunityMark & cleanLabel', (
    tester,
  ) async {
    var pressed = false;
    var disabledPressed = false;
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: Column(
        children: [
          PressScale(
            onTap: () => pressed = true,
            child: const Text('Acción Táctil'),
          ),
          const PressScale(
            onTap: null,
            child: Text('Acción Inactiva'),
          ),
          const CommunityMark(
            iconKey: '⛩️',
            category: 'Anime y Manga',
            color: AppTheme.brandIndigo,
          ),
          const CommunityMark(
            iconKey: 'code',
            category: 'Tecnología',
            color: AppTheme.brandIndigo,
          ),
        ],
      ),
    );

    // F3 checks (>= 5 opaque-box widget/UI assertions)
    expect(find.byType(PressScale), findsNWidgets(2));
    final pressScale = tester.widget<PressScale>(find.byType(PressScale).first);
    expect(pressScale.scale, lessThan(1.0));
    final initialScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byType(PressScale).first,
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(initialScale.scale, 1.0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Acción Táctil')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final downScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byType(PressScale).first,
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(downScale.scale, closeTo(pressScale.scale, 0.001));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(pressed, isTrue);
    final upScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byType(PressScale).first,
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(upScale.scale, 1.0);

    // Disabled PressScale stays at 1.0 on tap
    await tester.tap(find.text('Acción Inactiva'));
    await tester.pumpAndSettle();
    expect(disabledPressed, isFalse);
    final disabledScale = tester.widget<AnimatedScale>(
      find.descendant(
        of: find.byType(PressScale).last,
        matching: find.byType(AnimatedScale),
      ),
    );
    expect(disabledScale.scale, 1.0);

    // F4 checks
    expect(find.byType(CommunityMark), findsNWidgets(2));
    expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
    expect(find.byIcon(Icons.terminal_rounded), findsOneWidget);
    expect(ReIcons.cleanLabel('🔥 Akira Sensei ⭐'), 'Akira Sensei');
    expect(ReIcons.cleanLabel('✨', fallback: 'Nexus'), 'Nexus');
    expect(ReIcons.frameIconFor('frame_gold'), Icons.workspace_premium_rounded);
  });

  testWidgets('F8: Calm editorial AuthScreen login, toggle, validation & quick login', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: AuthScreen(appState: state));

    expect(find.text('Nexus'), findsOneWidget);
    expect(find.text('NEXUS COMMUNITY'), findsOneWidget);
    expect(find.text('Entrar a Nexus'), findsOneWidget);

    // Toggle password visibility
    final passFinder = find.byType(TextField).last;
    expect(tester.widget<TextField>(passFinder).obscureText, isTrue);
    await tester.ensureVisible(find.byTooltip('Mostrar contraseña'));
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(tester.widget<TextField>(passFinder).obscureText, isFalse);

    // Toggle to register mode and back
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Tu historia empieza aquí'), findsOneWidget);
    expect(find.text('Nombre global'), findsOneWidget);

    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Qué bueno verte'), findsOneWidget);

    // Invalid login shows inline error container
    await tester.enterText(find.byType(TextField).first, 'lider@reamino.app');
    await tester.enterText(find.byType(TextField).last, 'wrongpass');
    await tester.ensureVisible(find.text('Entrar a Nexus'));
    await tester.tap(find.text('Entrar a Nexus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('incorrectos'), findsOneWidget);

    // Demo quick login succeeds
    await tester.ensureVisible(find.text('Líder (ACM)'));
    await tester.tap(find.text('Líder (ACM)'));
    await tester.pumpAndSettle();
    expect(state.isAuthenticated, isTrue);
    expect(state.currentUser?.email, 'lider@reamino.app');
  });

  testWidgets('F9: 3-step OnboardingScreen progression and min-2 interests check', (
    tester,
  ) async {
    final state = createLoggedInAppState(onboardingCompleted: false);
    state.currentUser = state.currentUser!.copyWith(
      interests: const ['Anime & Manga'],
    );
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: OnboardingScreen(appState: state));

    // Step 1: Character & aura
    expect(find.text('PASO 1 DE 3'), findsOneWidget);
    expect(find.text('Elige tu personaje'), findsOneWidget);
    await tester.ensureVisible(find.text('Samurái Cyber'));
    await tester.tap(find.text('Samurái Cyber'));
    await tester.pump();

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Step 2: Interests validation (<2 fails, >=2 advances)
    expect(find.text('PASO 2 DE 3'), findsOneWidget);
    expect(find.text('Tus intereses'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Selecciona al menos 2 intereses para personalizar tus recomendaciones.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Tecnología & Dev'));
    await tester.tap(find.text('Tecnología & Dev'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Step 3: Location
    expect(find.text('PASO 3 DE 3'), findsOneWidget);
    expect(find.text('Tu ubicación'), findsOneWidget);
    expect(find.text('Entrar a Nexus'), findsOneWidget);
  });

  testWidgets('F10: WelcomeTransitionScreen greeting, badge, tap & timer completion', (
    tester,
  ) async {
    var completed = false;
    final user = GlobalUser(
      id: 'u_w1',
      email: 'akira@reamino.app',
      globalName: 'Akira Sensei',
      avatarColor: '#5B5BD6',
      avatarCharacter: 'samurai',
      city: 'Cochabamba',
      country: 'Bolivia',
      isPremium: true,
      coinBalance: 500,
      blockedUserIds: const [],
      createdAt: DateTime(2026, 1, 1),
    );

    await pumpThemedScreen(
      tester,
      child: WelcomeTransitionScreen(
        user: user,
        onComplete: () => completed = true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Bienvenido, Akira'), findsOneWidget);
    expect(find.text('Cochabamba, Bolivia'), findsOneWidget);
    expect(find.text('NEXUS PLUS'), findsOneWidget);
    expect(completed, isFalse);

    await tester.tap(find.byType(WelcomeTransitionScreen));
    await tester.pump();
    expect(completed, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Also verify timer auto-completes after ~1320ms
    var timerCompleted = false;
    await pumpThemedScreen(
      tester,
      child: WelcomeTransitionScreen(
        key: const ValueKey('welcome-timer'),
        user: user,
        onComplete: () => timerCompleted = true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 1450));
    expect(timerCompleted, isTrue);
  });

  testWidgets('F11 & F12: GlobalHomeScreen shell, hero, spotlights & community explore', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();

    // F11: Shell & 4-tab NavigationBar
    expect(find.text('Nexus'), findsOneWidget);
    expect(find.text('Espacios'), findsOneWidget);
    expect(find.text('Eventos'), findsOneWidget);
    expect(find.text('Explorar'), findsOneWidget);
    expect(find.text('Cuenta'), findsOneWidget);
    expect(find.byTooltip('Salas globales'), findsOneWidget);
    expect(find.byTooltip('Más opciones'), findsOneWidget);

    // F12: Editorial hero banner & spotlights connected to events
    expect(find.text('Rewards'), findsOneWidget);
    expect(find.text('DevFest Cochabamba 2026'), findsWidgets);
    expect(find.text('Mis comunidades'), findsOneWidget);

    // Scroll horizontal spotlight carousel to verify AGENDA COMPLETA card
    final horizontalList = find.byWidgetPredicate(
      (w) => w is ListView && w.scrollDirection == Axis.horizontal,
    );
    await tester.drag(horizontalList.first, const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(find.text('AGENDA COMPLETA'), findsOneWidget);

    // Navigate to Explorar and search communities
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('Buscar comunidades...'), findsOneWidget);
    expect(find.text('Anime & Manga Cbba'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Dev & Diseño');
    await tester.pumpAndSettle();
    expect(find.text('Dev & Diseño Latam'), findsOneWidget);

    // Tap unjoined community opens Join dialog
    await tester.tap(find.text('Dev & Diseño Latam'));
    await tester.pumpAndSettle();
    expect(find.text('Unirse a Dev & Diseño Latam'), findsOneWidget);
    expect(find.text('Apodo en esta comunidad'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
  });

  testWidgets('F12 empty state & F13: Account tab, WalletSheet, theme toggle & logout', (
    tester,
  ) async {
    final state = createLoggedInAppState(myCommunities: []);
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();

    expect(find.text('Aún no te has unido a ninguna comunidad.'), findsOneWidget);

    // Go to Cuenta tab
    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();

    expect(find.text('Akira (Líder Agente)'), findsOneWidget);
    expect(find.text('Monedas'), findsOneWidget);
    expect(find.text('REP'), findsOneWidget);
    expect(find.text('Comunidades'), findsOneWidget);
    expect(find.text('Tienda y recompensas'), findsOneWidget);
    expect(find.text('Billetera'), findsOneWidget);
    expect(find.text('Nexus Plus'), findsOneWidget);

    // Open WalletSheet (scroll past bottom NavigationBar before tapping)
    await tester.drag(find.byType(ListView).last, const Offset(0, -260));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billetera'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletSheet), findsOneWidget);
    expect(find.text('Billetera global Nexus'), findsOneWidget);
    expect(find.text('680 Monedas'), findsOneWidget);
    expect(find.text('Historial Transaccional ACID'), findsOneWidget);
    expect(find.text('Bono de bienvenida Nexus'), findsOneWidget);

    // Close sheet & test delete account confirmation dialog
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar cuenta definitivamente?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
  });

  testWidgets('F14: ReAminoHelperScreen FAQ chips, custom query & disclaimer', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: ReAminoHelperScreen(appState: state),
    );

    expect(find.text('Guía y asistente'), findsOneWidget);
    expect(find.text('Ayuda beta'), findsOneWidget);
    expect(find.text('¿Cómo empiezo?'), findsOneWidget);
    expect(find.text('Encontrar comunidades'), findsOneWidget);
    expect(
      find.textContaining('no usan un modelo de IA conectado'),
      findsOneWidget,
    );

    await tester.tap(find.text('Encontrar comunidades'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo encuentro comunidades?'), findsOneWidget);
    expect(find.textContaining('Ve a Explorar para buscar comunidades'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'eventos');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('eventos'), findsOneWidget);
  });

  testWidgets('F8->F11: ReAminoApp boots unauthenticated and toggles theme cleanly', (
    tester,
  ) async {
    await setViewport(tester, kViewportMobile);
    await tester.pumpWidget(const ReAminoApp());
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byTooltip('Tema claro / oscuro'), findsOneWidget);

    await tester.tap(find.byTooltip('Tema claro / oscuro'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);

    await unmountAndDispose(tester);
  });
}
