import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/re_icons.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

class WalletSheet extends StatefulWidget {
  const WalletSheet({super.key, required this.appState});

  final AppState appState;

  @override
  State<WalletSheet> createState() => _WalletSheetState();
}

class _WalletSheetState extends State<WalletSheet> {
  bool _loading = true;
  String? _error;
  int _balance = 0;
  List<WalletTransaction> _txs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await widget.appState.api.get('/api/v1/wallet');
      final bal = (res['coinBalance'] as num?)?.toInt() ?? 0;
      widget.appState.updateCoinBalance(bal);
      final list = ((res['transactions'] as List?) ?? const [])
          .map(
            (e) =>
                WalletTransaction.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      if (mounted) {
        setState(() {
          _balance = bal;
          _txs = list;
          _loading = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo cargar tu billetera.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    const gold = AppTheme.brandGold;
    final goldText = AppTheme.goldFor(brightness);
    final inColor = isDark
        ? calmAccent(const Color(0xFF16A34A), brightness: brightness)
        : const Color(0xFF15803D);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF171B28), Color(0xFF231E16)]
                      : [
                          cs.primary.withValues(alpha: 0.08),
                          gold.withValues(alpha: 0.14),
                        ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: gold.withValues(alpha: 0.42),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: gold.withValues(alpha: 0.18),
                    child: Icon(
                      Icons.toll_rounded,
                      color: goldText,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Billetera global Nexus',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_balance Monedas',
                          style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Historial Transaccional ACID',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 32,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  : _txs.isEmpty
                  ? const Center(child: Text('Sin movimientos todavía.'))
                  : ListView.separated(
                      controller: scrollCtrl,
                      itemCount: _txs.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final tx = _txs[i];
                        final incoming = tx.direction == 'in';
                        final amountColor = incoming ? inColor : cs.error;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: amountColor.withValues(
                              alpha: 0.14,
                            ),
                            child: Icon(
                              incoming
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              color: amountColor,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            ReIcons.cleanLabel(
                              tx.note,
                              fallback: 'Movimiento',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${tx.createdAt.toLocal().toString().substring(0, 16)} • ${tx.txType}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Text(
                            '${incoming ? '+' : '-'}${tx.amount}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: amountColor,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
