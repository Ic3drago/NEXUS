import 'package:material_ui/material_ui.dart';

import '../../core/theme/re_icons.dart';
import '../../state/app_state.dart';

class ReAminoHelperScreen extends StatefulWidget {
  const ReAminoHelperScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<ReAminoHelperScreen> createState() => _ReAminoHelperScreenState();
}

class _ReAminoHelperScreenState extends State<ReAminoHelperScreen> {
  final _messageCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_HelperMessage> _messages = [
    const _HelperMessage(
      text: '¡Hola! Soy la guía de Nexus. Puedo ayudarte a encontrar comunidades, personalizar tu perfil o descubrir eventos.',
      isUser: false,
    ),
  ];

  @override
  void dispose() {
    _messageCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _send([String? suggestion]) {
    final text = (suggestion ?? _messageCtrl.text).trim();
    if (text.isEmpty) return;
    setState(() {
      _messages
        ..add(_HelperMessage(text: text, isUser: true))
        ..add(_HelperMessage(text: _answer(text), isUser: false));
      _messageCtrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _answer(String prompt) {
    final query = prompt.toLowerCase();
    if (query.contains('inter') ||
        query.contains('perfil') ||
        query.contains('gust')) {
      return 'Puedes editar tu personaje, intereses y ubicación desde Cuenta → “Personaje, gustos y ubicación”. Tus intereses ayudan a personalizar las recomendaciones.';
    }
    if (query.contains('evento') ||
        query.contains('ciudad') ||
        query.contains('ubic')) {
      final user = widget.appState.currentUser;
      final cleanCity = user == null ? '' : ReIcons.cleanLabel(user.city);
      final cleanCountry = user == null ? '' : ReIcons.cleanLabel(user.country);
      final placeParts = [
        if (cleanCity.isNotEmpty) cleanCity,
        if (cleanCountry.isNotEmpty) cleanCountry,
      ];
      final place = placeParts.isEmpty ? 'tu ubicación' : placeParts.join(', ');
      return 'Abre la pestaña Eventos para descubrir actividades. La ubicación configurada es $place; puedes cambiarla desde Cuenta → “Personaje, gustos y ubicación”.';
    }
    if (query.contains('chat') ||
        query.contains('sala') ||
        query.contains('mensaje')) {
      return 'Entra en una comunidad para participar en sus salas de chat. También puedes abrir “Salas globales” con el icono del mundo en la parte superior.';
    }
    if (query.contains('cuenta') ||
        query.contains('registr') ||
        query.contains('empez') ||
        query.contains('empiez')) {
      return 'Para empezar, crea tu cuenta y completa los pasos de bienvenida: elige un personaje, selecciona tus intereses y configura tu ubicación. Luego explora y únete a una comunidad.';
    }
    if (query.contains('comunidad') ||
        query.contains('recom') ||
        query.contains('explor')) {
      final interests =
          (widget.appState.currentUser?.interests ?? const <String>[])
              .map((e) => ReIcons.cleanLabel(e))
              .where((e) => e.isNotEmpty)
              .toList();
      final preference = interests.isEmpty
          ? 'Elige tus intereses en Cuenta para afinar lo que ves.'
          : 'Tus intereses actuales son: ${interests.join(', ')}.';
      return 'Ve a Explorar para buscar comunidades y abre una para ver sus detalles antes de unirte. $preference';
    }
    if (query.contains('moneda') ||
        query.contains('billetera') ||
        query.contains('tienda')) {
      return 'Tu billetera está en la parte superior. En Cuenta también puedes abrir la tienda para ver marcos, burbujas y otros cosméticos.';
    }
    return 'Puedo orientarte con el registro, tus intereses, comunidades, chats, eventos y la cuenta. Prueba una de las sugerencias o cuéntame qué quieres hacer.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guía y asistente'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Ayuda beta',
                  style: TextStyle(
                    color: cs.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    children: [
                      Card(
                        child: ExpansionTile(
                          initiallyExpanded: true,
                          shape: const Border(),
                          collapsedShape: const Border(),
                          leading: Icon(Icons.map_outlined, color: cs.primary),
                          title: const Text('Primeros pasos'),
                          subtitle: const Text(
                            'Una guía rápida para conocer la app',
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            16,
                          ),
                          children: const [
                            _GuideStep(
                              number: '1',
                              title: 'Personaliza tu perfil',
                              description: 'Elige personaje, intereses y ubicación al crear tu cuenta.',
                            ),
                            _GuideStep(
                              number: '2',
                              title: 'Encuentra tu comunidad',
                              description: 'Usa Explorar para buscar espacios afines y unirte.',
                            ),
                            _GuideStep(
                              number: '3',
                              title: 'Participa',
                              description: 'Comparte publicaciones, entra a chats y descubre eventos.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _SuggestionChip(
                            label: '¿Cómo empiezo?',
                            onPressed: () => _send('¿Cómo empiezo?'),
                          ),
                          _SuggestionChip(
                            label: 'Encontrar comunidades',
                            onPressed: () =>
                                _send('¿Cómo encuentro comunidades?'),
                          ),
                          _SuggestionChip(
                            label: 'Editar mis intereses',
                            onPressed: () =>
                                _send('¿Cómo edito mis intereses?'),
                          ),
                          _SuggestionChip(
                            label: 'Ver eventos y chats',
                            onPressed: () =>
                                _send('¿Dónde encuentro eventos y chats?'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ..._messages.map(
                        (message) => _MessageBubble(message: message),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    border: Border(
                      top: BorderSide(
                        color: cs.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          10,
                          16,
                          MediaQuery.of(context).viewInsets.bottom > 0
                              ? 10
                              : 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _messageCtrl,
                                textInputAction: TextInputAction.send,
                                minLines: 1,
                                maxLines: 4,
                                decoration: const InputDecoration(
                                  hintText: 'Escribe tu pregunta…',
                                  prefixIcon: Icon(
                                    Icons.chat_bubble_outline_rounded,
                                  ),
                                ),
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              tooltip: 'Enviar',
                              onPressed: _send,
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Text(
                          'Asistente de ayuda local: sus respuestas son orientativas y no usan un modelo de IA conectado.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HelperMessage {
  const _HelperMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
            ),
            child: Text(
              number,
              style: TextStyle(
                color: cs.primary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurfaceVariant,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ActionChip(
      backgroundColor: Theme.of(context).cardTheme.color,
      label: Text(label),
      onPressed: onPressed,
      avatar: Icon(Icons.auto_awesome_outlined, size: 15, color: cs.primary),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _HelperMessage message;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final assistantBg = Theme.of(context).cardTheme.color ?? cs.surface;
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: message.isUser ? cs.primary : assistantBg,
          borderRadius: BorderRadius.circular(16),
          border: message.isUser
              ? null
              : Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: message.isUser ? cs.onPrimary : cs.onSurface,
            height: 1.38,
          ),
        ),
      ),
    );
  }
}
