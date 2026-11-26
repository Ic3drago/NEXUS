import 'package:amino/core/widgets/character_avatar.dart';
import 'package:amino/core/widgets/editorial_cover_image.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/billing/premium_checkout_screen.dart';
import 'package:amino/features/chat/chat_room_screen.dart';
import 'package:amino/features/community/widgets/post_card.dart';
import 'package:amino/features/content/blog_detail_screen.dart';
import 'package:amino/features/events/cbba_hub_screen.dart';
import 'package:amino/features/events/luma_event_detail_screen.dart';
import 'package:amino/features/global/global_home_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/features/profile/community_profile_screen.dart';
import 'package:amino/features/store/store_screen.dart';
import 'package:amino/models/models.dart';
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

  testWidgets('Boundary: GlobalHomeScreen 404 images render non-blank EditorialCoverImage fallback', (
    tester,
  ) async {
    env.backend.simulateOfflineImages = true;
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();

    final covers = find.byType(EditorialCoverImage);
    expect(covers, findsWidgets);
    expect(
      find.descendant(of: covers.first, matching: find.byType(Icon)),
      findsOneWidget,
      reason: 'GlobalHomeScreen hero 404 must render EditorialCoverImage fallback icon',
    );
  });

  testWidgets('Boundary: LumaEventDetailScreen, CbbaHubScreen & PostCard 404 images render non-blank fallback', (
    tester,
  ) async {
    env.backend.simulateOfflineImages = true;
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // 1. LumaEventDetailScreen: scoped to EditorialCoverImage so badge pills cannot cause false positives
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        appState: state,
        event: sampleEvent(coverImageUrl: 'https://invalid.example.com/404.jpg'),
        onToggleRsvp: (ev, {showtime}) async => ev,
      ),
    );
    await tester.pumpAndSettle();
    final eventCover = find.byType(EditorialCoverImage);
    expect(
      eventCover,
      findsOneWidget,
      reason: 'LumaEventDetailScreen banner must use EditorialCoverImage for non-blank 404 fallback',
    );
    expect(
      find.descendant(of: eventCover, matching: find.byType(Icon)),
      findsOneWidget,
      reason: '404 event banner must render fallback icon inside EditorialCoverImage',
    );

    // 2. CbbaHubScreen
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: CbbaHubScreen(appState: state),
    );
    await tester.pumpAndSettle();
    final hubCovers = find.byType(EditorialCoverImage);
    expect(hubCovers, findsWidgets);
    expect(
      find.descendant(of: hubCovers.first, matching: find.byType(Icon)),
      findsOneWidget,
    );

    // 3. PostCard
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: PostCard(
        post: samplePost(),
        onTap: () {},
        onLike: () {},
        onAuthorTap: () {},
      ),
    );
    await tester.pumpAndSettle();
    final postCover = find.byType(EditorialCoverImage);
    expect(postCover, findsOneWidget);
    expect(
      find.descendant(of: postCover, matching: find.byType(Icon)),
      findsOneWidget,
    );
  });

  testWidgets('Boundary: StoreScreen Rebajas & Merch render scoped photos & non-blank 404 fallbacks', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // Normal online photo rendering (scoped to card ancestors)
    await pumpThemedScreen(
      tester,
      child: StoreScreen(appState: state, community: sampleCommunity()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rebajas'));
    await tester.pumpAndSettle();
    final dealCard = find.ancestor(
      of: find.text('2x1 Latte en Cafe Typica'),
      matching: find.byType(Card),
    );
    expect(dealCard, findsOneWidget);
    expect(find.descendant(of: dealCard, matching: find.byType(Image)), findsWidgets);

    await tester.tap(find.text('Merch'));
    await tester.pumpAndSettle();
    final merchCard = find.ancestor(
      of: find.text('Hoodie Nexus Edición 2026'),
      matching: find.byType(Card),
    );
    expect(merchCard, findsOneWidget);
    expect(
      find.descendant(of: merchCard, matching: find.byType(Image)),
      findsWidgets,
      reason: 'Store Merch card must render real photography from previewConfig.imageUrl',
    );

    // Offline/404 non-blank fallbacks on Rebajas & Merch
    env.backend.simulateOfflineImages = true;
    await pumpThemedScreen(
      tester,
      child: StoreScreen(
        key: const ValueKey('store-404'),
        appState: state,
        community: sampleCommunity(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rebajas'));
    await tester.pumpAndSettle();
    final dealCover404 = find.descendant(
      of: find.ancestor(
        of: find.text('2x1 Latte en Cafe Typica'),
        matching: find.byType(Card),
      ),
      matching: find.byType(EditorialCoverImage),
    );
    expect(dealCover404, findsOneWidget);
    expect(find.descendant(of: dealCover404, matching: find.byType(Icon)), findsOneWidget);

    await tester.tap(find.text('Merch'));
    await tester.pumpAndSettle();
    final merchCover404 = find.descendant(
      of: find.ancestor(
        of: find.text('Hoodie Nexus Edición 2026'),
        matching: find.byType(Card),
      ),
      matching: find.byType(EditorialCoverImage),
    );
    expect(merchCover404, findsOneWidget);
    expect(find.descendant(of: merchCover404, matching: find.byType(Icon)), findsOneWidget);
  });

  testWidgets('Boundary: LumaEventDetailScreen goingCount 0, 1, 3 & 12 attendee avatar stack', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // goingCount == 0 -> only host avatar (1 CharacterAvatar), no fake 3-avatar stack
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        appState: state,
        event: sampleEvent(goingCount: 0, isGoing: false),
        onToggleRsvp: (ev, {showtime}) async => ev,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 confirmados'), findsOneWidget);
    expect(
      find.byType(CharacterAvatar),
      findsOneWidget,
      reason: 'When goingCount == 0, only host avatar should render (no hardcoded 3-avatar attendee stack)',
    );

    // goingCount == 1 -> host + 1 attendee (2 CharacterAvatars)
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        key: const ValueKey('going-1'),
        appState: state,
        event: sampleEvent(goingCount: 1, isGoing: true),
        onToggleRsvp: (ev, {showtime}) async => ev,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 confirmados'), findsOneWidget);
    expect(
      find.byType(CharacterAvatar),
      findsNWidgets(2),
      reason: 'When goingCount == 1, host + 1 attendee avatar should render',
    );

    // goingCount == 3 -> host + 3 attendees (4 CharacterAvatars)
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        key: const ValueKey('going-3'),
        appState: state,
        event: sampleEvent(goingCount: 3, isGoing: true),
        onToggleRsvp: (ev, {showtime}) async => ev,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 confirmados'), findsOneWidget);
    expect(
      find.byType(CharacterAvatar),
      findsNWidgets(4),
      reason: 'When goingCount == 3, host + 3 attendee avatars should render',
    );

    // goingCount == 12 -> host + capped 3 attendee stack (>1 CharacterAvatar)
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        key: const ValueKey('going-12'),
        appState: state,
        event: sampleEvent(goingCount: 12, isGoing: true),
        onToggleRsvp: (ev, {showtime}) async => ev,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('12 confirmados'), findsOneWidget);
    expect(find.byType(CharacterAvatar), findsWidgets);
    expect(find.byType(CharacterAvatar).evaluate().length, greaterThan(1));
  });

  testWidgets('Boundary: 3-way Calendar Sync sheet toggles Mi Agenda, triggers .ics/GCal & Cuenta links Mi Agenda', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // Cuenta tab quick access to Mi Agenda (M1 requirement)
    await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta'));
    await tester.pumpAndSettle();
    expect(
      find.text('Mi Agenda'),
      findsOneWidget,
      reason: 'Cuenta tab must provide direct Mi Agenda entry per PROJECT.md #13',
    );

    // Event detail sync sheet has 3 ways: Mi Agenda, .ics, Google Calendar
    var syncEvent = sampleEvent(isGoing: false);
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        appState: state,
        event: syncEvent,
        onToggleRsvp: (ev, {showtime}) async {
          final res = await state.api.post(
            '/api/v1/events/${ev.id}/rsvp',
            body: {'showtime': ?showtime},
          );
          syncEvent = LocalEvent.fromJson(
            Map<String, dynamic>.from(res['event'] as Map),
          );
          return syncEvent;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sincronizar calendario'));
    await tester.pumpAndSettle();

    expect(find.text('Google Calendar'), findsOneWidget);
    expect(find.text('Archivo .ics (Apple / Outlook)'), findsOneWidget);
    final sheetMiAgenda = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.textContaining('Mi Agenda'),
    );
    expect(
      sheetMiAgenda,
      findsWidgets,
      reason: 'Sync sheet must include direct Mi Agenda toggle per PROJECT.md #20',
    );

    // 1. Google Calendar feedback
    await tester.tap(find.text('Google Calendar'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(LumaEventDetailScreen))).clearSnackBars();
    await tester.pump();

    // 2. .ics feedback
    await tester.tap(find.byTooltip('Sincronizar calendario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archivo .ics (Apple / Outlook)'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(LumaEventDetailScreen))).clearSnackBars();
    await tester.pump();

    // 3. Tap Mi Agenda inside sync sheet -> toggles RSVP/agenda state
    await tester.tap(find.byTooltip('Sincronizar calendario'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.textContaining('Mi Agenda'),
      ).first,
    );
    await tester.pumpAndSettle();
    expect(syncEvent.isGoing, isTrue);
    expect(find.text('Sincronizado'), findsOneWidget);
  });

  testWidgets('Boundary: PremiumCheckoutScreen card validation (empty, <12 digits, invalid CVV, valid)', (
    tester,
  ) async {
    final state = createLoggedInAppState(isPremium: false, coinBalance: 140);
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: PremiumCheckoutScreen(appState: state),
    );
    await tester.pumpAndSettle();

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

    // Case 1: Empty card number -> error SnackBar
    await tester.ensureVisible(find.textContaining('Pagar con tarjeta'));
    await tester.tap(find.textContaining('Pagar con tarjeta'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ingresa un número de tarjeta válido (mín. 12 dígitos).'),
      findsOneWidget,
    );
    ScaffoldMessenger.of(tester.element(find.byType(PremiumCheckoutScreen))).clearSnackBars();
    await tester.pump();

    // Case 2: 11 digits -> still invalid
    await tester.enterText(
      find.widgetWithText(TextField, 'Número de tarjeta'),
      '42424242424',
    );
    await tester.tap(find.textContaining('Pagar con tarjeta'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ingresa un número de tarjeta válido (mín. 12 dígitos).'),
      findsOneWidget,
    );
    ScaffoldMessenger.of(tester.element(find.byType(PremiumCheckoutScreen))).clearSnackBars();
    await tester.pump();

    // Case 3: 16 digits but CVV < 3 -> CVV error
    await tester.enterText(
      find.widgetWithText(TextField, 'Número de tarjeta'),
      '4242424242424242',
    );
    await tester.enterText(find.widgetWithText(TextField, 'CVV'), '12');
    await tester.tap(find.textContaining('Pagar con tarjeta'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa el código CVV de tu tarjeta.'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(PremiumCheckoutScreen))).clearSnackBars();
    await tester.pump();

    // Case 4: Valid 16 digits + 3-digit CVV -> receipt
    await tester.enterText(find.widgetWithText(TextField, 'CVV'), '123');
    await tester.tap(find.textContaining('Pagar con tarjeta'));
    await tester.pumpAndSettle();
    expect(find.text('Suscripción activada'), findsOneWidget);
  });

  testWidgets('Boundary: Onboarding min-2 interests (0, 1 fail; 2 succeeds)', (
    tester,
  ) async {
    final state = createLoggedInAppState(onboardingCompleted: false);
    state.currentUser = state.currentUser!.copyWith(
      interests: const ['Anime & Manga'],
    );
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: OnboardingScreen(appState: state));

    // Advance from step 1 to step 2
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // 1 selected -> error
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Selecciona al menos 2 intereses para personalizar tus recomendaciones.'),
      findsOneWidget,
    );

    // Deselect to 0 selected -> still error
    await tester.tap(find.text('Anime & Manga'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Selecciona al menos 2 intereses para personalizar tus recomendaciones.'),
      findsOneWidget,
    );

    // Select 2 -> advances to step 3
    await tester.tap(find.text('Anime & Manga'));
    await tester.ensureVisible(find.text('Tecnología & Dev'));
    await tester.tap(find.text('Tecnología & Dev'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('PASO 3 DE 3'), findsOneWidget);
  });

  testWidgets('Boundary: Cinema showtime selection, switching & toggle cancellation idempotency', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: CbbaHubScreen(appState: state),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Salas de Cine'));
    await tester.tap(find.text('Salas de Cine'));
    await tester.pumpAndSettle();

    // Select 18:30
    await tester.ensureVisible(find.text('18:30'));
    await tester.tap(find.text('18:30'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Función 18:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    // Switch to 20:45
    await tester.ensureVisible(find.text('20:45'));
    await tester.tap(find.text('20:45'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Función 20:45'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    // Tap 20:45 again -> cancels reservation
    await tester.tap(find.text('20:45'));
    await tester.pumpAndSettle();
    expect(find.text('Reserva cancelada.'), findsOneWidget);
  });

  testWidgets('Boundary: Store insufficient coins blocks redemption with actionable message', (
    tester,
  ) async {
    env.backend.activeUser['isPremium'] = false;
    env.backend.setUserCoinBalance(10);
    final state = createLoggedInAppState(isPremium: false, coinBalance: 10);
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(tester, child: StoreScreen(appState: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rebajas'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Canjear cupón'));
    await tester.tap(find.text('Canjear cupón'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Te faltan 70 puntos'), findsOneWidget);
  });

  testWidgets('Boundary: Reduced motion auto-completes WelcomeTransitionScreen', (
    tester,
  ) async {
    var completed = false;
    final user = GlobalUser(
      id: 'u_rm',
      email: 'akira@reamino.app',
      globalName: 'Akira Sensei',
      avatarColor: '#5B5BD6',
      coinBalance: 100,
      blockedUserIds: const [],
      createdAt: DateTime(2026, 1, 1),
    );

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      disableAnimations: true,
      child: WelcomeTransitionScreen(
        user: user,
        onComplete: () => completed = true,
      ),
    );
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });

  testWidgets('Boundary: CommunityProfileScreen posts are tappable & ChatRoomScreen avoids hardcoded 05:00', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    final comm = sampleCommunity();
    final prof = sampleProfile();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // Tappable post in CommunityProfileScreen -> navigates to BlogDetailScreen
    await pumpThemedScreen(
      tester,
      child: CommunityProfileScreen(
        appState: state,
        community: comm,
        memberId: 'mem_leader_01',
        myProfile: prof,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Guía de diseño editorial Luma para eventos'), findsOneWidget);
    await tester.tap(find.text('Guía de diseño editorial Luma para eventos'));
    await tester.pumpAndSettle();
    expect(
      find.byType(BlogDetailScreen),
      findsOneWidget,
      reason: 'Tapping a post in CommunityProfileScreen must open BlogDetailScreen per PROJECT.md #23',
    );

    // ChatRoomScreen with 03:20 playlist duration should not display hardcoded 05:00
    await pumpThemedScreen(
      tester,
      child: ChatRoomScreen(
        appState: state,
        thread: sampleThread(),
        communityAccent: const Color(0xFF5B5BD6),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text('05:00'),
      findsNothing,
      reason: 'Screening/music room must not hardcode 05:00 when track duration is 03:20',
    );
  });

  testWidgets('Boundary: Dynamic region headings in CbbaHubScreen when selecting Latam/Global', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: CbbaHubScreen(appState: state, initialRegion: 'latam'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Agenda Cochabamba · Resto de 2026'),
      findsNothing,
      reason: 'Latam region filter must not hardcode Cochabamba section heading per PROJECT.md #16',
    );
  });
}
