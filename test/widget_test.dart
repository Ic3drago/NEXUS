import 'package:amino/core/theme/app_theme.dart';
import 'package:amino/core/utils/bcuis_parser.dart';
import 'package:amino/core/widgets/character_avatar.dart';
import 'package:amino/features/auth/auth_screen.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/community/create_tribe_screen.dart';
import 'package:amino/features/events/checkin_pass_screen.dart';
import 'package:amino/features/help/re_amino_helper_screen.dart';
import 'package:amino/features/live/voice_room_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/features/settings/settings_notifications_screen.dart';
import 'package:amino/models/models.dart';
import 'package:amino/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('NEXUS AuthScreen renders login & demo quick access', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(MaterialApp(home: AuthScreen(appState: state)));

    expect(find.text('Nexus'), findsOneWidget);
    expect(find.text('NEXUS COMMUNITY'), findsOneWidget);
    expect(find.text('Entrar a Nexus'), findsOneWidget);
    expect(find.text('Configurar servidor'), findsNothing);
    expect(find.text('Servidor y base de datos'), findsNothing);
    expect(find.text('Líder (ACM)'), findsOneWidget);
    expect(find.text('Miembro'), findsOneWidget);
    expect(find.text('Guía de uso y asistente'), findsOneWidget);

    final passwordField = find.byType(TextField).last;
    expect(tester.widget<TextField>(passwordField).obscureText, isTrue);
    await tester.ensureVisible(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(tester.widget<TextField>(passwordField).obscureText, isFalse);
  });

  testWidgets('Help guide sends a suggested question and responds', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(home: ReAminoHelperScreen(appState: state)),
    );

    await tester.tap(find.text('¿Cómo empiezo?'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cómo empiezo?'), findsNWidgets(2));
    expect(
      find.textContaining('crea tu cuenta y completa los pasos de bienvenida'),
      findsOneWidget,
    );
    expect(
      find.textContaining('no usan un modelo de IA conectado'),
      findsOneWidget,
    );
  });

  testWidgets('BcuisBodyView safely renders [B][C][I][U][S] formatting', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BcuisBodyView(
            body:
                '[BC] Título Centrado\n[I] Cursiva\n[U] Subrayado\n[S] Tachado',
          ),
        ),
      ),
    );

    expect(find.text('Título Centrado'), findsOneWidget);
    expect(find.text('Cursiva'), findsOneWidget);
    expect(find.text('Subrayado'), findsOneWidget);
    expect(find.text('Tachado'), findsOneWidget);
    expect(bcuisToPlainPreview('[BC] Hola Mundo'), 'Hola Mundo');
  });

  testWidgets(
    'AvatarBadge renders custom CharacterAvatar, frame & bubble styles',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AvatarBadge(
              name: 'Akira',
              hexColor: '#6C5CE7',
              characterId: 'samurai',
              isPremium: true,
              radius: 26,
              level: 15,
              frameId: 'frame_gold',
            ),
          ),
        ),
      );

      expect(find.byType(CharacterAvatar), findsOneWidget);
      expect(find.text('N15'), findsOneWidget);
      expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
      expect(resolveChatBubbleStyle('bubble_cyber'), isNotNull);
      expect(resolveChatBubbleStyle('unknown'), isNull);
    },
  );

  testWidgets('OnboardingScreen renders character selection presets & steps', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(home: OnboardingScreen(appState: state)),
    );

    expect(find.text('Elige tu personaje'), findsOneWidget);
    expect(find.text('Kitsune'), findsOneWidget);
    expect(find.text('Samurái Cyber'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);
  });

  testWidgets('Onboarding asks for two interests before continuing', (
    tester,
  ) async {
    final state = AppState();
    state.currentUser = GlobalUser(
      id: 'u1',
      email: 'ana@reamino.app',
      globalName: 'Ana',
      avatarColor: '#5B5BD6',
      interests: const ['Anime & Manga'],
      onboardingCompleted: false,
      coinBalance: 0,
      blockedUserIds: const [],
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(home: OnboardingScreen(appState: state)),
    );

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Tus intereses'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Selecciona al menos 2 intereses para personalizar tus recomendaciones.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'WelcomeTransitionScreen animates greeting and completes on tap',
    (tester) async {
      var done = false;
      final demoUser = GlobalUser(
        id: 'u1',
        email: 'akira@reamino.app',
        globalName: 'Akira Sensei',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'kitsune',
        city: 'Cochabamba',
        country: 'Bolivia',
        isPremium: true,
        coinBalance: 500,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: WelcomeTransitionScreen(
            user: demoUser,
            onComplete: () => done = true,
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Bienvenido, Akira'), findsOneWidget);
      expect(find.text('Cochabamba, Bolivia'), findsOneWidget);
      expect(find.text('NEXUS PLUS'), findsOneWidget);

      await tester.tap(find.byType(WelcomeTransitionScreen));
      await tester.pump();
      expect(done, isTrue);
    },
  );

  testWidgets(
    'Stitch CheckinPassScreen renders QR ticket pass and venue details',
    (tester) async {
      final state = AppState();
      state.currentUser = GlobalUser(
        id: 'usr_9012',
        email: 'akira@reamino.app',
        globalName: 'Akira Sensei',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'kitsune',
        city: 'Cochabamba',
        country: 'Bolivia',
        isPremium: true,
        coinBalance: 500,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );
      const event = LocalEvent(
        id: 'evt_cbba_anime',
        city: 'Cochabamba',
        category: 'anime',
        title: 'Anime Expo Cochabamba',
        subtitle: 'Encuentro anual',
        description: 'Evento presencial de anime y cultura pop.',
        venue: 'FEICOBOL Pabellón Internacional',
        zone: 'Alalay, Cochabamba',
        dateDay: '24',
        dateMonth: 'NOV',
        timeLabel: '16:00',
        priceLabel: 'Bs. 45',
        showtimes: [],
        goingCount: 120,
        isGoing: true,
        isFeatured: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CheckinPassScreen(appState: state, event: event),
        ),
      );

      expect(find.text('Check-in Presencial'), findsOneWidget);
      expect(find.text('Anime Expo Cochabamba'), findsOneWidget);
      expect(find.textContaining('PASS-'), findsOneWidget);
    },
  );

  testWidgets(
    'Stitch VoiceRoomScreen and SoundboardSheet render live stage & FX pads',
    (tester) async {
      final state = AppState();
      state.currentUser = GlobalUser(
        id: 'usr_voice',
        email: 'akira@reamino.app',
        globalName: 'Akira',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'kitsune',
        coinBalance: 100,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(home: VoiceRoomScreen(appState: state)),
      );

      expect(
        find.text('Voice Lounge: Debatiendo Eventos, Anime & Tech 2026'),
        findsOneWidget,
      );
      expect(find.text('EN VIVO'), findsOneWidget);

      await tester.tap(find.byTooltip('Soundboard'));
      await tester.pumpAndSettle();

      expect(find.text('Soundboard en Vivo'), findsOneWidget);
      expect(find.text('Aplausos'), findsOneWidget);
    },
  );

  testWidgets(
    'Stitch CreateTribeScreen & SettingsNotificationsScreen render cleanly',
    (tester) async {
      final state = AppState();
      state.currentUser = GlobalUser(
        id: 'usr_cfg',
        email: 'akira@reamino.app',
        globalName: 'Akira',
        avatarColor: '#5B5BD6',
        avatarCharacter: 'samurai',
        city: 'Cochabamba',
        country: 'Bolivia',
        coinBalance: 250,
        blockedUserIds: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(home: CreateTribeScreen(appState: state)),
      );
      expect(find.text('Crear Tribu'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Lanzar Tribu en Re:Amino'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(home: SettingsNotificationsScreen(appState: state)),
      );
      expect(find.text('Ajustes y Notificaciones'), findsOneWidget);
      expect(find.text('Akira'), findsOneWidget);
    },
  );
}
