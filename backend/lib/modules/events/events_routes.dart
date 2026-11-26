import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/bcuis_sanitizer.dart';
import '../../core/http_utils.dart';
import '../../core/middleware.dart';
import '../../data/database.dart';

/// Cochabamba Local Events (Tech, Cultura/Comunidad), Cinema Halls (Salas de Cine) & Sponsors
class EventsModule {
  EventsModule(this.db);

  final AppDatabase db;
  final Uuid _uuid = const Uuid();

  Router get router {
    final r = Router();
    r.get('/events', _listEvents);
    r.post('/events', _createEvent);
    r.post('/events/<eventId>/rsvp', _toggleRsvp);
    r.get('/events/<eventId>/calendar.ics', _downloadCalendarIcs);
    r.get('/sponsors', _listSponsors);
    return r;
  }

  String _formatIcsUtc(DateTime dt) {
    final u = dt.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
  }

  String _escapeIcs(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll('\n', '\\n')
      .replaceAll(',', '\\,')
      .replaceAll(';', '\\;');

  Map<String, dynamic> _enrichEvent(Map<String, dynamic> ev, {String? userId}) {
    final eid = ev['id'] as String;
    final rsvpMap = db.eventRsvps[eid] ?? const <String, String>{};
    final sponsorId = ev['sponsorId'] as String?;
    final sponsor = sponsorId != null ? db.sponsors[sponsorId] : null;
    final isGoing = userId != null && rsvpMap.containsKey(userId);
    final lat = (ev['latitude'] as num?)?.toDouble() ?? -17.3895;
    final lng = (ev['longitude'] as num?)?.toDouble() ?? -66.1568;
    final address = (ev['address'] as String?) ??
        (ev['zone'] as String?) ??
        '${ev['city'] ?? 'Cochabamba'}, ${ev['country'] ?? 'Bolivia'}';
    final hostName =
        (ev['hostName'] as String?) ?? (sponsor?['name'] as String?) ?? 'Comunidad Re:Amino';
    final startsAt = DateTime.tryParse((ev['startsAt'] as String?) ?? '') ??
        DateTime.now().toUtc().add(const Duration(days: 7));
    final endsAt = startsAt.add(const Duration(hours: 3));
    final locationText = '${ev['venue'] ?? ''}, $address';

    final googleCalUrl = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': '${ev['title'] ?? 'Evento Re:Amino'}',
      'dates': '${_formatIcsUtc(startsAt)}/${_formatIcsUtc(endsAt)}',
      'details': '${ev['subtitle'] ?? ''}\n\n${ev['description'] ?? ''}',
      'location': locationText,
    }).toString();

    final osmUrl =
        'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=16/$lat/$lng';

