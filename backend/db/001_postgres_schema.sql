-- NEXUS Production PostgreSQL Schema (Multi-Tenant Isolated Architecture)
-- Cursor Pagination Ready: Composite indexes on (community_id, created_at DESC, id DESC)

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Global Accounts (community_id = 0)
CREATE TABLE global_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    global_name TEXT NOT NULL,
    avatar_color TEXT NOT NULL DEFAULT '#6C5CE7',
    avatar_url TEXT,
    coin_balance BIGINT NOT NULL DEFAULT 100 CHECK (coin_balance >= 0),
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE user_blocks (
    blocker_user_id UUID NOT NULL REFERENCES global_users(id) ON DELETE CASCADE,
    blocked_user_id UUID NOT NULL REFERENCES global_users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_user_id, blocked_user_id)
);

-- 2. Communities (Tenants)
CREATE TABLE communities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    tagline TEXT NOT NULL,
    description TEXT NOT NULL,
    category TEXT NOT NULL,
    primary_color TEXT NOT NULL DEFAULT '#6C5CE7',
    accent_color TEXT NOT NULL DEFAULT '#00CEC9',
    banner_url TEXT,
    icon_emoji TEXT NOT NULL DEFAULT '✨',
    owner_user_id UUID NOT NULL REFERENCES global_users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Strictly Isolated Community Profiles (community_members)
CREATE TABLE community_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    global_user_id UUID NOT NULL REFERENCES global_users(id) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member' CHECK (role IN ('owner', 'leader', 'curator', 'member')),
    nickname TEXT NOT NULL,
    bio TEXT NOT NULL DEFAULT '',
    avatar_color TEXT NOT NULL DEFAULT '#6C5CE7',
    avatar_url TEXT,
    rep BIGINT NOT NULL DEFAULT 10,
    level INT NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 20),
    checkin_streak INT NOT NULL DEFAULT 0,
    last_checkin_day DATE,
    titles JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_hidden BOOLEAN NOT NULL DEFAULT FALSE,
    is_banned BOOLEAN NOT NULL DEFAULT FALSE,
    warnings_count INT NOT NULL DEFAULT 0,
    strikes_count INT NOT NULL DEFAULT 0,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (community_id, global_user_id)
);

CREATE INDEX idx_community_members_tenant ON community_members (community_id, joined_at DESC, id DESC);

CREATE TABLE member_follows (
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    follower_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    target_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (community_id, follower_member_id, target_member_id)
);

-- 4. Content Engine (Blogs [BCUIS], Wikis, Polls)
CREATE TABLE posts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    author_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    post_type TEXT NOT NULL CHECK (post_type IN ('blog', 'wiki', 'poll')),
    title TEXT NOT NULL,
    body_bcuis TEXT NOT NULL,
    cover_image_url TEXT,
    tags TEXT[] NOT NULL DEFAULT '{}',
    wiki_attributes JSONB NOT NULL DEFAULT '{}'::jsonb,
    wiki_status TEXT NOT NULL DEFAULT 'none' CHECK (wiki_status IN ('none', 'submitted', 'approved')),
    poll_options JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_featured BOOLEAN NOT NULL DEFAULT FALSE,
    featured_at TIMESTAMPTZ,
    props_total BIGINT NOT NULL DEFAULT 0,
    likes_count INT NOT NULL DEFAULT 0,
    comments_count INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_posts_feed_latest ON posts (community_id, created_at DESC, id DESC);
CREATE INDEX idx_posts_feed_featured ON posts (community_id, is_featured, featured_at DESC, id DESC);
CREATE INDEX idx_posts_wiki_catalog ON posts (community_id, post_type, wiki_status, created_at DESC);

CREATE TABLE post_likes (
    post_id UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (post_id, member_id)
);

CREATE TABLE post_comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    post_id UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
    author_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    body TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_post_comments_cursor ON post_comments (post_id, created_at DESC, id DESC);

-- 5. ACID Wallet Ledger (Global Coins & Blog Props)
CREATE TABLE wallet_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    from_user_id UUID REFERENCES global_users(id),
    to_user_id UUID REFERENCES global_users(id),
    amount BIGINT NOT NULL CHECK (amount > 0),
    tx_type TEXT NOT NULL CHECK (tx_type IN ('welcome_bonus', 'checkin_reward', 'post_props', 'store_purchase')),
    community_id UUID REFERENCES communities(id),
    reference_id UUID,
    note TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Real-Time Chats & Screening Rooms
CREATE TABLE chat_threads (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID REFERENCES communities(id) ON DELETE CASCADE, -- NULL = Global Chat
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    thread_type TEXT NOT NULL CHECK (thread_type IN ('public', 'private', 'global')),
    host_member_id UUID REFERENCES community_members(id),
    screening_active BOOLEAN NOT NULL DEFAULT FALSE,
    screening_video_title TEXT,
    screening_video_url TEXT,
    screening_is_playing BOOLEAN NOT NULL DEFAULT FALSE,
    screening_position_sec DOUBLE PRECISION NOT NULL DEFAULT 0,
    screening_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    thread_id UUID NOT NULL REFERENCES chat_threads(id) ON DELETE CASCADE,
    sender_user_id UUID NOT NULL REFERENCES global_users(id),
    sender_member_id UUID REFERENCES community_members(id),
    message_type TEXT NOT NULL DEFAULT 'text' CHECK (message_type IN ('text', 'sticker', 'image', 'system')),
    content TEXT NOT NULL,
    reply_to_message_id UUID REFERENCES chat_messages(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_chat_messages_cursor ON chat_messages (thread_id, created_at DESC, id DESC);

-- 7. ACM Moderation, Reports, Broadcasts & Immutable Audit Logs
CREATE TABLE moderation_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    reporter_member_id UUID NOT NULL REFERENCES community_members(id),
    target_type TEXT NOT NULL CHECK (target_type IN ('post', 'member', 'message')),
    target_id UUID NOT NULL,
    reason TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved', 'dismissed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE mod_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    actor_member_id UUID NOT NULL REFERENCES community_members(id),
    action_type TEXT NOT NULL,
    target_type TEXT NOT NULL,
    target_id TEXT NOT NULL,
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE community_broadcasts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    sender_member_id UUID NOT NULL REFERENCES community_members(id),
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    target_post_id UUID REFERENCES posts(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
