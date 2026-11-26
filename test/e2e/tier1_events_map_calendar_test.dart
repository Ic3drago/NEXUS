import 'dart:io';

import 'package:amino/core/utils/external_actions.dart';
import 'package:amino/core/widgets/editorial_cover_image.dart';
import 'package:amino/core/widgets/osm_venue_map.dart';
import 'package:amino/features/events/cbba_hub_screen.dart';
import 'package:amino/features/events/luma_event_detail_screen.dart';
import 'package:amino/models/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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

  testWidgets('F5 & F15: EditorialCoverImage surfaces, seeded events geo/.ics & sponsors', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    final eventsRes = await state.api.get('/api/v1/events');
    final rawEvents = (eventsRes['events'] as List).cast<Map<String, dynamic>>();
    final rawSponsors =
        (eventsRes['sponsors'] as List).cast<Map<String, dynamic>>();
    final catalogRes = await state.api.get('/api/v1/store/catalog');
    final catalogItems =
        (catalogRes['items'] as List).cast<Map<String, dynamic>>();

    // F15 checks (>= 5)
    expect(rawEvents.length, greaterThanOrEqualTo(4));
    expect(rawSponsors, isNotEmpty);
    for (final ev in rawEvents) {
      expect(ev['coverImageUrl'], isNotNull);
      expect(ev['latitude'], isA<num>());
      expect(ev['longitude'], isA<num>());
      expect(ev['icsPath'], startsWith('/api/v1/events/'));
      expect(ev['googleCalendarUrl'], contains('calendar.google.com'));
    }
    final dealsAndMerch = catalogItems.where(
      (i) => i['category'] == 'deal' || i['category'] == 'merch',
    );
    expect(dealsAndMerch, isNotEmpty);
    for (final item in dealsAndMerch) {
      final preview = item['previewConfig'] as Map<String, dynamic>;
      expect((preview['imageUrl'] as String?)?.isNotEmpty, isTrue);
    }

    // F5 checks (>= 5 opaque-box widget assertions on EditorialCoverImage & CbbaHubScreen)
    expect(
      EditorialCoverImage.curatedUrlForCategory('cine'),
      startsWith('https://'),
    );
    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: Column(
        children: [
          EditorialCoverImage(
            category: 'cine',
            height: 120,
            borderRadius: BorderRadius.circular(14),
            showScrim: true,
          ),
          const EditorialCoverImage(
            imageUrl: 'https://invalid.example.com/404.jpg',
            category: 'merch',
            height: 80,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EditorialCoverImage), findsNWidgets(2));
    expect(find.byType(ClipRRect), findsWidgets);
    expect(find.byType(Image), findsNWidgets(2));

    // Verify 404 fallback icon for offline category
    env.backend.simulateOfflineImages = true;
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: const EditorialCoverImage(
        imageUrl: 'https://invalid.example.com/404.jpg',
        category: 'cine',
        height: 100,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(EditorialCoverImage),
        matching: find.byIcon(Icons.local_movies_outlined),
      ),
      findsOneWidget,
    );

    env.backend.simulateOfflineImages = false;
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: CbbaHubScreen(appState: state),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsWidgets);
    expect(find.byType(EditorialCoverImage), findsWidgets);
  });

  testWidgets('F6 & F7: OsmVenueMap controls, expand modal & ExternalActions safe fallbacks', (
    tester,
  ) async {
    env.restore();
    env = installE2eHarness(urlLauncherCanLaunch: false);

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: const SingleChildScrollView(
        child: OsmVenueMap(
          latitude: -17.3935,
          longitude: -66.1570,
          venueName: 'Centro de Convenciones mARTadero',
          address: 'Calle 27 de Agosto y Ollantay',
          osmUrl:
              'https://www.openstreetmap.org/?mlat=-17.3935&mlon=-66.1570#map=16/-17.3935/-66.1570',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // F7 checks (>= 5)
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.text('OpenStreetMap'), findsOneWidget);
    expect(find.text('Centro de Convenciones mARTadero'), findsOneWidget);
    expect(find.text('Calle 27 de Agosto y Ollantay'), findsOneWidget);
    expect(find.text('-17.3935, -66.1570'), findsOneWidget);
    expect(find.byTooltip('Acercar'), findsOneWidget);
    expect(find.byTooltip('Alejar'), findsOneWidget);
    expect(find.byTooltip('Centrar en sede'), findsOneWidget);

    // Exercise zoom & recenter controls
    await tester.tap(find.byTooltip('Acercar'));
    await tester.pump();
    await tester.tap(find.byTooltip('Alejar'));
    await tester.pump();
    await tester.tap(find.byTooltip('Centrar en sede'));
    await tester.pump();

    // Expand modal sheet via 'Ampliar mapa'
    await tester.tap(find.byTooltip('Ampliar mapa'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir en OSM'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    // F6: Verify 'Mapa' button is enabled; on non-Windows MethodChannel mock verifies copy fallback without OS launch
    final mapButtonFinder = find.ancestor(
      of: find.text('Mapa'),
      matching: find.byWidgetPredicate((w) => w is OutlinedButton),
    );
    expect(mapButtonFinder, findsOneWidget);
    expect(tester.widget<OutlinedButton>(mapButtonFinder).onPressed, isNotNull);

    if (!Platform.isWindows) {
      await tester.tap(find.text('Mapa'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enlace de ubicación en OpenStreetMap copiado.'),
        findsOneWidget,
      );
      final clip = await Clipboard.getData('text/plain');
      expect(clip?.text, contains('openstreetmap.org'));
    }

    // F6: Test ExternalActions invalid/offline/inline-.ics fallbacks safely without popping real OS windows
    late BuildContext actionCtx;
    await pumpThemedScreen(
      tester,
      wrapInScaffold: true,
      child: Builder(
        builder: (ctx) {
          actionCtx = ctx;
          return const SizedBox.shrink();
        },
      ),
    );
    final badOk = await ExternalActions.openUrl(actionCtx, 'not-a-valid-url');
    await tester.pumpAndSettle();
    expect(badOk, isFalse);
    expect(find.text('Enlace no disponible todavía.'), findsOneWidget);
    ScaffoldMessenger.of(actionCtx).clearSnackBars();
    await tester.pump();

    await ExternalActions.downloadOrCopyIcs(
      actionCtx,
      icsUrl: '',
      eventTitle: 'DevFest',
    );
    await tester.pumpAndSettle();
    expect(find.text('Archivo .ics no disponible todavía.'), findsOneWidget);
    ScaffoldMessenger.of(actionCtx).clearSnackBars();
    await tester.pump();

    // Fetch real .ics payload via HTTP client (HttpOverrides) and pass to downloadOrCopyIcs clipboard fallback
    final icsHttp = await http.get(
      Uri.parse('http://localhost:8080/api/v1/events/evt_devfest_cbba_2026/calendar.ics'),
    );
    expect(icsHttp.statusCode, 200);
    await ExternalActions.downloadOrCopyIcs(
      actionCtx,
      icsUrl: '',
      eventTitle: 'DevFest',
      icsContent: icsHttp.body,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Evento .ics de "DevFest" copiado al portapapeles.'),
      findsOneWidget,
    );
    final icsClip = await Clipboard.getData('text/plain');
    expect(icsClip?.text, contains('BEGIN:VCALENDAR'));
  });

  testWidgets('F16 & F17: CbbaHubScreen filters, search, hero, cinema showtimes & cancellation', (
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

    // F16: Header, search, region segments, category filters
    expect(find.text('Eventos, Anime y Salas de Cine'), findsOneWidget);
    expect(find.text('Publicar'), findsOneWidget);
    expect(find.text('Todo'), findsOneWidget);
    expect(find.text('Latam'), findsOneWidget);
    expect(find.text('Global'), findsOneWidget);
    expect(find.text('Mi Agenda'), findsOneWidget);

    // F17: Featured hero card + RSVP button visible
    expect(find.text('DevFest Cochabamba 2026'), findsWidgets);
    expect(find.text('Asistiré'), findsWidgets);

    // Location picker bottom sheet
    await tester.tap(find.byTooltip('Cambiar ciudad'));
    await tester.pumpAndSettle();
    expect(find.text('Tu ubicación sugerida'), findsOneWidget);
    await tester.tap(find.text('La Paz, Bolivia'));
    await tester.pumpAndSettle();
    expect(state.currentUser?.city, 'La Paz');

    // Filter by Tech and search
    await tester.ensureVisible(find.text('Tech'));
    await tester.tap(find.text('Tech'));
    await tester.pumpAndSettle();
    expect(find.text('DevFest Cochabamba 2026'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'zzznomatch999');
    await tester.pumpAndSettle();
    expect(find.text('No hay eventos para este filtro todavía.'), findsOneWidget);

    // Clear search and test F17 cinema showtimes (>= 5 assertions)
    await tester.scrollUntilVisible(
      find.byType(TextField).first,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salas de Cine'));
    await tester.tap(find.text('Salas de Cine'));
    await tester.pumpAndSettle();
    expect(find.text('Ciclo Makoto Shinkai: Suzume'), findsWidgets);
    expect(find.textContaining('Prime Cinemas HuperMall'), findsWidgets);
    expect(find.textContaining('IMAX'), findsWidgets);
    expect(find.text('18:30'), findsOneWidget);
    expect(find.text('20:45'), findsOneWidget);

    await tester.ensureVisible(find.text('18:30'));
    await tester.tap(find.text('18:30'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Función 18:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    await tester.ensureVisible(find.text('20:45'));
    await tester.tap(find.text('20:45'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Función 20:45'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.text('20:45'));
    await tester.pumpAndSettle();
    expect(find.text('Reserva cancelada.'), findsOneWidget);
  });

  testWidgets('F18: Publish Event modal opens, validates and publishes event', (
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

    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(find.text('Publicar evento'), findsOneWidget);
    expect(find.text('Título del evento'), findsOneWidget);
    expect(find.text('Lugar / Sede'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Título del evento'),
      'Meetup Flutter Cbba',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Lugar / Sede'),
      'Centro Simón I. Patiño',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Publicar').last);
    await tester.tap(find.widgetWithText(FilledButton, 'Publicar').last);
    await tester.pumpAndSettle();

    expect(
      env.backend.callLog.any(
        (c) => c.method == 'POST' && c.uri.path == '/api/v1/events' && c.statusCode == 201,
      ),
      isTrue,
    );
    await tester.scrollUntilVisible(
      find.text('Meetup Flutter Cbba'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Meetup Flutter Cbba'), findsWidgets);
  });

  testWidgets('F6, F19 & F20: LumaEventDetailScreen cover, host, RSVP, OsmVenueMap & Calendar Sync HTTP .ics', (
    tester,
  ) async {
    final state = createLoggedInAppState();
    addTearDown(() => unmountAndDispose(tester, state));

    var event = sampleEvent(
      sponsor: const SponsorItem(
        id: 'sp_01',
        name: 'Cafe Typica',
        tier: 'Partner',
        tagline: 'Espresso y coworking',
        benefit: '20% off',
        accentColor: '#D9A441',
        iconKey: 'coffee',
        city: 'Cochabamba',
      ),
    );

    await setViewport(tester, kViewportMobile);
    await pumpThemedScreen(
      tester,
      child: LumaEventDetailScreen(
        appState: state,
        event: event,
        onToggleRsvp: (ev, {showtime}) async {
          final res = await state.api.post(
            '/api/v1/events/${ev.id}/rsvp',
            body: {'showtime': ?showtime},
          );
          event = LocalEvent.fromJson(
            Map<String, dynamic>.from(res['event'] as Map),
          );
          return event;
        },
      ),
    );
    await tester.pumpAndSettle();

    // F19 checks (>= 5)
    expect(find.text('Cochabamba, Bolivia'), findsOneWidget);
    expect(find.text('DevFest Cochabamba 2026'), findsOneWidget);
    expect(find.text('Organizado por GDG Cochabamba'), findsOneWidget);
    expect(find.text('28 NOV · 09:00 - 18:00'), findsOneWidget);
    expect(find.text('Registro'), findsOneWidget);
    expect(find.text('142 confirmados'), findsOneWidget);
    expect(find.text('Confirmar asistencia'), findsOneWidget);

    // Toggle RSVP
    await tester.ensureVisible(find.text('Confirmar asistencia'));
    await tester.tap(find.text('Confirmar asistencia'));
    await tester.pumpAndSettle();
    expect(find.text('Asistencia confirmada · En tu agenda'), findsOneWidget);
    expect(find.text('143 confirmados'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(find.text('Sincronizado'), findsOneWidget);

    // Scroll down to verify About, OsmVenueMap & Sponsor sections
    final listFinder = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Ubicación'),
      250,
      scrollable: listFinder,
    );
    expect(find.text('Acerca del evento'), findsOneWidget);
    expect(find.text('Ubicación'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(OsmVenueMap),
      250,
      scrollable: listFinder,
    );
    expect(find.byType(OsmVenueMap), findsOneWidget);

    // F20 & F6: Calendar Sync sheet & HTTP .ics endpoint check (via real http.get)
    await tester.tap(find.byTooltip('Sincronizar calendario'));
    await tester.pumpAndSettle();
    expect(find.text('Sincronizar evento'), findsOneWidget);
    expect(find.text('Google Calendar'), findsOneWidget);
    expect(find.text('Archivo .ics (Apple / Outlook)'), findsOneWidget);
    expect(find.text('Ubicación en OpenStreetMap'), findsOneWidget);

    await tester.tap(find.text('Archivo .ics (Apple / Outlook)'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    // Verify RFC 5545 calendar.ics response through HTTP transport (no env.backend.handle bypass)
    final icsResp = await http.get(
      Uri.parse('${state.api.baseUrl}${event.icsPath ?? '/api/v1/events/${event.id}/calendar.ics'}'),
    );
    expect(icsResp.statusCode, 200);
    expect(icsResp.headers['content-type'], contains('text/calendar'));
    expect(icsResp.body, contains('BEGIN:VCALENDAR'));
    expect(icsResp.body, contains('BEGIN:VEVENT'));
    expect(icsResp.body, contains('GEO:-17.3935;-66.157'));
    expect(icsResp.body, contains('END:VCALENDAR'));
  });
}