    return {
      ...ev,
      'latitude': lat,
      'longitude': lng,
      'address': address,
      'hostName': hostName,
      'googleCalendarUrl': googleCalUrl,
      'osmUrl': osmUrl,
      'icsPath': '/api/v1/events/$eid/calendar.ics',
      'goingCount':
          rsvpMap.length + ((ev['seedGoingBase'] as num?)?.toInt() ?? 0),
      'isGoing': isGoing,
      'myShowtime': userId != null ? rsvpMap[userId] : null,
      'sponsor': sponsor,
    };
  }

  Future<Response> _listEvents(Request request) async {
    final userId = request.context[ctxUserIdKey] as String?;
    final category = (request.url.queryParameters['category'] ?? 'all')
        .toLowerCase();
    final region = (request.url.queryParameters['region'] ?? 'all')
        .toLowerCase();
    final q = (request.url.queryParameters['q'] ?? '').trim().toLowerCase();

    final list =
        db.localEvents.values.where((ev) {
          if (category != 'all' &&
              (ev['category'] as String).toLowerCase() != category) {
            return false;
          }
          if (region != 'all') {
            final evRegion = ((ev['region'] as String?) ?? 'bolivia')
                .toLowerCase();
            if (evRegion != region) return false;
          }
          if (q.isNotEmpty) {
            final hay =
                '${ev['title']} ${ev['subtitle']} ${ev['venue']} ${ev['zone']} ${ev['city']} ${ev['country'] ?? ''} ${ev['category']}'
                    .toLowerCase();
            if (!hay.contains(q)) return false;
          }
          return true;
        }).toList()..sort((a, b) {
          final fa = a['isFeatured'] == true ? 1 : 0;
          final fb = b['isFeatured'] == true ? 1 : 0;
          if (fa != fb) return fb.compareTo(fa);
          return (a['startsAt'] as String).compareTo(b['startsAt'] as String);
        });

    final user = userId != null ? db.users[userId] : null;
    final userCity = (user?['city'] as String?) ?? 'Cochabamba';
    final userCountry = (user?['country'] as String?) ?? 'Bolivia';
    final userRegion = (user?['region'] as String?) ?? 'bolivia';
    final interests = List<String>.from(
      (user?['interests'] as List?) ?? const [],
    ).map((e) => e.toLowerCase()).toList();

    final enrichedAll =
        db.localEvents.values
            .map((e) => _enrichEvent(e, userId: userId))
            .toList()
          ..sort(
            (a, b) =>
                (a['startsAt'] as String).compareTo(b['startsAt'] as String),
          );

    // Suggested events near the user's selected city/country/region
    final nearby = enrichedAll.where((ev) {
      final evCity = ((ev['city'] as String?) ?? '').toLowerCase();
      final evCountry = ((ev['country'] as String?) ?? '').toLowerCase();
      final evReg = ((ev['region'] as String?) ?? 'bolivia').toLowerCase();
      return evCity == userCity.toLowerCase() ||
          evCountry == userCountry.toLowerCase() ||
          evReg == userRegion.toLowerCase();
    }).toList();

    // Global/cross-border recommendations ranked by user interests
    final globalRecs = enrichedAll.where((ev) {
      final evCity = ((ev['city'] as String?) ?? '').toLowerCase();
      if (evCity == userCity.toLowerCase()) return false;
      if (interests.isEmpty) return true;
      final hay = '${ev['category']} ${ev['title']} ${ev['subtitle']}'
          .toLowerCase();
      return interests.any((interest) {
        if (interest.contains('anime') && hay.contains('anime')) return true;
        if (interest.contains('tec') &&
            (hay.contains('tech') ||
                hay.contains('flutter') ||
                hay.contains('dev')))
          return true;
        if (interest.contains('cine') && hay.contains('cine')) return true;
        if (interest.contains('arte') &&
            (hay.contains('arte') || hay.contains('ilustr')))
          return true;
        if (interest.contains('música') &&
            (hay.contains('música') || hay.contains('anisong')))
          return true;
        if (interest.contains('rol') && hay.contains('rol')) return true;
        return false;
      });
    }).toList();

    return jsonOk({
      'city': '$userCity, $userCountry',
      'userLocation': {
        'city': userCity,
        'country': userCountry,
        'region': userRegion,
      },
      'events': list.map((e) => _enrichEvent(e, userId: userId)).toList(),
      'nearbyEvents': nearby,
      'recommendedGlobalEvents': globalRecs.isNotEmpty
          ? globalRecs
          : enrichedAll
                .where((e) => e['region'] != userRegion)
                .take(5)
                .toList(),
      'sponsors': db.sponsors.values.toList(),
    });
  }

  Future<Response> _createEvent(Request request) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);
    final body = await readJsonBody(request);

    final category = ((body['category'] as String?) ?? 'tech').toLowerCase();
    if (!const {'tech', 'evento', 'cine', 'anime'}.contains(category)) {
      throw const ApiException(
        400,
        'INVALID_CATEGORY',
        'Categoría inválida: tech, evento, cine o anime.',
      );
    }
    final city = BcuisSanitizer.sanitizePlainText(
      (body['city'] as String?) ?? 'Cochabamba',
      maxLength: 50,
    );
    final country = BcuisSanitizer.sanitizePlainText(
      (body['country'] as String?) ?? 'Bolivia',
      maxLength: 50,
    );
    final region = ((body['region'] as String?) ?? 'bolivia').toLowerCase();
    final title = BcuisSanitizer.sanitizePlainText(
      (body['title'] as String?) ?? '',
      maxLength: 100,
    );
    final subtitle = BcuisSanitizer.sanitizePlainText(
      (body['subtitle'] as String?) ?? '',
      maxLength: 140,
    );
    final description = BcuisSanitizer.sanitizePlainText(
      (body['description'] as String?) ?? '',
      maxLength: 600,
    );
    final venue = BcuisSanitizer.sanitizePlainText(
      (body['venue'] as String?) ?? '',
      maxLength: 90,
    );
    final zone = BcuisSanitizer.sanitizePlainText(
      (body['zone'] as String?) ?? 'Cochabamba',
      maxLength: 80,
    );
    final dateDay = BcuisSanitizer.sanitizePlainText(
      (body['dateDay'] as String?) ?? '15',
      maxLength: 4,
    );
    final dateMonth = BcuisSanitizer.sanitizePlainText(
      (body['dateMonth'] as String?) ?? 'DIC',
      maxLength: 6,
    ).toUpperCase();
    final timeLabel = BcuisSanitizer.sanitizePlainText(
      (body['timeLabel'] as String?) ?? '19:00',
      maxLength: 40,
    );
    final priceLabel = BcuisSanitizer.sanitizePlainText(
      (body['priceLabel'] as String?) ?? 'Gratuito',
      maxLength: 40,
    );

    if (title.length < 3 || venue.length < 2) {
      throw const ApiException(
        400,
        'INVALID_EVENT',
        'Indica título y lugar en Cochabamba.',
      );
    }

    final rawTimes = (body['showtimes'] as List?) ?? const [];
    final showtimes = rawTimes
        .map(
          (e) => BcuisSanitizer.sanitizePlainText(e.toString(), maxLength: 16),
        )
        .where((e) => e.isNotEmpty)
        .take(6)
        .toList();

    final eid = 'evt_${_uuid.v4().substring(0, 10)}';
    final now = DateTime.now().toUtc();

    final created = await db.transaction(() {
      final ev = {
        'id': eid,
        'city': city.isEmpty ? 'Cochabamba' : city,
        'country': country.isEmpty ? 'Bolivia' : country,
        'region': const {'bolivia', 'latam', 'global'}.contains(region)
            ? region
            : 'bolivia',
        'category': category,
        'title': title,
        'subtitle': subtitle.isEmpty
            ? 'Evento comunitario en Cochabamba'
            : subtitle,
        'description': description.isEmpty
            ? 'Organizado por miembros de Nexus Cbba.'
            : description,
        'venue': venue,
        'zone': zone,
        'address': BcuisSanitizer.sanitizePlainText(
          (body['address'] as String?) ?? zone,
          maxLength: 140,
        ),
        'hostName': BcuisSanitizer.sanitizePlainText(
          (body['hostName'] as String?) ?? 'Comunidad Re:Amino',
          maxLength: 70,
        ),
        'latitude': (body['latitude'] as num?)?.toDouble() ?? -17.3895,
        'longitude': (body['longitude'] as num?)?.toDouble() ?? -66.1568,
        'startsAt': now.add(const Duration(days: 7)).toIso8601String(),
        'dateDay': dateDay,
        'dateMonth': dateMonth,
        'timeLabel': timeLabel,
        'priceLabel': priceLabel,
        'coverImageUrl':
            body['coverImageUrl'] ??
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1000&q=80',
        'cinemaFormat': body['cinemaFormat'],
        'showtimes': showtimes,
        'sponsorId': null,
        'communityId': body['communityId'],
        'isFeatured': false,
        'seedGoingBase': 0,
        'createdAt': now.toIso8601String(),
      };
      db.localEvents[eid] = ev;
      db.eventRsvps[eid] = {
        userId: showtimes.isNotEmpty ? showtimes.first : '',
      };
      return ev;
    });

    return jsonOk({
      'event': _enrichEvent(created, userId: userId),
    }, statusCode: 201);
  }

  Future<Response> _toggleRsvp(Request request, String eventId) async {
    final userId = requireUserId(request);
    db.requireActiveUser(userId);
    final ev = db.localEvents[eventId];
    if (ev == null) {
      throw const ApiException(404, 'EVENT_NOT_FOUND', 'Evento no encontrado.');
    }

    final body = await readJsonBody(request);
    final selectedShowtime = (body['showtime'] as String?)?.trim() ?? '';

    final going = await db.transaction(() {
      final map = db.eventRsvps.putIfAbsent(eventId, () => <String, String>{});
      if (map.containsKey(userId) && selectedShowtime.isEmpty) {
        map.remove(userId);
        return false;
      } else if (map.containsKey(userId) && map[userId] == selectedShowtime) {
        map.remove(userId);
        return false;
      } else {
        map[userId] = selectedShowtime;
        return true;
      }
    });

    return jsonOk({
      'isGoing': going,
      'event': _enrichEvent(ev, userId: userId),
    });
  }

  Future<Response> _downloadCalendarIcs(Request request, String eventId) async {
    final ev = db.localEvents[eventId];
    if (ev == null) {
      throw const ApiException(404, 'EVENT_NOT_FOUND', 'Evento no encontrado.');
    }
    final enriched = _enrichEvent(ev);
    final startsAt = DateTime.tryParse((ev['startsAt'] as String?) ?? '') ??
        DateTime.now().toUtc().add(const Duration(days: 7));
    final endsAt = startsAt.add(const Duration(hours: 3));
    final lat = enriched['latitude'];
    final lng = enriched['longitude'];
    final ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//ReAmino//Events Calendar Sync//ES',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'BEGIN:VEVENT',
      'UID:$eventId@reamino.app',
      'DTSTAMP:${_formatIcsUtc(DateTime.now().toUtc())}',
      'DTSTART:${_formatIcsUtc(startsAt)}',
      'DTEND:${_formatIcsUtc(endsAt)}',
      'SUMMARY:${_escapeIcs((ev['title'] as String?) ?? 'Evento Re:Amino')}',
      'DESCRIPTION:${_escapeIcs('${ev['subtitle'] ?? ''}\n${ev['description'] ?? ''}')}',
      'LOCATION:${_escapeIcs('${ev['venue'] ?? ''}, ${enriched['address']}')}',
      'GEO:$lat;$lng',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n');

    return Response.ok(
      ics,
      headers: {
        'content-type': 'text/calendar; charset=utf-8',
        'content-disposition': 'attachment; filename="$eventId.ics"',
      },
    );
  }

  Future<Response> _listSponsors(Request request) async {
    final userId = requireUserId(request);
    final user = db.requireActiveUser(userId);
    final city = ((user['city'] as String?) ?? 'Cochabamba')
        .trim()
        .toLowerCase();
    final country = ((user['country'] as String?) ?? 'Bolivia')
        .trim()
        .toLowerCase();
    final localSponsors = db.sponsors.values
        .where((sponsor) {
          final sponsorCity = ((sponsor['city'] as String?) ?? '')
              .trim()
              .toLowerCase();
          final sponsorCountry =
              ((sponsor['country'] as String?) ??
                      (sponsorCity == 'cochabamba' ? 'Bolivia' : ''))
                  .trim()
                  .toLowerCase();
          return city.isNotEmpty &&
              country.isNotEmpty &&
              sponsorCity == city &&
              sponsorCountry == country;
        })
        .map((sponsor) => {...sponsor, 'isDemo': true, 'redeemable': false})
        .toList();

    return jsonOk({
      'city': user['city'],
      'country': user['country'],
      'sponsors': localSponsors,
    });
  }
}
