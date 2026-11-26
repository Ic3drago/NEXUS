class GlobalUser {
  const GlobalUser({
    required this.id,
    required this.email,
    required this.globalName,
    required this.avatarColor,
    this.avatarUrl,
    this.avatarCharacter = 'kitsune',
    this.interests = const [],
    this.city = 'Cochabamba',
    this.country = 'Bolivia',
    this.region = 'bolivia',
    this.onboardingCompleted = true,
    this.isPremium = false,
    this.premiumPlan,
    this.premiumExpiresAt,
    required this.coinBalance,
    this.equippedFrameId,
    this.equippedBubbleId,
    this.ownedItemIds = const [],
    required this.blockedUserIds,
    required this.createdAt,
  });

  final String id;
  final String email;
  final String globalName;
  final String avatarColor;
  final String? avatarUrl;
  final String avatarCharacter;
  final List<String> interests;
  final String city;
  final String country;
  final String region;
  final bool onboardingCompleted;
  final bool isPremium;
  final String? premiumPlan;
  final DateTime? premiumExpiresAt;
  final int coinBalance;
  final String? equippedFrameId;
  final String? equippedBubbleId;
  final List<String> ownedItemIds;
  final List<String> blockedUserIds;
  final DateTime createdAt;

  GlobalUser copyWith({
    String? avatarColor,
    String? avatarCharacter,
    List<String>? interests,
    String? city,
    String? country,
    String? region,
    bool? onboardingCompleted,
    bool? isPremium,
    String? premiumPlan,
    DateTime? premiumExpiresAt,
    int? coinBalance,
    String? equippedFrameId,
    bool clearFrame = false,
    String? equippedBubbleId,
    bool clearBubble = false,
    List<String>? ownedItemIds,
    List<String>? blockedUserIds,
  }) {
    return GlobalUser(
      id: id,
      email: email,
      globalName: globalName,
      avatarColor: avatarColor ?? this.avatarColor,
      avatarUrl: avatarUrl,
      avatarCharacter: avatarCharacter ?? this.avatarCharacter,
      interests: interests ?? this.interests,
      city: city ?? this.city,
      country: country ?? this.country,
      region: region ?? this.region,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isPremium: isPremium ?? this.isPremium,
      premiumPlan: premiumPlan ?? this.premiumPlan,
      premiumExpiresAt: premiumExpiresAt ?? this.premiumExpiresAt,
      coinBalance: coinBalance ?? this.coinBalance,
      equippedFrameId: clearFrame
          ? null
          : (equippedFrameId ?? this.equippedFrameId),
      equippedBubbleId: clearBubble
          ? null
          : (equippedBubbleId ?? this.equippedBubbleId),
      ownedItemIds: ownedItemIds ?? this.ownedItemIds,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
      createdAt: createdAt,
    );
  }

  factory GlobalUser.fromJson(Map<String, dynamic> j) {
    return GlobalUser(
      id: j['id'] as String,
      email: (j['email'] as String?) ?? '',
      globalName: (j['globalName'] as String?) ?? 'Usuario',
      avatarColor: (j['avatarColor'] as String?) ?? '#6C5CE7',
      avatarUrl: j['avatarUrl'] as String?,
      avatarCharacter: (j['avatarCharacter'] as String?) ?? 'kitsune',
      interests: List<String>.from((j['interests'] as List?) ?? const []),
      city: (j['city'] as String?) ?? 'Cochabamba',
      country: (j['country'] as String?) ?? 'Bolivia',
      region: (j['region'] as String?) ?? 'bolivia',
      onboardingCompleted: j['onboardingCompleted'] == true,
      isPremium: j['isPremium'] == true,
      premiumPlan: j['premiumPlan'] as String?,
      premiumExpiresAt: DateTime.tryParse(
        (j['premiumExpiresAt'] as String?) ?? '',
      ),
      coinBalance: (j['coinBalance'] as num?)?.toInt() ?? 0,
      equippedFrameId: j['equippedFrameId'] as String?,
      equippedBubbleId: j['equippedBubbleId'] as String?,
      ownedItemIds: List<String>.from((j['ownedItemIds'] as List?) ?? const []),
      blockedUserIds: List<String>.from(
        (j['blockedUserIds'] as List?) ?? const [],
      ),
      createdAt:
          DateTime.tryParse((j['createdAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class TitleBadge {
  const TitleBadge({required this.label, required this.color});

  final String label;
  final String color;

  factory TitleBadge.fromJson(Map<String, dynamic> j) => TitleBadge(
    label: (j['label'] as String?) ?? '',
    color: (j['color'] as String?) ?? '#6C5CE7',
  );

  Map<String, dynamic> toJson() => {'label': label, 'color': color};
}

class CommunityProfile {
  const CommunityProfile({
    required this.id,
    required this.communityId,
    required this.role,
    required this.nickname,
    required this.bio,
    required this.avatarColor,
    this.avatarUrl,
    this.avatarCharacter = 'kitsune',
    this.isPremium = false,
    this.equippedFrameId,
    this.equippedBubbleId,
    required this.rep,
    required this.level,
    required this.nextLevelRep,
    required this.checkinStreak,
    this.lastCheckinDay,
    required this.titles,
    required this.isHidden,
    required this.isBanned,
    required this.followersCount,
    required this.followingCount,
    required this.isFollowing,
    required this.joinedAt,
  });

  final String id;
  final String communityId;
  final String role;
  final String nickname;
  final String bio;
  final String avatarColor;
  final String? avatarUrl;
  final String avatarCharacter;
  final bool isPremium;
  final String? equippedFrameId;
  final String? equippedBubbleId;
  final int rep;
  final int level;
  final int nextLevelRep;
  final int checkinStreak;
  final String? lastCheckinDay;
  final List<TitleBadge> titles;
  final bool isHidden;
  final bool isBanned;
  final int followersCount;
  final int followingCount;
  final bool isFollowing;
  final DateTime joinedAt;

  bool get isStaff => role == 'owner' || role == 'leader' || role == 'curator';
  bool get isLeader => role == 'owner' || role == 'leader';

  String get roleLabel {
    switch (role) {
      case 'owner':
        return 'Líder Agente';
      case 'leader':
        return 'Líder';
      case 'curator':
        return 'Curador';
      default:
        return 'Miembro';
    }
  }

  factory CommunityProfile.fromJson(Map<String, dynamic> j) {
    return CommunityProfile(
      id: j['id'] as String,
      communityId: (j['communityId'] as String?) ?? '',
      role: (j['role'] as String?) ?? 'member',
      nickname: (j['nickname'] as String?) ?? 'Miembro',
      bio: (j['bio'] as String?) ?? '',
      avatarColor: (j['avatarColor'] as String?) ?? '#6C5CE7',
      avatarUrl: j['avatarUrl'] as String?,
      avatarCharacter: (j['avatarCharacter'] as String?) ?? 'kitsune',
      isPremium: j['isPremium'] == true,
      equippedFrameId: j['equippedFrameId'] as String?,
      equippedBubbleId: j['equippedBubbleId'] as String?,
      rep: (j['rep'] as num?)?.toInt() ?? 0,
      level: (j['level'] as num?)?.toInt() ?? 1,
      nextLevelRep: (j['nextLevelRep'] as num?)?.toInt() ?? 20,
      checkinStreak: (j['checkinStreak'] as num?)?.toInt() ?? 0,
      lastCheckinDay: j['lastCheckinDay'] as String?,
      titles: ((j['titles'] as List?) ?? const [])
          .map((e) => TitleBadge.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      isHidden: j['isHidden'] == true,
      isBanned: j['isBanned'] == true,
      followersCount: (j['followersCount'] as num?)?.toInt() ?? 0,
      followingCount: (j['followingCount'] as num?)?.toInt() ?? 0,
      isFollowing: j['isFollowing'] == true,
      joinedAt:
          DateTime.tryParse((j['joinedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}

class Community {
  const Community({
    required this.id,
    required this.slug,
    required this.name,
    required this.tagline,
    required this.description,
    required this.category,
    required this.primaryColor,
    required this.accentColor,
    this.bannerUrl,
    required this.iconEmoji,
    required this.memberCount,
    required this.postsCount,
    required this.isJoined,
    this.myProfile,
  });

  final String id;
  final String slug;
  final String name;
  final String tagline;
  final String description;
  final String category;
  final String primaryColor;
  final String accentColor;
  final String? bannerUrl;
  final String iconEmoji;
  final int memberCount;
  final int postsCount;
  final bool isJoined;
  final CommunityProfile? myProfile;

  factory Community.fromJson(Map<String, dynamic> j) {
    return Community(
      id: j['id'] as String,
      slug: (j['slug'] as String?) ?? '',
      name: (j['name'] as String?) ?? '',
      tagline: (j['tagline'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      category: (j['category'] as String?) ?? 'General',
      primaryColor: (j['primaryColor'] as String?) ?? '#6C5CE7',
      accentColor: (j['accentColor'] as String?) ?? '#00CEC9',
      bannerUrl: j['bannerUrl'] as String?,
      iconEmoji: (j['iconEmoji'] as String?) ?? '✨',
      memberCount: (j['memberCount'] as num?)?.toInt() ?? 0,
      postsCount: (j['postsCount'] as num?)?.toInt() ?? 0,
      isJoined: j['isJoined'] == true,
      myProfile: j['myProfile'] != null
          ? CommunityProfile.fromJson(
              Map<String, dynamic>.from(j['myProfile'] as Map),
            )
          : null,
    );
  }
}

class PollOption {
  const PollOption({
    required this.id,
    required this.label,
    required this.votes,
  });

  final String id;
  final String label;
  final int votes;

  factory PollOption.fromJson(Map<String, dynamic> j) => PollOption(
    id: j['id'] as String,
    label: (j['label'] as String?) ?? '',
    votes: (j['votes'] as num?)?.toInt() ?? 0,
  );
}

class PostItem {
  const PostItem({
    required this.id,
    required this.communityId,
    required this.postType,
    required this.title,
    required this.bodyBcuis,
    this.coverImageUrl,
    required this.tags,
    required this.wikiAttributes,
    required this.wikiStatus,
    required this.pollOptions,
    this.myVoteOptionId,
    required this.totalVotes,
    required this.isFeatured,
    required this.propsTotal,
    required this.likesCount,
    required this.isLiked,
    required this.commentsCount,
    this.author,
    required this.createdAt,
  });

  final String id;
  final String communityId;
  final String postType; // 'blog' | 'wiki' | 'poll'
  final String title;
  final String bodyBcuis;
  final String? coverImageUrl;
  final List<String> tags;
  final Map<String, String> wikiAttributes;
  final String wikiStatus; // 'none' | 'submitted' | 'approved'
  final List<PollOption> pollOptions;
  final String? myVoteOptionId;
  final int totalVotes;
  final bool isFeatured;
  final int propsTotal;
  final int likesCount;
  final bool isLiked;
  final int commentsCount;
  final CommunityProfile? author;
  final DateTime createdAt;

  bool get isGoldenWiki => postType == 'wiki' && wikiStatus == 'approved';

  factory PostItem.fromJson(Map<String, dynamic> j) {
    return PostItem(
      id: j['id'] as String,
      communityId: (j['communityId'] as String?) ?? '',
      postType: (j['postType'] as String?) ?? 'blog',
      title: (j['title'] as String?) ?? '',
      bodyBcuis: (j['bodyBcuis'] as String?) ?? '',
      coverImageUrl: j['coverImageUrl'] as String?,
      tags: List<String>.from((j['tags'] as List?) ?? const []),
      wikiAttributes: Map<String, String>.from(
        (j['wikiAttributes'] as Map?) ?? const {},
      ),
      wikiStatus: (j['wikiStatus'] as String?) ?? 'none',
      pollOptions: ((j['pollOptions'] as List?) ?? const [])
          .map((e) => PollOption.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      myVoteOptionId: j['myVoteOptionId'] as String?,
      totalVotes: (j['totalVotes'] as num?)?.toInt() ?? 0,
      isFeatured: j['isFeatured'] == true,
      propsTotal: (j['propsTotal'] as num?)?.toInt() ?? 0,
      likesCount: (j['likesCount'] as num?)?.toInt() ?? 0,
      isLiked: j['isLiked'] == true,
      commentsCount: (j['commentsCount'] as num?)?.toInt() ?? 0,
      author: j['author'] != null
          ? CommunityProfile.fromJson(
              Map<String, dynamic>.from(j['author'] as Map),
            )
          : null,
      createdAt:
          DateTime.tryParse((j['createdAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class CommentItem {
  const CommentItem({
    required this.id,
    required this.body,
    required this.createdAt,
    this.author,
  });

  final String id;
  final String body;
  final DateTime createdAt;
  final CommunityProfile? author;

  factory CommentItem.fromJson(Map<String, dynamic> j) => CommentItem(
    id: j['id'] as String,
    body: (j['body'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
    author: j['author'] != null
        ? CommunityProfile.fromJson(
            Map<String, dynamic>.from(j['author'] as Map),
          )
        : null,
  );
}

class ScreeningState {
  const ScreeningState({
    required this.active,
    this.videoTitle,
    this.videoUrl,
    required this.isPlaying,
    required this.positionSec,
  });

  final bool active;
  final String? videoTitle;
  final String? videoUrl;
  final bool isPlaying;
  final double positionSec;

  factory ScreeningState.fromJson(Map<String, dynamic> j) => ScreeningState(
    active: j['active'] == true,
    videoTitle: j['videoTitle'] as String?,
    videoUrl: j['videoUrl'] as String?,
    isPlaying: j['isPlaying'] == true,
    positionSec: (j['positionSec'] as num?)?.toDouble() ?? 0.0,
  );
}

class VoiceParticipant {
  const VoiceParticipant({
    required this.userId,
    required this.displayName,
    required this.avatarColor,
    required this.isMuted,
  });

  final String userId;
  final String displayName;
  final String avatarColor;
  final bool isMuted;

  factory VoiceParticipant.fromJson(Map<String, dynamic> j) => VoiceParticipant(
    userId: j['userId'] as String,
    displayName: (j['displayName'] as String?) ?? 'Usuario',
    avatarColor: (j['avatarColor'] as String?) ?? '#6C5CE7',
    isMuted: j['isMuted'] == true,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.senderUserId,
    this.senderMemberId,
    required this.senderName,
    required this.senderAvatarColor,
    this.senderAvatarCharacter = 'kitsune',
    this.senderFrameId,
    this.bubbleId,
    required this.messageType,
    required this.content,
    this.mediaUrl,
    this.durationSec,
    this.replyToMessageId,
    required this.createdAt,
    this.isPending = false,
  });

  final String id;
  final String threadId;
  final String senderUserId;
  final String? senderMemberId;
  final String senderName;
  final String senderAvatarColor;
  final String senderAvatarCharacter;
  final String? senderFrameId;
  final String? bubbleId;
  final String messageType;
  final String content;
  final String? mediaUrl;
  final int? durationSec;
  final String? replyToMessageId;
  final DateTime createdAt;
  final bool isPending;

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    threadId: (j['threadId'] as String?) ?? '',
    senderUserId: (j['senderUserId'] as String?) ?? '',
    senderMemberId: j['senderMemberId'] as String?,
    senderName: (j['senderName'] as String?) ?? 'Usuario',
    senderAvatarColor: (j['senderAvatarColor'] as String?) ?? '#6C5CE7',
    senderAvatarCharacter: (j['senderAvatarCharacter'] as String?) ?? 'kitsune',
    senderFrameId: j['senderFrameId'] as String?,
    bubbleId: j['bubbleId'] as String?,
    messageType: (j['messageType'] as String?) ?? 'text',
    content: (j['content'] as String?) ?? '',
    mediaUrl: j['mediaUrl'] as String?,
    durationSec: (j['durationSec'] as num?)?.toInt(),
    replyToMessageId: j['replyToMessageId'] as String?,
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class MusicTrack {
  const MusicTrack({
    required this.title,
    required this.artist,
    required this.duration,
    required this.url,
  });

  final String title;
  final String artist;
  final String duration;
  final String url;

  factory MusicTrack.fromJson(Map<String, dynamic> j) => MusicTrack(
    title: (j['title'] as String?) ?? 'Pista',
    artist: (j['artist'] as String?) ?? '',
    duration: (j['duration'] as String?) ?? '04:00',
    url: (j['url'] as String?) ?? '',
  );
}

class ChatThread {
  const ChatThread({
    required this.id,
    this.communityId,
    required this.title,
    required this.description,
    required this.threadType,
    this.roomMode = 'chat',
    this.playlist = const [],
    this.hostMemberId,
    this.myParticipantStatus,
    this.participants = const [],
    required this.screening,
    required this.voiceRoster,
    this.lastMessage,
    required this.messageCount,
  });

  final String id;
  final String? communityId;
  final String title;
  final String description;
  final String threadType;
  final String roomMode; // 'chat' | 'music'
  final List<MusicTrack> playlist;
  final String? hostMemberId;
  final String? myParticipantStatus;
  final List<CommunityProfile> participants;
  final ScreeningState screening;
  final List<VoiceParticipant> voiceRoster;
  final ChatMessage? lastMessage;
  final int messageCount;

  bool get isMusicRoom => roomMode == 'music';

  factory ChatThread.fromJson(Map<String, dynamic> j) => ChatThread(
    id: j['id'] as String,
    communityId: j['communityId'] as String?,
    title: (j['title'] as String?) ?? 'Chat',
    description: (j['description'] as String?) ?? '',
    threadType: (j['threadType'] as String?) ?? 'public',
    roomMode: (j['roomMode'] as String?) ?? 'chat',
    playlist: ((j['playlist'] as List?) ?? const [])
        .map((e) => MusicTrack.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    hostMemberId: j['hostMemberId'] as String?,
    myParticipantStatus: j['myParticipantStatus'] as String?,
    participants: ((j['participants'] as List?) ?? const [])
        .map(
          (e) => CommunityProfile.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    screening: ScreeningState.fromJson(
      Map<String, dynamic>.from((j['screening'] as Map?) ?? const {}),
    ),
    voiceRoster: ((j['voiceRoster'] as List?) ?? const [])
        .map(
          (e) => VoiceParticipant.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    lastMessage: j['lastMessage'] != null
        ? ChatMessage.fromJson(
            Map<String, dynamic>.from(j['lastMessage'] as Map),
          )
        : null,
    messageCount: (j['messageCount'] as num?)?.toInt() ?? 0,
  );
}

class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.direction,
    required this.amount,
    required this.txType,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String direction; // 'in' | 'out'
  final int amount;
  final String txType;
  final String note;
  final DateTime createdAt;

  factory WalletTransaction.fromJson(Map<String, dynamic> j) =>
      WalletTransaction(
        id: j['id'] as String,
        direction: (j['direction'] as String?) ?? 'in',
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        txType: (j['txType'] as String?) ?? '',
        note: (j['note'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((j['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class ModReport {
  const ModReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.reporterNickname,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String reporterNickname;
  final String reason;
  final String status;
  final DateTime createdAt;

  factory ModReport.fromJson(Map<String, dynamic> j) => ModReport(
    id: j['id'] as String,
    targetType: (j['targetType'] as String?) ?? 'post',
    targetId: (j['targetId'] as String?) ?? '',
    targetTitle: (j['targetTitle'] as String?) ?? '',
    reporterNickname: (j['reporterNickname'] as String?) ?? 'Miembro',
    reason: (j['reason'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'open',
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class ModLogEntry {
  const ModLogEntry({
    required this.id,
    required this.actorNickname,
    required this.actionType,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String actorNickname;
  final String actionType;
  final String targetType;
  final String targetId;
  final String reason;
  final DateTime createdAt;

  factory ModLogEntry.fromJson(Map<String, dynamic> j) => ModLogEntry(
    id: j['id'] as String,
    actorNickname: (j['actorNickname'] as String?) ?? 'Staff',
    actionType: (j['actionType'] as String?) ?? '',
    targetType: (j['targetType'] as String?) ?? '',
    targetId: (j['targetId'] as String?) ?? '',
    reason: (j['reason'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class BroadcastItem {
  const BroadcastItem({
    required this.id,
    required this.communityId,
    required this.title,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String communityId;
  final String title;
  final String message;
  final DateTime createdAt;

  factory BroadcastItem.fromJson(Map<String, dynamic> j) => BroadcastItem(
    id: j['id'] as String,
    communityId: (j['communityId'] as String?) ?? '',
    title: (j['title'] as String?) ?? '',
    message: (j['message'] as String?) ?? '',
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class QuizSummary {
  const QuizSummary({
    required this.id,
    required this.communityId,
    required this.title,
    required this.description,
    this.coverImageUrl,
    required this.questionCount,
    required this.playsCount,
    required this.topScore,
    this.myBestScore,
    this.author,
  });

  final String id;
  final String communityId;
  final String title;
  final String description;
  final String? coverImageUrl;
  final int questionCount;
  final int playsCount;
  final int topScore;
  final int? myBestScore;
  final CommunityProfile? author;

  factory QuizSummary.fromJson(Map<String, dynamic> j) => QuizSummary(
    id: j['id'] as String,
    communityId: (j['communityId'] as String?) ?? '',
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    coverImageUrl: j['coverImageUrl'] as String?,
    questionCount: (j['questionCount'] as num?)?.toInt() ?? 0,
    playsCount: (j['playsCount'] as num?)?.toInt() ?? 0,
    topScore: (j['topScore'] as num?)?.toInt() ?? 0,
    myBestScore: (j['myBestScore'] as num?)?.toInt(),
    author: j['author'] != null
        ? CommunityProfile.fromJson(
            Map<String, dynamic>.from(j['author'] as Map),
          )
        : null,
  );
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.timeLimitSec,
  });

  final String id;
  final String prompt;
  final List<String> options;
  final int timeLimitSec;

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
    id: j['id'] as String,
    prompt: (j['prompt'] as String?) ?? '',
    options: List<String>.from((j['options'] as List?) ?? const []),
    timeLimitSec: (j['timeLimitSec'] as num?)?.toInt() ?? 15,
  );
}

class QuizLeaderboardEntry {
  const QuizLeaderboardEntry({
    required this.rank,
    required this.score,
    required this.correctCount,
    required this.totalQuestions,
    required this.elapsedMs,
    this.member,
  });

  final int rank;
  final int score;
  final int correctCount;
  final int totalQuestions;
  final int elapsedMs;
  final CommunityProfile? member;

  factory QuizLeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      QuizLeaderboardEntry(
        rank: (j['rank'] as num?)?.toInt() ?? 1,
        score: (j['score'] as num?)?.toInt() ?? 0,
        correctCount: (j['correctCount'] as num?)?.toInt() ?? 0,
        totalQuestions: (j['totalQuestions'] as num?)?.toInt() ?? 0,
        elapsedMs: (j['elapsedMs'] as num?)?.toInt() ?? 0,
        member: j['member'] != null
            ? CommunityProfile.fromJson(
                Map<String, dynamic>.from(j['member'] as Map),
              )
            : null,
      );
}

class SharedAlbum {
  const SharedAlbum({
    required this.id,
    required this.title,
    required this.description,
    required this.itemCount,
  });

  final String id;
  final String title;
  final String description;
  final int itemCount;

  factory SharedAlbum.fromJson(Map<String, dynamic> j) => SharedAlbum(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    itemCount: (j['itemCount'] as num?)?.toInt() ?? 0,
  );
}

class SharedMediaItem {
  const SharedMediaItem({
    required this.id,
    this.albumId,
    this.albumTitle,
    required this.title,
    required this.imageUrl,
    required this.likesCount,
    required this.isLiked,
    this.uploader,
    required this.createdAt,
  });

  final String id;
  final String? albumId;
  final String? albumTitle;
  final String title;
  final String imageUrl;
  final int likesCount;
  final bool isLiked;
  final CommunityProfile? uploader;
  final DateTime createdAt;

  factory SharedMediaItem.fromJson(Map<String, dynamic> j) => SharedMediaItem(
    id: j['id'] as String,
    albumId: j['albumId'] as String?,
    albumTitle: j['albumTitle'] as String?,
    title: (j['title'] as String?) ?? '',
    imageUrl: (j['imageUrl'] as String?) ?? '',
    likesCount: (j['likesCount'] as num?)?.toInt() ?? 0,
    isLiked: j['isLiked'] == true,
    uploader: j['uploader'] != null
        ? CommunityProfile.fromJson(
            Map<String, dynamic>.from(j['uploader'] as Map),
          )
        : null,
    createdAt:
        DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class StoreItem {
  const StoreItem({
    required this.id,
    required this.category,
    required this.name,
    required this.description,
    required this.priceCoins,
    required this.effectivePriceCoins,
    required this.previewConfig,
    required this.owned,
    required this.equipped,
  });

  final String id;
  final String category; // 'frame' | 'bubble' | 'sticker_pack' | 'deal' | 'merch'
  final String name;
  final String description;
  final int priceCoins;
  final int effectivePriceCoins;
  final Map<String, dynamic> previewConfig;
  final bool owned;
  final bool equipped;

  factory StoreItem.fromJson(Map<String, dynamic> j) {
    final base = (j['priceCoins'] as num?)?.toInt() ?? 0;
    return StoreItem(
      id: j['id'] as String,
      category: (j['category'] as String?) ?? 'frame',
      name: (j['name'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      priceCoins: base,
      effectivePriceCoins: (j['effectivePriceCoins'] as num?)?.toInt() ?? base,
      previewConfig: Map<String, dynamic>.from(
        (j['previewConfig'] as Map?) ?? const {},
      ),
      owned: j['owned'] == true,
      equipped: j['equipped'] == true,
    );
  }
}

class RewardMission {
  const RewardMission({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.basePoints,
    required this.rewardPoints,
    required this.multiplier,
    required this.iconKey,
    required this.claimedToday,
  });

  final String id;
  final String title;
  final String subtitle;
  final int basePoints;
  final int rewardPoints;
  final int multiplier;
  final String iconKey;
  final bool claimedToday;

  factory RewardMission.fromJson(Map<String, dynamic> j) => RewardMission(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    subtitle: (j['subtitle'] as String?) ?? '',
    basePoints: (j['basePoints'] as num?)?.toInt() ?? 0,
    rewardPoints: (j['rewardPoints'] as num?)?.toInt() ?? 0,
    multiplier: (j['multiplier'] as num?)?.toInt() ?? 1,
    iconKey: (j['iconKey'] as String?) ?? 'bolt',
    claimedToday: j['claimedToday'] == true,
  );
}

class RewardRedemption {
  const RewardRedemption({
    required this.id,
    required this.itemId,
    required this.itemCategory,
    required this.itemName,
    required this.partnerName,
    required this.badge,
    required this.pointsSpent,
    required this.voucherCode,
    required this.status,
    this.expiresAt,
    required this.createdAt,
  });

  final String id;
  final String itemId;
  final String itemCategory; // 'deal' | 'merch'
  final String itemName;
  final String partnerName;
  final String badge;
  final int pointsSpent;
  final String voucherCode;
  final String status;
  final DateTime? expiresAt;
  final DateTime createdAt;

  factory RewardRedemption.fromJson(Map<String, dynamic> j) => RewardRedemption(
    id: j['id'] as String,
    itemId: (j['itemId'] as String?) ?? '',
    itemCategory: (j['itemCategory'] as String?) ?? 'deal',
    itemName: (j['itemName'] as String?) ?? '',
    partnerName: (j['partnerName'] as String?) ?? 'Re:Amino',
    badge: (j['badge'] as String?) ?? 'Cupón',
    pointsSpent: (j['pointsSpent'] as num?)?.toInt() ?? 0,
    voucherCode: (j['voucherCode'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'active',
    expiresAt: j['expiresAt'] != null ? DateTime.tryParse(j['expiresAt'] as String) : null,
    createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );
}

class VipClub {
  const VipClub({
    required this.id,
    required this.title,
    required this.description,
    required this.monthlyCoins,
    required this.badgeColor,
    required this.subscribersCount,
    required this.isSubscribed,
    this.host,
  });

  final String id;
  final String title;
  final String description;
  final int monthlyCoins;
  final String badgeColor;
  final int subscribersCount;
  final bool isSubscribed;
  final CommunityProfile? host;

  factory VipClub.fromJson(Map<String, dynamic> j) => VipClub(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    monthlyCoins: (j['monthlyCoins'] as num?)?.toInt() ?? 0,
    badgeColor: (j['badgeColor'] as String?) ?? '#D4AF37',
    subscribersCount: (j['subscribersCount'] as num?)?.toInt() ?? 0,
    isSubscribed: j['isSubscribed'] == true,
    host: j['host'] != null
        ? CommunityProfile.fromJson(Map<String, dynamic>.from(j['host'] as Map))
        : null,
  );
}

class SponsorItem {
  const SponsorItem({
    required this.id,
    required this.name,
    required this.tier,
    required this.tagline,
    required this.benefit,
    required this.accentColor,
    required this.iconKey,
    this.websiteUrl,
    required this.city,
  });

  final String id;
  final String name;
  final String tier;
  final String tagline;
  final String benefit;
  final String accentColor;
  final String iconKey;
  final String? websiteUrl;
  final String city;

  factory SponsorItem.fromJson(Map<String, dynamic> j) => SponsorItem(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    tier: (j['tier'] as String?) ?? 'Partner',
    tagline: (j['tagline'] as String?) ?? '',
    benefit: (j['benefit'] as String?) ?? '',
    accentColor: (j['accentColor'] as String?) ?? '#5B5BD6',
    iconKey: (j['iconKey'] as String?) ?? 'spark',
    websiteUrl: j['websiteUrl'] as String?,
    city: (j['city'] as String?) ?? 'Cochabamba',
  );
}

class LocalEvent {
  const LocalEvent({
    required this.id,
    required this.city,
    this.country = 'Bolivia',
    this.region = 'bolivia',
    required this.category,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.venue,
    required this.zone,
    this.address = '',
    this.hostName = 'Comunidad Re:Amino',
    this.latitude = -17.3895,
    this.longitude = -66.1568,
    this.googleCalendarUrl,
    this.osmUrl,
    this.icsPath,
    this.startsAt,
    required this.dateDay,
    required this.dateMonth,
    required this.timeLabel,
    required this.priceLabel,
    this.coverImageUrl,
    this.cinemaFormat,
    required this.showtimes,
    required this.goingCount,
    required this.isGoing,
    this.myShowtime,
    this.sponsor,
    required this.isFeatured,
  });

  final String id;
  final String city;
  final String country;
  final String region; // 'bolivia' | 'latam' | 'global'
  final String category; // 'tech' | 'evento' | 'cine' | 'anime'
  final String title;
  final String subtitle;
  final String description;
  final String venue;
  final String zone;
  final String address;
  final String hostName;
  final double latitude;
  final double longitude;
  final String? googleCalendarUrl;
  final String? osmUrl;
  final String? icsPath;
  final DateTime? startsAt;
  final String dateDay;
  final String dateMonth;
  final String timeLabel;
  final String priceLabel;
  final String? coverImageUrl;
  final String? cinemaFormat;
  final List<String> showtimes;
  final int goingCount;
  final bool isGoing;
  final String? myShowtime;
  final SponsorItem? sponsor;
  final bool isFeatured;

  String get countdownLabel {
    if (dateDay == 'HOY') return 'Hoy en cartelera';
    if (startsAt == null) return '$dateDay $dateMonth';
    final diff = startsAt!.toUtc().difference(DateTime.now().toUtc()).inDays;
    if (diff <= 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    if (diff < 45) return 'En $diff días';
    final months = (diff / 30).round();
    return 'En $months meses';
  }

  factory LocalEvent.fromJson(Map<String, dynamic> j) => LocalEvent(
    id: j['id'] as String,
    city: (j['city'] as String?) ?? 'Cochabamba',
    country: (j['country'] as String?) ?? 'Bolivia',
    region: (j['region'] as String?) ?? 'bolivia',
    category: (j['category'] as String?) ?? 'evento',
    title: (j['title'] as String?) ?? '',
    subtitle: (j['subtitle'] as String?) ?? '',
    description: (j['description'] as String?) ?? '',
    venue: (j['venue'] as String?) ?? '',
    zone: (j['zone'] as String?) ?? '',
    address: (j['address'] as String?) ?? (j['zone'] as String?) ?? '',
    hostName: (j['hostName'] as String?) ?? 'Comunidad Re:Amino',
    latitude: (j['latitude'] as num?)?.toDouble() ?? -17.3895,
    longitude: (j['longitude'] as num?)?.toDouble() ?? -66.1568,
    googleCalendarUrl: j['googleCalendarUrl'] as String?,
    osmUrl: j['osmUrl'] as String?,
    icsPath: j['icsPath'] as String?,
    startsAt: DateTime.tryParse((j['startsAt'] as String?) ?? ''),
    dateDay: (j['dateDay'] as String?) ?? '',
    dateMonth: (j['dateMonth'] as String?) ?? '',
    timeLabel: (j['timeLabel'] as String?) ?? '',
    priceLabel: (j['priceLabel'] as String?) ?? 'Gratuito',
    coverImageUrl: j['coverImageUrl'] as String?,
    cinemaFormat: j['cinemaFormat'] as String?,
    showtimes: List<String>.from((j['showtimes'] as List?) ?? const []),
    goingCount: (j['goingCount'] as num?)?.toInt() ?? 0,
    isGoing: j['isGoing'] == true,
    myShowtime: j['myShowtime'] as String?,
    sponsor: j['sponsor'] != null
        ? SponsorItem.fromJson(Map<String, dynamic>.from(j['sponsor'] as Map))
        : null,
    isFeatured: j['isFeatured'] == true,
  );
}
