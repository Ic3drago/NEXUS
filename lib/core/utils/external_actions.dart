import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Cross-platform helper for opening external calendar/map links and downloading or copying `.ics` invites.
/// Falls back cleanly to Clipboard + Spanish SnackBar on headless tests or restricted environments.
class ExternalActions {
  static Future<bool> openUrl(
    BuildContext context,
    String url, {
    String? copiedLabel,
  }) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Enlace no disponible todavía.')),
      );
      return false;
    }

    var launched = false;
    try {
      launched = await launchUrl(
        uri,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } catch (_) {
      launched = false;
    }

    if (launched) {
      return true;
    }

    await Clipboard.setData(ClipboardData(text: trimmed));
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(copiedLabel ?? 'Enlace copiado al portapapeles.'),
        ),
      );
    }
    return false;
  }

  static Future<void> downloadOrCopyIcs(
    BuildContext context, {
    required String icsUrl,
    required String eventTitle,
    String? icsContent,
  }) async {
    final trimmed = icsUrl.trim();
    final uri = Uri.tryParse(trimmed);
    final isValidHttp = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;

    if (isValidHttp) {
      var launched = false;
      try {
        launched = await launchUrl(
          uri,
          mode: kIsWeb
              ? LaunchMode.platformDefault
              : LaunchMode.externalApplication,
          webOnlyWindowName: '_blank',
        );
      } catch (_) {
        launched = false;
      }

      if (launched) {
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                'Archivo .ics de "$eventTitle" listo para tu calendario.',
              ),
            ),
          );
        }
        return;
      }
    }

    var payload = '';
    var copiedCalendarBody = false;
    final inlineContent = (icsContent ?? '').trim();
    if (inlineContent.contains('BEGIN:VCALENDAR')) {
      payload = inlineContent;
      copiedCalendarBody = true;
    } else if (isValidHttp) {
      try {
        final res = await http.get(uri).timeout(const Duration(seconds: 3));
        if (res.statusCode == 200 && res.body.contains('BEGIN:VCALENDAR')) {
          payload = res.body;
          copiedCalendarBody = true;
        }
      } catch (_) {
        // Fall through to copying the valid .ics URL.
      }
    }

    if (!copiedCalendarBody && isValidHttp) {
      payload = trimmed;
    }

    if (payload.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Archivo .ics no disponible todavía.')),
        );
      }
      return;
    }

    await Clipboard.setData(ClipboardData(text: payload));
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            copiedCalendarBody
                ? 'Evento .ics de "$eventTitle" copiado al portapapeles.'
                : 'Enlace .ics de "$eventTitle" copiado al portapapeles.',
          ),
        ),
      );
    }
  }
}
