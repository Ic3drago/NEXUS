import 'package:amino/features/acm/acm_panel_screen.dart';
import 'package:amino/features/billing/premium_checkout_screen.dart';
import 'package:amino/features/chat/chat_room_screen.dart';
import 'package:amino/features/community/community_shell_screen.dart';
import 'package:amino/features/community/widgets/amino_drawer.dart';
import 'package:amino/features/community/widgets/post_card.dart';
import 'package:amino/features/content/blog_detail_screen.dart';
import 'package:amino/features/content/blog_editor_screen.dart';
import 'package:amino/features/content/wiki_detail_screen.dart';
import 'package:amino/features/content/wiki_editor_screen.dart';
import 'package:amino/features/profile/community_profile_screen.dart';
import 'package:amino/features/quizzes/quiz_editor_screen.dart';
import 'package:amino/features/quizzes/quiz_play_screen.dart';
import 'package:amino/features/shared_folder/shared_folder_screen.dart';
import 'package:amino/features/store/store_screen.dart';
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

  testWidgets('F21: CommunityShellScreen tabs, AminoDrawer check-in & PostCard poll', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    final comm = sampleCommunity();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: CommunityShellScreen(appState: state, initialCommunity: comm),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 4 main tabs + PostCards
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Chats'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(TabBar), matching: find.text('Wiki')),
      findsOneWidget,
    );
    expect(find.text('Más'), findsOneWidget);
    expect(find.byType(PostCard), findsWidgets);

    // Open AminoDrawer and perform Check-In
    final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(AminoDrawer), findsOneWidget);
    expect(find.text('Nivel 6 de 20'), findsOneWidget);
    expect(find.text('Panel ACM'), findsOneWidget);
    expect(find.textContaining('Check-In diario'), findsOneWidget);

    await tester.tap(find.textContaining('Check-In diario'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('Check-In completado'), findsWidgets);

    // Close drawer and switch to Encuestas sub-filter to vote
    Navigator.of(tester.element(find.byType(AminoDrawer))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Encuestas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('¿Qué función de cine vemos este sábado?'), findsOneWidget);
    await tester.tap(find.text('Suzume (IMAX)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      env.backend.callLog.any((c) => c.uri.path.endsWith('/vote') && c.statusCode == 200),
      isTrue,
    );
  });

  testWidgets('F22: BlogDetailScreen, WikiDetailScreen, BlogEditorScreen & WikiEditorScreen', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    final comm = sampleCommunity();
    final profile = sampleProfile();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // BlogDetailScreen: props, comments, export (use another member's post so Dar Props is active)
    final otherMemberPost = samplePost(
      id: 'post_blog_02',
      title: 'Guía de diseño editorial Luma para eventos',
    );
    await pumpThemedScreen(
      tester,
      child: BlogDetailScreen(
        appState: state,
        community: comm,
        myProfile: sampleProfile(id: 'mem_member_02', role: 'member', nickname: 'Renji Cbba'),
        initialPost: otherMemberPost,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Blog'), findsOneWidget);
    expect(find.text('Guía de diseño editorial Luma para eventos'), findsOneWidget);
    expect(find.textContaining('Dar Props'), findsOneWidget);
    expect(find.textContaining('Comentarios'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Excelente análisis');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Excelente análisis'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Excelente análisis'), findsOneWidget);

    // WikiDetailScreen
    await pumpThemedScreen(
      tester,
      child: WikiDetailScreen(
        appState: state,
        community: comm,
        myProfile: profile,
        initialWiki: samplePost(
          id: 'post_wiki_01',
          postType: 'wiki',
          title: 'Archivo Studio Ghibli',
          wikiStatus: 'submitted',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Entrada Wiki'), findsOneWidget);
    expect(find.text('Archivo Studio Ghibli'), findsOneWidget);
    expect(find.text('Tabla de Atributos'), findsOneWidget);
    expect(find.text('Studio Ghibli'), findsOneWidget);

    // BlogEditorScreen preview toggle
    await pumpThemedScreen(
      tester,
      child: BlogEditorScreen(appState: state, community: comm),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editor Blog [BCUIS]'), findsOneWidget);
    expect(find.text('Vista Previa'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Título de la publicación'),
      'Mi Blog Editorial',
    );
    await tester.tap(find.text('Vista Previa'));
    await tester.pumpAndSettle();
    expect(find.text('Mi Blog Editorial'), findsOneWidget);

    // WikiEditorScreen
    await pumpThemedScreen(
      tester,
      child: WikiEditorScreen(appState: state, community: comm),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nueva Entrada Wiki'), findsOneWidget);
    expect(find.text('Tabla de Atributos Clave-Valor'), findsOneWidget);
  });

  testWidgets('F23: CommunityProfileScreen multi-tenant isolation, follow & wall post', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    final comm = sampleCommunity();
    final myProf = sampleProfile();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: CommunityProfileScreen(
        appState: state,
        community: comm,
        memberId: 'mem_member_02',
        myProfile: myProf,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Renji Cbba'), findsWidgets);
    expect(find.text('REP'), findsOneWidget);
    expect(find.text('Nivel'), findsOneWidget);
    expect(find.text('Racha'), findsOneWidget);
    expect(find.text('Seguidores'), findsOneWidget);

    // Multi-tenant isolation: never leaks global email or coin balance
    expect(find.textContaining('@reamino.app'), findsNothing);
    expect(find.textContaining('680'), findsNothing);

    // Follow toggle
    await tester.tap(find.text('Seguir'));
    await tester.pumpAndSettle();
    expect(find.text('Siguiendo'), findsOneWidget);

    // Sign wall
    await tester.tap(find.text('Muro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Gran aporte en la comunidad');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Gran aporte en la comunidad'), findsOneWidget);
  });

  testWidgets('F24: ChatRoomScreen, SharedFolderTab, QuizPlay/Editor & AcmPanelScreen', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    final comm = sampleCommunity();
    final prof = sampleProfile();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);

    // ChatRoomScreen (uses AnimatedEqualizer repeat animation -> pump instead of pumpAndSettle)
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
    expect(find.text('Sala Lo-Fi & Anime'), findsOneWidget);
    expect(find.text('SALA DE MÚSICA SINCRONIZADA'), findsOneWidget);
    expect(find.text('Empezamos la sesión de música.'), findsOneWidget);

    // SharedFolderTab (requires parent Scaffold)
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: SharedFolderTab(appState: state, community: comm),
    );
    await tester.pumpAndSettle();
    expect(find.text('Subir Imagen'), findsOneWidget);
    expect(find.textContaining('Eventos 2026'), findsWidgets);
    expect(find.text('Charla apertura DevFest'), findsOneWidget);

    // QuizPlayScreen
    await pumpThemedScreen(
      tester,
      child: QuizPlayScreen(
        appState: state,
        community: comm,
        quizSummary: sampleQuizSummary(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quiz Interactivo'), findsOneWidget);
    expect(find.text('Trivia Studio Ghibli'), findsOneWidget);
    expect(find.text('Empezar Quiz (2 preguntas)'), findsOneWidget);
    expect(find.text('Ranking de la Comunidad (Top Mejores)'), findsOneWidget);

    await tester.tap(find.text('Empezar Quiz (2 preguntas)'));
    await tester.pump();
    await tester.tap(find.textContaining('Hayao Miyazaki'));
    await tester.pump();
    await tester.tap(find.textContaining('2022'));
    await tester.pumpAndSettle();
    expect(find.text('QUIZ COMPLETADO'), findsOneWidget);

    // QuizEditorScreen
    await pumpThemedScreen(
      tester,
      child: QuizEditorScreen(appState: state, community: comm),
    );
    await tester.pumpAndSettle();
    expect(find.text('Crear Quiz'), findsOneWidget);
    expect(find.text('Pregunta #1'), findsOneWidget);

    // AcmPanelScreen
    await pumpThemedScreen(
      tester,
      child: AcmPanelScreen(
        appState: state,
        community: comm,
        myProfile: prof,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Panel ACM • Moderación'), findsOneWidget);
    expect(find.text('Reportes'), findsOneWidget);
    expect(find.text('Estética'), findsOneWidget);
    expect(find.text('Broadcast'), findsOneWidget);
    expect(find.text('Auditoría'), findsOneWidget);
  });

  testWidgets('F25: StoreScreen Rewards, Rebajas, Merch, Cosméticos & Club VIP', (
    tester,
  ) async {
    final state = createLoggedInAppState(isPremium: true, coinBalance: 680);
    final comm = sampleCommunity();
    addTearDown(() => unmountAndDispose(tester, state));

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: StoreScreen(appState: state, community: comm),
    );
    await tester.pumpAndSettle();

    // Rewards tab
    expect(find.text('Rewards'), findsOneWidget);
    expect(find.text('Rebajas'), findsOneWidget);
    expect(find.text('Merch'), findsOneWidget);
    expect(find.text('Cosméticos'), findsOneWidget);
    expect(find.text('Club VIP'), findsOneWidget);
    expect(find.text('Misiones diarias'), findsOneWidget);

    // Claim daily mission
    await tester.tap(find.text('+40 pts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('40 puntos'), findsOneWidget);

    // Rebajas tab
    await tester.tap(find.text('Rebajas'));
    await tester.pumpAndSettle();
    expect(find.text('Rebajas en tiendas aliadas'), findsOneWidget);
    expect(find.text('2x1 Latte en Cafe Typica'), findsOneWidget);

    // Merch tab
    await tester.tap(find.text('Merch'));
    await tester.pumpAndSettle();
    expect(find.text('Merch oficial Re:Amino'), findsOneWidget);
    expect(find.text('Hoodie Nexus Edición 2026'), findsOneWidget);

    // Cosméticos tab
    await tester.tap(find.text('Cosméticos'));
    await tester.pumpAndSettle();
    expect(find.text('Marco Dorado'), findsOneWidget);
    expect(find.text('Marco Cian'), findsOneWidget);

    // Club VIP tab
    await tester.tap(find.text('Club VIP'));
    await tester.pumpAndSettle();
    expect(find.text('Club Cineastas'), findsOneWidget);
    await tester.tap(find.text('Unirme al Club VIP (150 pts)'));
    await tester.pumpAndSettle();
    expect(find.text('Suscripción VIP Activa'), findsOneWidget);
  });

  testWidgets('F26: PremiumCheckoutScreen plans, payment methods, subscribe & receipt', (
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

    expect(find.text('Nexus Plus'), findsOneWidget);
    expect(find.text('1. Elige tu plan'), findsOneWidget);
    expect(find.text('2. Método de pago'), findsOneWidget);
    expect(find.text('QR Bolivia'), findsOneWidget);
    expect(find.text('Tarjeta'), findsOneWidget);
    expect(find.text('PayPal'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('PayPal'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PayPal'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Pagar con PayPal'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Pagar con PayPal'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('QR Bolivia'),
      -150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QR Bolivia'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Confirmar pago QR'));
    await tester.tap(find.textContaining('Confirmar pago QR'));
    await tester.pumpAndSettle();

    expect(find.text('Suscripción activada'), findsOneWidget);
    expect(find.text('Referencia'), findsOneWidget);
    expect(find.text('Monedas acreditadas'), findsOneWidget);
    expect(state.currentUser?.isPremium, isTrue);

    await tester.tap(find.text('Empezar a disfrutar'));
    await tester.pumpAndSettle();

    // Cancel plan dialog opens cleanly when already premium
    await tester.ensureVisible(find.textContaining('Cancelar'));
    await tester.tap(find.textContaining('Cancelar').last);
    await tester.pumpAndSettle();
    expect(find.text('¿Cancelar Nexus Plus?'), findsOneWidget);
    await tester.tap(find.text('Mantener'));
    await tester.pumpAndSettle();
  });
}
