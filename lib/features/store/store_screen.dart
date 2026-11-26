import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/editorial_cover_image.dart';
import '../../core/widgets/press_scale.dart';
import '../../core/widgets/stitch_ui.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../billing/premium_checkout_screen.dart';

/// Stitch Screen #2: Suscripción & Recompensas (Spark Pass, Daily Missions, Partner Deals, Official Merch & Cosmetics)
class StoreScreen extends StatefulWidget {
  const StoreScreen({
    super.key,
    required this.appState,
    this.community,
  });

  final AppState appState;
  final Community? community;

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  List<StoreItem> _items = [];
  List<RewardMission> _missions = [];
  List<RewardRedemption> _redemptions = [];

  int _earnedToday = 0;
  int _maxDailyPoints = 80;
  int _multiplier = 1;
  int _premiumDiscountPercent = 0;
  bool _annualBilling = false;
  String _sectionFilter = 'all'; // 'all' | 'deals' | 'merch' | 'cosmetics'
  bool _loading = true;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        widget.appState.api.get('/api/v1/store/catalog'),
        widget.appState.api.get('/api/v1/store/rewards'),
      ]);
      final cat = res[0];
      final rew = res[1];

      final bal = (cat['coinBalance'] as num?)?.toInt();
      if (bal != null) {
        widget.appState.updateCosmetics(
          coinBalance: bal,
          equippedFrameId: cat['equippedFrameId'] as String?,
          clearFrame: cat['equippedFrameId'] == null,
          equippedBubbleId: cat['equippedBubbleId'] as String?,
          clearBubble: cat['equippedBubbleId'] == null,
        );
      }

      if (!mounted) return;
      setState(() {
        _items = ((cat['items'] as List?) ?? const [])
            .map((e) => StoreItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _missions = ((rew['missions'] as List?) ?? const [])
            .map((e) => RewardMission.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _redemptions = ((rew['redemptions'] as List?) ?? const [])
            .map((e) => RewardRedemption.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _earnedToday = (rew['earnedToday'] as num?)?.toInt() ?? 0;
        _maxDailyPoints = (rew['maxDailyPoints'] as num?)?.toInt() ?? 80;
        _multiplier = (rew['multiplier'] as num?)?.toInt() ?? 1;
        _premiumDiscountPercent =
            (rew['premiumDiscountPercent'] as num?)?.toInt() ?? 0;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _claimMission(RewardMission mission) async {
    if (mission.claimedToday || _busyId != null) return;
    setState(() => _busyId = mission.id);
    try {
      final res = await widget.appState.api.post(
        '/api/v1/store/rewards/claim',
        body: {'missionId': mission.id},
      );
      final bal = (res['coinBalance'] as num?)?.toInt();
      final awarded = (res['pointsAwarded'] as num?)?.toInt() ?? 0;
      if (bal != null) widget.appState.updateCoinBalance(bal);
      await _load();
      if (mounted && awarded > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('+$awarded puntos Re:Amino acreditados.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _redeemItem(StoreItem item) async {
    if (_busyId != null) return;
    final user = widget.appState.currentUser!;
    if (user.coinBalance < item.effectivePriceCoins) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Te faltan ${item.effectivePriceCoins - user.coinBalance} puntos. Reclama tus misiones diarias.',
          ),
        ),
      );
      return;
    }
    setState(() => _busyId = item.id);
    try {
      final res = await widget.appState.api.post(
        '/api/v1/store/redeem',
        body: {'itemId': item.id},
      );
      final bal = (res['coinBalance'] as num?)?.toInt();
      if (bal != null) widget.appState.updateCoinBalance(bal);
      final redemption = RewardRedemption.fromJson(
        Map<String, dynamic>.from(res['redemption'] as Map),
      );
      await _load();
      if (mounted) await _showVoucherDialog(redemption);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _buyOrEquipCosmetic(StoreItem item) async {
    if (_busyId != null) return;
    setState(() => _busyId = item.id);
    try {
      if (item.owned) {
        final res = await widget.appState.api.post(
          '/api/v1/store/equip',
          body: {'category': item.category, 'itemId': item.equipped ? null : item.id},
        );
        widget.appState.updateCosmetics(
          equippedFrameId: res['equippedFrameId'] as String?,
          clearFrame: res['equippedFrameId'] == null,
          equippedBubbleId: res['equippedBubbleId'] as String?,
          clearBubble: res['equippedBubbleId'] == null,
        );
      } else {
        final res = await widget.appState.api.post(
          '/api/v1/store/purchase',
          body: {'itemId': item.id},
        );
        widget.appState.updateCosmetics(
          coinBalance: (res['coinBalance'] as num?)?.toInt(),
          equippedFrameId: res['equippedFrameId'] as String?,
          equippedBubbleId: res['equippedBubbleId'] as String?,
          ownedItemIds: List<String>.from((res['ownedItemIds'] as List?) ?? const []),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _showVoucherDialog(RewardRedemption r) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.itemCategory == 'merch' ? 'Merch Canjeado' : 'Cupón Desbloqueado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(r.itemName, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: StitchColors.subtleBg(ctx),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: StitchColors.gold.withValues(alpha: 0.5)),
              ),
              child: SelectableText(
                r.voucherCode,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  color: StitchColors.amberLight,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: r.voucherCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Código ${r.voucherCode} copiado.')),
              );
            },
            child: const Text('Copiar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCheckout() async {
    final upgraded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PremiumCheckoutScreen(appState: widget.appState),
      ),
    );
    if (upgraded == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = widget.appState.currentUser!;
    final deals = _items
        .where((i) => i.category == 'deal' || i.category == 'partner_deal')
        .toList();
    final merch = _items.where((i) => i.category == 'merch').toList();
    final cosmetics = _items
        .where((i) => i.category == 'frame' || i.category == 'bubble')
        .toList();
    final progressRatio =
        _maxDailyPoints > 0 ? (_earnedToday / _maxDailyPoints).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            StitchSparkMark(size: 24),
            SizedBox(width: 8),
            Text('Spark Pass & Recompensas',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              color: StitchColors.amber,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  // 1. Editorial Header
                  const StitchBadge(
                    label: 'MEMBRESÍA & PERKS VIP',
                    color: StitchColors.amber,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Spark Pass & Recompensas',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Acumula puntos diarios, canjea rebajas en tiendas aliadas, merch oficial y perks VIP en todas tus tribus.',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.4),
                  ),
                  const SizedBox(height: 14),

                  // 2. Filter Pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        StitchFilterPill(
                          label: 'Todas mis Tribus',
                          icon: Icons.auto_awesome_rounded,
                          selected: _sectionFilter == 'all',
                          onTap: () => setState(() => _sectionFilter = 'all'),
                        ),
                        const SizedBox(width: 8),
                        StitchFilterPill(
                          label: 'Rebajas',
                          icon: Icons.local_offer_outlined,
                          selected: _sectionFilter == 'deals',
                          onTap: () => setState(() => _sectionFilter = 'deals'),
                        ),
                        const SizedBox(width: 8),
                        StitchFilterPill(
                          label: 'Merch Oficial',
                          icon: Icons.checkroom_outlined,
                          selected: _sectionFilter == 'merch',
                          onTap: () => setState(() => _sectionFilter = 'merch'),
                        ),
                        const SizedBox(width: 8),
                        StitchFilterPill(
                          label: 'Cosméticos',
                          icon: Icons.palette_outlined,
                          selected: _sectionFilter == 'cosmetics',
                          onTap: () => setState(() => _sectionFilter = 'cosmetics'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. User Karma / Daily Rewards Progress Card
                  StitchCard(
                    radius: 22,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AvatarBadge(
                              name: user.globalName,
                              hexColor: user.avatarColor,
                              characterId: user.avatarCharacter,
                              isPremium: user.isPremium,
                              frameId: user.equippedFrameId,
                              radius: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.globalName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800, fontSize: 15.5),
                                  ),
                                  Text(
                                    user.isPremium
                                        ? 'Tier: Spark Pro (${_multiplier}x Puntos)'
                                        : 'Tier: Explorador Libre',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: StitchColors.amberLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: StitchColors.subtleBg(context),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${user.coinBalance}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: StitchColors.amberLight,
                                    ),
                                  ),
                                  const Text(
                                    'Puntos',
                                    style: TextStyle(fontSize: 10, color: StitchColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Progreso diario Re:Amino Rewards',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              '$_earnedToday / $_maxDailyPoints pts',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: StitchColors.amberLight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progressRatio,
                            minHeight: 7,
                            backgroundColor: StitchColors.subtleBg(context),
                            color: StitchColors.amber,
                          ),
                        ),
                        if (_missions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _missions.map((m) {
                              return PressScale(
                                onTap: m.claimedToday ? null : () => _claimMission(m),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: m.claimedToday
                                        ? StitchColors.emerald.withValues(alpha: 0.14)
                                        : StitchColors.subtleBg(context),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: m.claimedToday
                                          ? StitchColors.emerald.withValues(alpha: 0.35)
                                          : StitchColors.border(context),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        m.claimedToday
                                            ? Icons.check_circle_rounded
                                            : Icons.bolt_rounded,
                                        size: 14,
                                        color: m.claimedToday
                                            ? StitchColors.emerald
                                            : StitchColors.amber,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        m.claimedToday
                                            ? m.title
                                            : '${m.title} (+${m.rewardPoints})',
                                        style: const TextStyle(
                                            fontSize: 11.5, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 4. Recompensas del Mes (Partner Deals & Official Merch)
                  if (_sectionFilter == 'all' ||
                      _sectionFilter == 'deals' ||
                      _sectionFilter == 'merch') ...[
                    Row(
                      children: [
                        const Icon(Icons.card_giftcard_rounded,
                            size: 18, color: StitchColors.amber),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Recompensas del Mes',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (_premiumDiscountPercent > 0)
                          StitchBadge(
                            label: '-$_premiumDiscountPercent% PRO',
                            color: StitchColors.emerald,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 238,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: (_sectionFilter == 'deals'
                                ? deals
                                : _sectionFilter == 'merch'
                                    ? merch
                                    : [...deals, ...merch])
                            .length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final list = _sectionFilter == 'deals'
                              ? deals
                              : _sectionFilter == 'merch'
                                  ? merch
                                  : [...deals, ...merch];
                          final item = list[i];
                          final imgUrl = item.previewConfig['imageUrl'] as String?;
                          return SizedBox(
                            width: 238,
                            child: StitchCard(
                              radius: 20,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: 102,
                                    width: double.infinity,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        EditorialCoverImage(
                                          imageUrl: imgUrl,
                                          baseUrl: widget.appState.api.baseUrl,
                                          category: item.category,
                                          showScrim: true,
                                        ),
                                        Positioned(
                                          right: 10,
                                          top: 10,
                                          child: StitchBadge(
                                            label: (item.previewConfig['discountLabel']
                                                    as String?) ??
                                                '${item.effectivePriceCoins} pts',
                                            color: StitchColors.amber,
                                            solid: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.description,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                color: cs.onSurfaceVariant),
                                          ),
                                          const Spacer(),
                                          SizedBox(
                                            width: double.infinity,
                                            height: 34,
                                            child: OutlinedButton(
                                              onPressed: _busyId == item.id
                                                  ? null
                                                  : () => _redeemItem(item),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 34),
                                              ),
                                              child: Text(
                                                'Canjear · ${item.effectivePriceCoins} pts',
                                                style: const TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Cosmetics Strip when selected or all
                  if ((_sectionFilter == 'all' || _sectionFilter == 'cosmetics') &&
                      cosmetics.isNotEmpty) ...[
                    const Text(
                      'Cosméticos & Marcos de Perfil',
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    for (final item in cosmetics.take(4)) ...[
                      StitchCard(
                        radius: 18,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: StitchColors.indigo.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                item.category == 'frame'
                                    ? Icons.filter_frames_rounded
                                    : Icons.chat_bubble_outline_rounded,
                                color: StitchColors.indigoSoft,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700, fontSize: 14)),
                                  Text(
                                    item.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _busyId == item.id
                                  ? null
                                  : () => _buyOrEquipCosmetic(item),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              child: Text(
                                item.equipped
                                    ? 'Equipado'
                                    : item.owned
                                        ? 'Equipar'
                                        : '${item.effectivePriceCoins} pts',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 14),
                  ],

                  // 5. Explorador vs Spark Pro Comparison (Stitch #2)
                  const Text(
                    'Explorador vs Spark Pro',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  StitchCard(
                    radius: 22,
                    padding: const EdgeInsets.all(14),
                    child: const Column(
                      children: [
                        _CompareRow(
                          title: 'Salas de Cine & Watch Parties',
                          freeText: '2 salas / mes con aforo estándar',
                          proText: 'Ilimitado + HD + Q&A con hosts',
                        ),
                        SizedBox(height: 12),
                        _CompareRow(
                          title: 'Rebajas & Merch Oficial',
                          freeText: '1x puntos diarios en misiones',
                          proText: '2x puntos + 20% OFF en canjes',
                        ),
                        SizedBox(height: 12),
                        _CompareRow(
                          title: 'Identidad en Tribus & Voz',
                          freeText: 'Badge estándar de visitante',
                          proText: 'Badge Holográfico Glow + Marcos',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 6. Planes de Membresía (Monthly / Annual toggle + Glowing Pro Card)
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Planes de Membresía',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                      ),
                      StitchFilterPill(
                        label: 'Mensual',
                        selected: !_annualBilling,
                        onTap: () => setState(() => _annualBilling = false),
                      ),
                      const SizedBox(width: 6),
                      StitchFilterPill(
                        label: 'Anual -25%',
                        selected: _annualBilling,
                        onTap: () => setState(() => _annualBilling = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  StitchCard(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    borderColor: StitchColors.amber.withValues(alpha: 0.55),
                    glowColor: StitchColors.amber,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const StitchBadge(
                              label: 'RECOMENDADO',
                              color: StitchColors.amber,
                              solid: true,
                            ),
                            const Spacer(),
                            Text(
                              _annualBilling ? '\$4.99/mes' : '\$6.99/mes',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: StitchColors.amberLight,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Spark Pass Supporter',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Acceso sin límites a eventos tech, anime screenings, cine foros, puntos x2 y descuentos exclusivos.',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.4),
                        ),
                        const SizedBox(height: 14),
                        const _PerkCheck('Moldea la app: paleta, redondez, inicio y Modo Enfoque'),
                        const _PerkCheck('Preventa 48h antes y -20% en canjes de tienda'),
                        const _PerkCheck('Watch parties ilimitadas en Full HD + Soundboard VIP'),
                        const _PerkCheck('Glow badge, marcos exclusivos y multiplicador 2x'),
                        const SizedBox(height: 16),
                        StitchGlowButton(
                          label: user.isPremium
                              ? 'Spark Pass Activo'
                              : 'Obtener Spark Pass Pro',
                          trailingIcon: user.isPremium
                              ? Icons.verified_rounded
                              : Icons.arrow_forward_rounded,
                          color: user.isPremium
                              ? StitchColors.emerald
                              : StitchColors.amber,
                          onPressed: _openCheckout,
                        ),
                      ],
                    ),
                  ),

                  if (_redemptions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Tus Vouchers Canjeados',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    for (final r in _redemptions.take(3)) ...[
                      StitchCard(
                        radius: 16,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const Icon(Icons.confirmation_number_outlined,
                                color: StitchColors.gold),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.itemName,
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(r.voucherCode,
                                      style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 12,
                                          color: StitchColors.amberLight)),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: r.voucherCode));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Código copiado.')),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.title,
    required this.freeText,
    required this.proText,
  });

  final String title;
  final String freeText;
  final String proText;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StitchColors.subtleBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('FREE',
                        style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: StitchColors.textMuted)),
                    const SizedBox(height: 2),
                    Text(freeText,
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StitchColors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: StitchColors.amber.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('SPARK PRO',
                        style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: StitchColors.amberLight)),
                    const SizedBox(height: 2),
                    Text(proText,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PerkCheck extends StatelessWidget {
  const _PerkCheck(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          const Icon(Icons.verified_outlined, size: 16, color: StitchColors.amberLight),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}
