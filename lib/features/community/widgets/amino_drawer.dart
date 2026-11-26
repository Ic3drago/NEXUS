import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/re_icons.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/models.dart';

class AminoDrawer extends StatelessWidget {
  const AminoDrawer({
    super.key,
    required this.community,
    required this.profile,
    required this.checkingIn,
    required this.onCheckIn,
    required this.onOpenProfile,
    required this.onOpenAcm,
    required this.onComposeBlog,
    required this.onComposeWiki,
    required this.onOpenStore,
    required this.onBackToGlobal,
  });

  final Community community;
  final CommunityProfile profile;
  final bool checkingIn;
  final VoidCallback onCheckIn;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenAcm;
  final VoidCallback onComposeBlog;
  final VoidCallback onComposeWiki;
  final VoidCallback onOpenStore;
  final VoidCallback onBackToGlobal;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = calmAccent(
      parseHexColor(community.primaryColor),
      brightness: Theme.of(context).brightness,
    );
    final progress = profile.nextLevelRep > 0
        ? (profile.rep / profile.nextLevelRep).clamp(0.05, 1.0)
        : 1.0;

    final today = DateTime.now().toUtc();
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final checkedInToday = profile.lastCheckinDay == todayKey;

    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: onOpenProfile,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          AvatarBadge(
                            name: profile.nickname,
                            hexColor: profile.avatarColor,
                            characterId: profile.avatarCharacter,
                            isPremium: profile.isPremium,
                            radius: 24,
                            level: profile.level,
                            frameId: profile.equippedFrameId,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ReIcons.cleanLabel(profile.nickname),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${profile.roleLabel} · ${profile.rep} REP',
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: cs.surfaceContainerHighest,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nivel ${profile.level} de 20',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                      Text(
                        'Meta: ${profile.nextLevelRep} REP',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                  if (profile.titles.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: profile.titles.map((t) {
                        final badgeColor = calmAccent(
                          parseHexColor(t.color),
                          brightness: Theme.of(context).brightness,
                        );
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: badgeColor.withValues(alpha: 0.32)),
                          ),
                          child: Text(
                            ReIcons.cleanLabel(t.label),
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  PressScale(
                    onTap: (checkingIn || checkedInToday) ? null : onCheckIn,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: checkedInToday
                              ? cs.surfaceContainerHighest
                              : accent.withValues(alpha: 0.16),
                          foregroundColor: checkedInToday ? cs.onSurfaceVariant : accent,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: (checkingIn || checkedInToday) ? null : onCheckIn,
                        icon: Icon(
                          checkedInToday
                              ? Icons.check_circle_outline_rounded
                              : Icons.local_fire_department_outlined,
                          size: 18,
                        ),
                        label: Text(
                          checkingIn
                              ? 'Registrando...'
                              : checkedInToday
                                  ? 'Check-In completado · ${profile.checkinStreak}d'
                                  : 'Check-In diario · Racha ${profile.checkinStreak}d',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded, size: 21),
                    title: const Text('Mi perfil en esta comunidad'),
                    subtitle: Text('${profile.followersCount} seguidores'),
                    onTap: onOpenProfile,
                  ),
                  ListTile(
                    leading: const Icon(Icons.edit_note_rounded, size: 21),
                    title: const Text('Escribir blog o encuesta'),
                    onTap: onComposeBlog,
                  ),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined, size: 21),
                    title: const Text('Nueva entrada Wiki'),
                    onTap: onComposeWiki,
                  ),
                  ListTile(
                    leading: const Icon(Icons.storefront_outlined, size: 21),
                    title: const Text('Tienda y Club VIP'),
                    onTap: onOpenStore,
                  ),
                  if (profile.isStaff) ...[
                    const Divider(),
                    ListTile(
                      leading: Icon(Icons.admin_panel_settings_outlined, size: 21, color: accent),
                      title: const Text(
                        'Panel ACM',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Moderación, tema y avisos'),
                      onTap: onOpenAcm,
                    ),
                  ],
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.swap_horiz_rounded, size: 21),
                    title: const Text('Cambiar de comunidad'),
                    onTap: onBackToGlobal,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
