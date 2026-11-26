import 'dart:io';

import 'package:amino/core/theme/app_theme.dart';
import 'package:amino/core/widgets/osm_venue_map.dart';
import 'package:amino/features/acm/acm_panel_screen.dart';
import 'package:amino/features/auth/auth_screen.dart';
import 'package:amino/features/auth/welcome_transition_screen.dart';
import 'package:amino/features/billing/premium_checkout_screen.dart';
import 'package:amino/features/chat/chat_room_screen.dart';
import 'package:amino/features/community/community_shell_screen.dart';
import 'package:amino/features/content/blog_detail_screen.dart';
import 'package:amino/features/content/blog_editor_screen.dart';
import 'package:amino/features/content/wiki_detail_screen.dart';
import 'package:amino/features/content/wiki_editor_screen.dart';
import 'package:amino/features/events/cbba_hub_screen.dart';
import 'package:amino/features/events/luma_event_detail_screen.dart';
import 'package:amino/features/global/global_home_screen.dart';
import 'package:amino/features/help/re_amino_helper_screen.dart';
import 'package:amino/features/onboarding/onboarding_screen.dart';
import 'package:amino/features/profile/community_profile_screen.dart';
import 'package:amino/features/quizzes/quiz_editor_screen.dart';
import 'package:amino/features/quizzes/quiz_play_screen.dart';
import 'package:amino/features/shared_folder/shared_folder_screen.dart';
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

  group('Tier 2 — Viewport & textScaler: 1.3 overflow sweeps', () {
    for (final entry in <String, Size>{
      '360x780': kViewportCompact,
      '390x844': kViewportMobile,
    }.entries) {
      testWidgets('Entry & GlobalShell (${entry.key} @ textScale 1.3) zero errors/overflow', (
        tester,
      ) async {
        final state = createLoggedInAppState();
        addTearDown(() => unmountAndDispose(tester, state));

        final errors = await captureFlutterErrors(tester, () async {
          await setViewport(tester, entry.value, textScale: 1.3);

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: AuthScreen(appState: state),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Crear cuenta'));
          await tester.tap(find.text('Crear cuenta'));
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: OnboardingScreen(appState: state),
          );
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: ReAminoHelperScreen(appState: state),
          );
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: GlobalHomeScreen(appState: state),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Explorar'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Cuenta'));
          await tester.pumpAndSettle();
        });

        expect(
          errors,
          isEmpty,
          reason: 'Unexpected FlutterError at ${entry.key} textScale=1.3: $errors',
        );
      });

      testWidgets('CbbaHubScreen (${entry.key} @ textScale 1.3, all tabs & scroll) zero errors/overflow', (
        tester,
      ) async {
        final state = createLoggedInAppState();
        addTearDown(() => unmountAndDispose(tester, state));

        final errors = await captureFlutterErrors(tester, () async {
          await setViewport(tester, entry.value, textScale: 1.3);
          await pumpThemedScreen(
            tester,
            wrapInScaffold: true,
            textScale: 1.3,
            child: CbbaHubScreen(appState: state),
          );
          await tester.pumpAndSettle();

          // Scroll Todo view below the fold
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -360));
          await tester.pumpAndSettle();
          await tester.drag(find.byType(Scrollable).first, const Offset(0, 360));
          await tester.pumpAndSettle();

          // Salas de Cine tab
          await tester.ensureVisible(find.text('Salas de Cine'));
          await tester.tap(find.text('Salas de Cine'));
          await tester.pumpAndSettle();

          // Mi Agenda filter
          await tester.ensureVisible(find.text('Mi Agenda'));
          await tester.tap(find.text('Mi Agenda'));
          await tester.pumpAndSettle();
        });

        expect(
          errors,
          isEmpty,
          reason: 'CbbaHubScreen FlutterError at ${entry.key} textScale=1.3: $errors',
        );
      });

      testWidgets('LumaEventDetailScreen (${entry.key} @ textScale 1.3, scrolled to OsmVenueMap & sponsor) zero errors/overflow', (
        tester,
      ) async {
        final state = createLoggedInAppState();
        addTearDown(() => unmountAndDispose(tester, state));

        final errors = await captureFlutterErrors(tester, () async {
          await setViewport(tester, entry.value, textScale: 1.3);
          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: LumaEventDetailScreen(
              appState: state,
              event: sampleEvent(
                showtimes: const ['18:30', '20:45'],
                sponsor: const SponsorItem(
                  id: 'sp_01',
                  name: 'Cafe Typica',
                  tier: 'Partner',
                  tagline: 'Espresso y coworking',
                  benefit: '20% off en bebidas',
                  accentColor: '#D9A441',
                  iconKey: 'coffee',
                  city: 'Cochabamba',
                ),
              ),
              onToggleRsvp: (ev, {showtime}) async => ev,
            ),
          );
          await tester.pumpAndSettle();

          final scrollable = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(
            find.byType(OsmVenueMap),
            240,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.textContaining('Cafe Typica'),
            240,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();
        });

        expect(
          errors,
          isEmpty,
          reason:
              'LumaEventDetailScreen FlutterError at ${entry.key} textScale=1.3: $errors',
        );
      });

      testWidgets('Community, Content, Chat, Store, Checkout & ACM (${entry.key} @ textScale 1.3, all tabs & scrolls) zero errors/overflow', (
        tester,
      ) async {
        final state = createLoggedInAppState();
        final comm = sampleCommunity();
        final prof = sampleProfile();
        addTearDown(() => unmountAndDispose(tester, state));

        final errors = await captureFlutterErrors(tester, () async {
          await setViewport(tester, entry.value, textScale: 1.3);

          // CommunityShellScreen across all 4 tabs
          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: CommunityShellScreen(appState: state, initialCommunity: comm),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          for (final tabLabel in const ['Chats', 'Wiki', 'Más']) {
            await tester.tap(
              find.descendant(of: find.byType(TabBar), matching: find.text(tabLabel)),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
          }

          // Content & Chat & Profile & ACM
          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: BlogDetailScreen(
              appState: state,
              community: comm,
              myProfile: prof,
              initialPost: samplePost(),
            ),
          );
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: WikiDetailScreen(
              appState: state,
              community: comm,
              myProfile: prof,
              initialWiki: samplePost(
                id: 'post_wiki_01',
                postType: 'wiki',
                title: 'Archivo Studio Ghibli',
                wikiStatus: 'submitted',
              ),
            ),
          );
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: ChatRoomScreen(
              appState: state,
              thread: sampleThread(),
              communityAccent: AppTheme.brandIndigo,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: CommunityProfileScreen(
              appState: state,
              community: comm,
              memberId: 'mem_member_02',
              myProfile: prof,
            ),
          );
          await tester.pumpAndSettle();

          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: AcmPanelScreen(
              appState: state,
              community: comm,
              myProfile: prof,
            ),
          );
          await tester.pumpAndSettle();
          for (final acmTab in const ['Estética', 'Broadcast', 'Auditoría']) {
            await tester.tap(find.text(acmTab));
            await tester.pumpAndSettle();
          }

          // StoreScreen across all 5 tabs
          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: StoreScreen(appState: state, community: comm),
          );
          await tester.pumpAndSettle();
          for (final storeTab in const ['Rebajas', 'Merch', 'Cosméticos', 'Club VIP']) {
            await tester.tap(find.text(storeTab));
            await tester.pumpAndSettle();
          }

          // PremiumCheckoutScreen: QR Bolivia, Tarjeta (scrolled to inputs), PayPal
          await pumpThemedScreen(
            tester,
            textScale: 1.3,
            child: PremiumCheckoutScreen(appState: state),
          );
          await tester.pumpAndSettle();
          final checkoutScroll = find.byType(Scrollable).last;
          await tester.scrollUntilVisible(
            find.text('Tarjeta'),
            180,
            scrollable: checkoutScroll,
          );
          await tester.drag(checkoutScroll, const Offset(0, -180));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Tarjeta'));
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.widgetWithText(TextField, 'CVV'),
            180,
            scrollable: checkoutScroll,
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('PayPal'),
            -180,
            scrollable: checkoutScroll,
          );
          await tester.tap(find.text('PayPal'));
          await tester.pumpAndSettle();
        });

        expect(
          errors,
          isEmpty,
          reason: 'Unexpected FlutterError at ${entry.key} textScale=1.3: $errors',
        );
      });
    }
  });

  group('Tier 2 — Light & Dark Contrast + Brand Palette Integrity', () {
    test('Dark & Light ColorSchemes, goldFor, calmAccent & chat bubbles satisfy >= 4.5:1 contrast', () {
      for (final brightness in Brightness.values) {
        final theme = AppTheme.buildTheme(brightness: brightness);
        final cs = theme.colorScheme;

        final textOnSurface = contrastRatio(cs.onSurface, cs.surface);
        final textOnCanvas =
            contrastRatio(cs.onSurface, theme.scaffoldBackgroundColor);
        final variantOnSurface =
            contrastRatio(cs.onSurfaceVariant, cs.surface);
        final variantOnCanvas =
            contrastRatio(cs.onSurfaceVariant, theme.scaffoldBackgroundColor);
        final onPrimaryVsPrimary = contrastRatio(cs.onPrimary, cs.primary);
        final onErrorVsError = contrastRatio(
          cs.onErrorContainer,
          cs.errorContainer,
        );
        final gold = AppTheme.goldFor(brightness);
        final goldOnSurface = contrastRatio(gold, cs.surface);
        final goldOnCanvas = contrastRatio(gold, theme.scaffoldBackgroundColor);

        expect(
          textOnSurface,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness onSurface/surface contrast too low: $textOnSurface',
        );
        expect(
          textOnCanvas,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness onSurface/canvas contrast too low: $textOnCanvas',
        );
        expect(
          variantOnSurface,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness onSurfaceVariant/surface contrast too low: $variantOnSurface',
        );
        expect(
          variantOnCanvas,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness onSurfaceVariant/canvas contrast too low: $variantOnCanvas',
        );
        expect(
          onPrimaryVsPrimary,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness primary button contrast too low: $onPrimaryVsPrimary',
        );
        expect(
          onErrorVsError,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness errorContainer contrast too low: $onErrorVsError',
        );
        expect(
          goldOnSurface,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness goldFor/surface contrast too low: $goldOnSurface',
        );
        expect(
          goldOnCanvas,
          greaterThanOrEqualTo(4.5),
          reason: '$brightness goldFor/canvas contrast too low: $goldOnCanvas',
        );

        for (final seed in const [
          Color(0xFF5B5BD6),
          Color(0xFF0D9488),
          Color(0xFFE11D48),
          Color(0xFFF59E0B),
          Color(0xFF38BDF8),
        ]) {
          final accent = calmAccent(seed, brightness: brightness);
          expect(
            contrastRatio(accent, cs.surface),
            greaterThanOrEqualTo(4.5),
            reason: '$brightness calmAccent($seed) on surface too low',
          );
        }
      }

      for (final bubbleId in const ['bubble_cyber', 'bubble_gold', 'bubble_sakura']) {
        final style = resolveChatBubbleStyle(bubbleId)!;
        expect(
          contrastRatio(style.text, style.bg),
          greaterThanOrEqualTo(4.5),
          reason: 'Chat bubble $bubbleId text/bg contrast too low',
        );
      }
    });
  });

  group('Tier 2 — Zero Unicode Emoji Verification (Static & Runtime)', () {
    test('lib/ contains zero Unicode emoji/dingbat UI strings (excluding re_icons.dart lookup keys)', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final violations = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normPath = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trimLeft();
          if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
          if (normPath.endsWith('lib/core/theme/re_icons.dart') &&
              trimmed.startsWith('case ')) {
            continue;
          }
          final matches = kUnicodeEmojiRegex.allMatches(line);
          if (matches.isNotEmpty) {
            final chars = matches.map((m) => m.group(0)!).join(',');
            violations.add('$normPath:${i + 1} -> [$chars] in "$trimmed"');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Found Unicode emoji/dingbat UI chrome in lib/:\n${violations.join('\n')}',
      );
    });

    testWidgets('Rendered screens and secondary tabs emit zero Unicode emojis in Text/RichText widgets', (
      tester,
    ) async {
      final state = createLoggedInAppState();
      final comm = sampleCommunity();
      final prof = sampleProfile();
      addTearDown(() => unmountAndDispose(tester, state));

      await setViewport(tester, kViewportMobile);
      final renderedViolations = <String>[];

      void checkRendered(String screenLabel) {
        for (final text in collectRenderedStrings(tester)) {
          if (kUnicodeEmojiRegex.hasMatch(text)) {
            renderedViolations.add('$screenLabel: "$text"');
          }
        }
      }

      // Auth (login + register)
      await pumpThemedScreen(tester, child: AuthScreen(appState: state));
      await tester.pumpAndSettle();
      checkRendered('AuthScreen(login)');
      await tester.ensureVisible(find.text('Crear cuenta'));
      await tester.tap(find.text('Crear cuenta'));
      await tester.pumpAndSettle();
      checkRendered('AuthScreen(register)');

      // Onboarding
      await pumpThemedScreen(tester, child: OnboardingScreen(appState: state));
      await tester.pumpAndSettle();
      checkRendered('OnboardingScreen');

      // WelcomeTransitionScreen
      await pumpThemedScreen(
        tester,
        child: WelcomeTransitionScreen(user: state.currentUser!, onComplete: () {}),
      );
      await tester.pump(const Duration(milliseconds: 300));
      checkRendered('WelcomeTransitionScreen');

      // Helper
      await pumpThemedScreen(tester, child: ReAminoHelperScreen(appState: state));
      await tester.pumpAndSettle();
      checkRendered('ReAminoHelperScreen');

      // GlobalHomeScreen (Espacios, Explorar, Cuenta)
      await pumpThemedScreen(tester, child: GlobalHomeScreen(appState: state));
      await tester.pumpAndSettle();
      checkRendered('GlobalHomeScreen(Espacios)');
      await tester.tap(find.text('Explorar'));
      await tester.pumpAndSettle();
      checkRendered('GlobalHomeScreen(Explorar)');
      await tester.tap(find.text('Cuenta'));
      await tester.pumpAndSettle();
      checkRendered('GlobalHomeScreen(Cuenta)');

      // CbbaHubScreen (Todo, Salas de Cine, Mi Agenda)
      await pumpThemedScreen(
        tester,
        wrapInScaffold: true,
        child: CbbaHubScreen(appState: state),
      );
      await tester.pumpAndSettle();
      checkRendered('CbbaHubScreen(Todo)');
      await tester.ensureVisible(find.text('Salas de Cine'));
      await tester.tap(find.text('Salas de Cine'));
      await tester.pumpAndSettle();
      checkRendered('CbbaHubScreen(Salas de Cine)');
      await tester.ensureVisible(find.text('Mi Agenda'));
      await tester.tap(find.text('Mi Agenda'));
      await tester.pumpAndSettle();
      checkRendered('CbbaHubScreen(Mi Agenda)');

      // LumaEventDetailScreen
      await pumpThemedScreen(
        tester,
        child: LumaEventDetailScreen(
          appState: state,
          event: sampleEvent(),
          onToggleRsvp: (ev, {showtime}) async => ev,
        ),
      );
      await tester.pumpAndSettle();
      checkRendered('LumaEventDetailScreen');

      // CommunityShellScreen (Inicio, Chats, Wiki, Más)
      await pumpThemedScreen(
        tester,
        child: CommunityShellScreen(appState: state, initialCommunity: comm),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      checkRendered('CommunityShellScreen(Inicio)');
      for (final tabLabel in const ['Chats', 'Wiki', 'Más']) {
        await tester.tap(
          find.descendant(of: find.byType(TabBar), matching: find.text(tabLabel)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        checkRendered('CommunityShellScreen($tabLabel)');
      }

      // Content, Profile, Chat, Folder, Quizzes, ACM
      await pumpThemedScreen(
        tester,
        child: BlogDetailScreen(
          appState: state,
          community: comm,
          myProfile: prof,
          initialPost: samplePost(),
        ),
      );
      await tester.pumpAndSettle();
      checkRendered('BlogDetailScreen');

      await pumpThemedScreen(
        tester,
        child: BlogEditorScreen(appState: state, community: comm),
      );
      await tester.pumpAndSettle();
      checkRendered('BlogEditorScreen');

      await pumpThemedScreen(
        tester,
        child: WikiDetailScreen(
          appState: state,
          community: comm,
          myProfile: prof,
          initialWiki: samplePost(
            id: 'post_wiki_01',
            postType: 'wiki',
            title: 'Archivo Studio Ghibli',
            wikiStatus: 'submitted',
          ),
        ),
      );
      await tester.pumpAndSettle();
      checkRendered('WikiDetailScreen');

      await pumpThemedScreen(
        tester,
        child: WikiEditorScreen(appState: state, community: comm),
      );
      await tester.pumpAndSettle();
      checkRendered('WikiEditorScreen');

      await pumpThemedScreen(
        tester,
        child: CommunityProfileScreen(
          appState: state,
          community: comm,
          memberId: 'mem_member_02',
          myProfile: prof,
        ),
      );
      await tester.pumpAndSettle();
      checkRendered('CommunityProfileScreen');

      await pumpThemedScreen(
        tester,
        child: ChatRoomScreen(
          appState: state,
          thread: sampleThread(),
          communityAccent: AppTheme.brandIndigo,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      checkRendered('ChatRoomScreen');

      await pumpThemedScreen(
        tester,
        wrapInScaffold: true,
        child: SharedFolderTab(appState: state, community: comm),
      );
      await tester.pumpAndSettle();
      checkRendered('SharedFolderTab');

      await pumpThemedScreen(
        tester,
        child: QuizPlayScreen(
          appState: state,
          community: comm,
          quizSummary: sampleQuizSummary(),
        ),
      );
      await tester.pumpAndSettle();
      checkRendered('QuizPlayScreen');

      await pumpThemedScreen(
        tester,
        child: QuizEditorScreen(appState: state, community: comm),
      );
      await tester.pumpAndSettle();
      checkRendered('QuizEditorScreen');

      await pumpThemedScreen(
        tester,
        child: AcmPanelScreen(appState: state, community: comm, myProfile: prof),
      );
      await tester.pumpAndSettle();
      checkRendered('AcmPanelScreen(Reportes)');
      for (final acmTab in const ['Estética', 'Broadcast', 'Auditoría']) {
        await tester.tap(find.text(acmTab));
        await tester.pumpAndSettle();
        checkRendered('AcmPanelScreen($acmTab)');
      }

      // StoreScreen (all 5 tabs)
      await pumpThemedScreen(
        tester,
        child: StoreScreen(appState: state, community: comm),
      );
      await tester.pumpAndSettle();
      checkRendered('StoreScreen(Rewards)');
      for (final storeTab in const ['Rebajas', 'Merch', 'Cosméticos', 'Club VIP']) {
        await tester.tap(find.text(storeTab));
        await tester.pumpAndSettle();
        checkRendered('StoreScreen($storeTab)');
      }

      // PremiumCheckoutScreen
      await pumpThemedScreen(tester, child: PremiumCheckoutScreen(appState: state));
      await tester.pumpAndSettle();
      checkRendered('PremiumCheckoutScreen(QR Bolivia)');
      await tester.scrollUntilVisible(
        find.text('Tarjeta'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tarjeta'));
      await tester.pumpAndSettle();
      checkRendered('PremiumCheckoutScreen(Tarjeta)');
      await tester.tap(find.text('PayPal'));
      await tester.pumpAndSettle();
      checkRendered('PremiumCheckoutScreen(PayPal)');

      expect(
        renderedViolations,
        isEmpty,
        reason: 'Runtime rendered text contains Unicode emojis:\n${renderedViolations.join('\n')}',
      );
    });
  });
}
