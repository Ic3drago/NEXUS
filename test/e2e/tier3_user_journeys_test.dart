import 'package:amino/core/widgets/osm_venue_map.dart';
import 'package:amino/features/auth/auth_screen.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/billing/premium_checkout_screen.dart';
import 'package:amino/features/chat/chat_room_screen.dart';
import 'package:amino/features/community/community_shell_screen.dart';
import 'package:amino/features/community/widgets/amino_drawer.dart';
import 'package:amino/features/content/blog_detail_screen.dart';
import 'package:amino/features/events/cbba_hub_screen.dart';
import 'package:amino/features/events/luma_event_detail_screen.dart';
import 'package:amino/features/global/global_home_screen.dart';
import 'package:amino/features/global/wallet_sheet.dart';
import 'package:amino/features/help/re_amino_helper_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/features/profile/community_profile_screen.dart';
import 'package:amino/features/store/store_screen.dart';
import 'package:amino/main.dart';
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

  testWidgets('Journey 1: Register -> 3-Step Onboarding -> Welcome -> GlobalHome -> Light Theme', (
    tester,
  ) async {
    addTearDown(() => unmountAndDispose(tester));
    await setViewport(tester, kViewportMobile);
    await tester.pumpWidget(const ReAminoApp());
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre global'),
      'Sora Nueva',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Correo electrónico'),
      'sora@reamino.app',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Contraseña'),
      'ReAmino2026!',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Crear cuenta'));
    await tester.tap(find.widgetWithText(FilledButton, 'Crear cuenta'));
    await tester.pumpAndSettle();

    // Onboarding Step 1 -> Step 2 -> Step 3 -> Welcome
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Anime & Manga'));
    await tester.ensureVisible(find.text('Tecnología & Dev'));
    await tester.tap(find.text('Tecnología & Dev'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Entrar a Nexus'));
    await tester.pumpAndSettle();

    // WelcomeTransitionScreen -> tap to enter GlobalHomeScreen
    expect(find.byType(WelcomeTransitionScreen), findsOneWidget);
    expect(find.text('Bienvenido, Sora'), findsOneWidget);
    await tester.tap(find.byType(WelcomeTransitionScreen));
    await tester.pumpAndSettle();

    expect(find.byType(GlobalHomeScreen), findsOneWidget);
    expect(find.text('Hola, Sora'), findsOneWidget);

    // Toggle theme to Light mode via AppBar 'Más opciones' menu
    await tester.tap(find.byTooltip('Más opciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tema claro'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);
  });

  testWidgets('Journey 2: Demo Login -> Spotlight -> Events Hub -> Detail + OsmVenueMap -> RSVP -> Mi Agenda -> Sync', (
    tester,
  ) async {
    addTearDown(() => unmountAndDispose(tester));
    await setViewport(tester, kViewportMobile);
    await tester.pumpWidget(const ReAminoApp());
    await tester.pumpAndSettle();

    // Login as Líder (ACM)
    await tester.ensureVisible(find.text('Líder (ACM)'));
    await tester.tap(find.text('Líder (ACM)'));
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeTransitionScreen), findsOneWidget);
    await tester.tap(find.byType(WelcomeTransitionScreen));
    await tester.pumpAndSettle();
    expect(find.byType(GlobalHomeScreen), findsOneWidget);

    // Navigate to Eventos tab (CbbaHubScreen)
    await tester.tap(find.text('Eventos'));
    await tester.pumpAndSettle();
    expect(find.byType(CbbaHubScreen), findsOneWidget);

    // Open first event detail
    await tester.tap(find.text('DevFest Cochabamba 2026').first);
    await tester.pumpAndSettle();
    expect(find.byType(LumaEventDetailScreen), findsOneWidget);

    // Verify OsmVenueMap and toggle RSVP
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byType(OsmVenueMap),
      250,
      scrollable: scrollable,
    );
    expect(find.byType(OsmVenueMap), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Confirmar asistencia'),
      -250,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Confirmar asistencia'));
    await tester.pumpAndSettle();
    expect(find.text('Asistencia confirmada · En tu agenda'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sincronizado'),
      -250,
      scrollable: scrollable,
    );
    expect(find.text('Sincronizado'), findsOneWidget);

    // Open Calendar Sync sheet
    await tester.tap(find.byTooltip('Sincronizar calendario'));
    await tester.pumpAndSettle();
    expect(find.text('Sincronizar evento'), findsOneWidget);
    await tester.tap(find.text('Archivo .ics (Apple / Outlook)'));
    await tester.pumpAndSettle();

    // Navigate back to CbbaHubScreen and filter by Mi Agenda
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mi Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('DevFest Cochabamba 2026'), findsWidgets);
    expect(
      find.text('Ciclo Makoto Shinkai: Suzume'),
      findsNothing,
      reason: 'Mi Agenda filter must exclude non-going events',
    );
  });

  testWidgets('Journey 3: Explore -> Join Community -> Check-In -> Poll -> Blog Detail -> Isolated Profile', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();

    // Explorar -> Join Dev & Diseño Latam
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev & Diseño Latam'));
    await tester.pumpAndSettle();
    expect(find.text('Unirse a Dev & Diseño Latam'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Unirme'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CommunityShellScreen), findsOneWidget);

    // Back to Espacios via AminoDrawer -> 'Cambiar de comunidad'
    tester.firstState<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Cambiar de comunidad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Espacios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anime & Manga Cbba'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CommunityShellScreen), findsOneWidget);

    // Drawer Check-In
    tester.firstState<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AminoDrawer), findsOneWidget);
    await tester.tap(find.textContaining('Check-In diario'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    Navigator.of(tester.element(find.byType(AminoDrawer))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Poll vote in CommunityShellScreen ('Encuestas')
    await tester.tap(find.text('Encuestas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('¿Qué función de cine vemos este sábado?'), findsOneWidget);
    await tester.tap(find.text('Suzume (IMAX)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      env.backend.callLog.any(
        (c) => c.uri.path.endsWith('/vote') && c.statusCode == 200,
      ),
      isTrue,
    );
    await tester.tap(find.text('Destacados'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Open BlogDetailScreen, add comment & give props
    await tester.tap(find.text('Guía de diseño editorial Luma para eventos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(BlogDetailScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Comentario desde journey');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Comentario desde journey'), findsOneWidget);

    // Tap author header to open CommunityProfileScreen (no global email/coins leak)
    await tester.tap(find.text('Akira Sensei').first);
    await tester.pumpAndSettle();
    expect(find.byType(CommunityProfileScreen), findsOneWidget);
    expect(find.textContaining('@reamino.app'), findsNothing);
  });

  testWidgets('Journey 4: Cuenta -> StoreScreen -> Rewards -> Insufficient Coins -> Checkout Upgrade', (
    tester,
  ) async {
    env.backend.activeUser['isPremium'] = false;
    env.backend.setUserCoinBalance(20);
    final state = createLoggedInAppState(isPremium: false, coinBalance: 20);
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tienda y recompensas'));
    await tester.pumpAndSettle();
    expect(find.byType(StoreScreen), findsOneWidget);

    // Claim daily mission (+20 pts -> 40 pts total)
    await tester.tap(find.text('+20 pts'));
    await tester.pumpAndSettle();
    expect(state.currentUser?.coinBalance, 40);
    await tester.pump(const Duration(seconds: 5));

    // Attempt Rebajas redemption -> insufficient coins
    await tester.tap(find.text('Rebajas'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Canjear cupón'));
    await tester.tap(find.text('Canjear cupón'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Te faltan 40 puntos'), findsOneWidget);

    // Upgrade via Nexus Plus Checkout (Tarjeta)
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nexus Plus'));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumCheckoutScreen), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Tarjeta'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tarjeta'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Número de tarjeta'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Número de tarjeta'),
      '4242424242424242',
    );
    await tester.enterText(find.widgetWithText(TextField, 'CVV'), '321');
    await tester.scrollUntilVisible(
      find.textContaining('Pagar con tarjeta'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pagar con tarjeta'));
    await tester.pumpAndSettle();

    expect(find.text('Suscripción activada'), findsOneWidget);
    expect(state.currentUser?.isPremium, isTrue);
  });

  testWidgets('Journey 5: Auth -> Helper -> Login -> Global Chat -> WalletSheet', (
    tester,
  ) async {
    addTearDown(() => unmountAndDispose(tester));
    await setViewport(tester, kViewportMobile);
    await tester.pumpWidget(const ReAminoApp());
    await tester.pumpAndSettle();

    // Open Helper FAQ from AuthScreen
    await tester.ensureVisible(find.text('Guía de uso y asistente'));
    await tester.tap(find.text('Guía de uso y asistente'));
    await tester.pumpAndSettle();
    expect(find.byType(ReAminoHelperScreen), findsOneWidget);
    await tester.tap(find.text('¿Cómo empiezo?'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo empiezo?'), findsNWidgets(2));

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Quick login -> GlobalHome -> Open WalletSheet & Global Chat
    await tester.ensureVisible(find.text('Miembro'));
    await tester.tap(find.text('Miembro'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(WelcomeTransitionScreen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -260));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billetera'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletSheet), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Open global chat sheet unconditionally from AppBar
    final globalChatBtn = find.byTooltip('Salas globales');
    expect(globalChatBtn, findsOneWidget);
    await tester.tap(globalChatBtn);
    await tester.pumpAndSettle();
    expect(find.text('Plaza Global Nexus'), findsOneWidget);
    await tester.tap(find.text('Plaza Global Nexus'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(ChatRoomScreen), findsOneWidget);
  });
}
