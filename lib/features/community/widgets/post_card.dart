import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/re_icons.dart';
import '../../../core/utils/bcuis_parser.dart';
import '../../../core/utils/media_uploader.dart';
import '../../../core/widgets/editorial_cover_image.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/models.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onTap,
    required this.onLike,
    required this.onAuthorTap,
    this.baseUrl = '',
    this.onVotePoll,
  });

  final PostItem post;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback? onAuthorTap;
  final String baseUrl;
  final void Function(String optionId)? onVotePoll;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final preview = bcuisToPlainPreview(post.bodyBcuis);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressScale(
        onTap: onTap,
        scale: 0.985,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    if (post.author != null)
                      Expanded(
                        child: InkWell(
                          onTap: onAuthorTap,
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            children: [
                              AvatarBadge(
                                name: post.author!.nickname,
                                hexColor: post.author!.avatarColor,
                                characterId: post.author!.avatarCharacter,
                                isPremium: post.author!.isPremium,
                                radius: 14,
                                frameId: post.author!.equippedFrameId,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ReIcons.cleanLabel(post.author!.nickname),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      post.createdAt.toLocal().toString().substring(0, 16),
                                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    _buildSubtleTypeChip(cs),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        height: 1.3,
                      ),
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: cs.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (post.coverImageUrl != null && post.coverImageUrl!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      EditorialCoverImage(
                        imageUrl: MediaUploader.resolveUrl(post.coverImageUrl, baseUrl),
                        baseUrl: baseUrl,
                        category: 'community',
                        height: 176,
                        width: double.infinity,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ],
                    if (post.postType == 'poll' && post.pollOptions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ...post.pollOptions.map((opt) {
                        final pct = post.totalVotes > 0 ? opt.votes / post.totalVotes : 0.0;
                        final selected = post.myVoteOptionId == opt.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: onVotePoll != null ? () => onVotePoll!(opt.id) : null,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? cs.primary
                                      : cs.outlineVariant.withValues(alpha: 0.4),
                                  width: selected ? 1.4 : 1,
                                ),
                                color: selected ? cs.primary.withValues(alpha: 0.08) : null,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          opt.label,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight:
                                                selected ? FontWeight.w600 : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${(pct * 100).round()}%',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: selected ? cs.primary : cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: pct,
                                      minHeight: 4,
                                      backgroundColor: cs.surfaceContainerHighest,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        InkWell(
                          onTap: onLike,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  post.isLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 18,
                                  color: post.isLiked ? cs.primary : cs.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${post.likesCount}',
                                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Icon(Icons.chat_bubble_outline_rounded,
                            size: 16.5, color: cs.onSurfaceVariant),
                        const SizedBox(width: 5),
                        Text(
                          '${post.commentsCount}',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                        ),
                        const Spacer(),
                        if (post.propsTotal > 0)
                          Row(
                            children: [
                              Icon(Icons.toll_outlined, size: 15, color: cs.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text(
                                '${post.propsTotal}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubtleTypeChip(ColorScheme cs) {
    final (label, icon, tint) = switch (post.postType) {
      'wiki' when post.isGoldenWiki => (
          'Wiki Dorada',
          Icons.workspace_premium_outlined,
          const Color(0xFFD9A441),
        ),
      'wiki' => ('Wiki', Icons.menu_book_outlined, cs.primary),
      'poll' => ('Encuesta', Icons.poll_outlined, cs.secondary),
      _ when post.isFeatured => ('Destacado', Icons.push_pin_outlined, cs.primary),
      _ => ('Blog', Icons.article_outlined, cs.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: tint),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: tint,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
