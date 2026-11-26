import 'package:material_ui/material_ui.dart';

import '../../core/services/integrations_config_service.dart';
import '../../core/widgets/stitch_ui.dart';

/// Developer / Settings screen to temporarily configure & securely persist
/// integration API keys (Spotify Client ID, Redirect URI, Google Web Client ID, etc.)
/// using flutter_secure_storage when not provided via compile-time environment variables.
class IntegrationsKeysScreen extends StatefulWidget {
  const IntegrationsKeysScreen({super.key});

  @override
  State<IntegrationsKeysScreen> createState() => _IntegrationsKeysScreenState();
}

class _IntegrationsKeysScreenState extends State<IntegrationsKeysScreen> {
  final _spotifyClientIdCtrl = TextEditingController();
  final _spotifyRedirectCtrl = TextEditingController();
  final _googleWebClientIdCtrl = TextEditingController();
  final _customApiKeyCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _obscureKeys = true;

  @override
  void initState() {
    super.initState();
    _loadKeys();
  }

  @override
  void dispose() {
    _spotifyClientIdCtrl.dispose();
    _spotifyRedirectCtrl.dispose();
    _googleWebClientIdCtrl.dispose();
    _customApiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKeys() async {
    final cfg = IntegrationsConfigService.instance;
    final spId = await cfg.getSpotifyClientId();
    final spRedir = await cfg.getSpotifyRedirectUri();
    final gId = await cfg.getGoogleWebClientId();
    final custom = await cfg.getCustomApiKey();
    if (!mounted) return;
    setState(() {
      _spotifyClientIdCtrl.text = spId;
      _spotifyRedirectCtrl.text = spRedir;
      _googleWebClientIdCtrl.text = gId;
      _customApiKeyCtrl.text = custom;
      _loading = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await IntegrationsConfigService.instance.saveAll(
        spotifyClientId: _spotifyClientIdCtrl.text,
        spotifyRedirectUri: _spotifyRedirectCtrl.text,
        googleWebClientId: _googleWebClientIdCtrl.text,
        customApiKey: _customApiKeyCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Credenciales guardadas de forma segura en el dispositivo.'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clearAll() async {
    await IntegrationsConfigService.instance.clearAll();
    if (!mounted) return;
    setState(() {
      _spotifyClientIdCtrl.clear();
      _spotifyRedirectCtrl.text =
          IntegrationsConfigService.defaultSpotifyRedirectUri;
      _googleWebClientIdCtrl.clear();
      _customApiKeyCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Credenciales locales eliminadas.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = StitchColors.accent(context);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Integraciones y API Keys',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _obscureKeys ? 'Mostrar claves' : 'Ocultar claves',
            onPressed: () => setState(() => _obscureKeys = !_obscureKeys),
            icon: Icon(
              _obscureKeys
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
            ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: StitchStickyGlassBar(
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _saving ? null : _clearAll,
                child: const Text('Limpiar'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StitchGlowButton(
                  label: 'Guardar credenciales',
                  icon: Icons.lock_outline_rounded,
                  busy: _saving,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
              children: [
                StitchCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: accent.withValues(alpha: 0.32),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, color: accent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Se almacenan cifradas en el dispositivo con flutter_secure_storage. Si las defines mediante variables de entorno (--dart-define), esas tendrán prioridad.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Spotify OAuth PKCE
                const Text(
                  'Spotify Web API (OAuth 2.0 PKCE)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Crea tu app en developer.spotify.com y registra nexus://callback como Redirect URI.',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                StitchCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      TextField(
                        controller: _spotifyClientIdCtrl,
                        obscureText: _obscureKeys,
                        decoration: const InputDecoration(
                          labelText: 'Spotify Client ID',
                          hintText: 'Ej: 3f8a9c12b4d5...',
                          prefixIcon: Icon(Icons.music_note_rounded, size: 19),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _spotifyRedirectCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Spotify Redirect URI',
                          hintText: 'nexus://callback',
                          prefixIcon: Icon(Icons.link_rounded, size: 19),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Google Sign-In
                const Text(
                  'Google Sign-In (Supabase Auth)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Opcional para login nativo Android. Si se deja vacío, la app usará el flujo OAuth seguro de Supabase.',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                StitchCard(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _googleWebClientIdCtrl,
                    obscureText: _obscureKeys,
                    decoration: const InputDecoration(
                      labelText: 'Google Web Client ID (OAuth)',
                      hintText: 'xxxx.apps.googleusercontent.com',
                      prefixIcon: Icon(Icons.account_circle_outlined, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Extra API key
                const Text(
                  'Clave adicional de pruebas',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 10),
                StitchCard(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _customApiKeyCtrl,
                    obscureText: _obscureKeys,
                    decoration: const InputDecoration(
                      labelText: 'API Key personalizada (opcional)',
                      hintText: 'Pega aquí una clave para pruebas locales',
                      prefixIcon: Icon(Icons.vpn_key_outlined, size: 19),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
