-- NEXUS Extended Modules Migration (Supabase PostgreSQL + RLS Ready)
-- Adds: Quizzes, Shared Folder, Cosmetics Store, VIP Fan Clubs, Private Chat Invitations & Voice Notes

-- 1. Cosmetics & Global User Equipment
ALTER TABLE global_users
    ADD COLUMN IF NOT EXISTS equipped_frame_id TEXT,
    ADD COLUMN IF NOT EXISTS equipped_bubble_id TEXT;

CREATE TABLE IF NOT EXISTS store_items (
    id TEXT PRIMARY KEY,
    category TEXT NOT NULL CHECK (category IN ('frame', 'bubble', 'sticker_pack')),
    name TEXT NOT NULL,
    description TEXT NOT NULL,
    price_coins BIGINT NOT NULL CHECK (price_coins >= 0),
    preview_config JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS user_inventory (
    global_user_id UUID NOT NULL REFERENCES global_users(id) ON DELETE CASCADE,
    item_id TEXT NOT NULL REFERENCES store_items(id) ON DELETE CASCADE,
    purchased_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (global_user_id, item_id)
);

-- 2. VIP Fan Clubs (Per Community)
CREATE TABLE IF NOT EXISTS vip_clubs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    host_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    monthly_coins BIGINT NOT NULL CHECK (monthly_coins > 0),
    badge_color TEXT NOT NULL DEFAULT '#D4AF37',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (community_id, host_member_id)
);

CREATE TABLE IF NOT EXISTS vip_subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    club_id UUID NOT NULL REFERENCES vip_clubs(id) ON DELETE CASCADE,
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    subscriber_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Quizzes & Leaderboards
CREATE TABLE IF NOT EXISTS quizzes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    author_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    cover_image_url TEXT,
    questions JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_quizzes_community ON quizzes (community_id, created_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS quiz_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    quiz_id UUID NOT NULL REFERENCES quizzes(id) ON DELETE CASCADE,
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    correct_count INT NOT NULL,
    total_questions INT NOT NULL,
    score INT NOT NULL,
    elapsed_ms INT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_quiz_leaderboard ON quiz_attempts (quiz_id, score DESC, elapsed_ms ASC);

-- 4. Shared Folder (Community Photo Albums & Gallery)
CREATE TABLE IF NOT EXISTS shared_albums (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    creator_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS shared_media (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    album_id UUID REFERENCES shared_albums(id) ON DELETE SET NULL,
    uploader_member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    image_url TEXT NOT NULL,
    likes_count INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_shared_media_cursor ON shared_media (community_id, created_at DESC, id DESC);

-- 5. Private Chat Participants & Voice Notes
CREATE TABLE IF NOT EXISTS chat_participants (
    thread_id UUID NOT NULL REFERENCES chat_threads(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'invited' CHECK (status IN ('accepted', 'invited', 'declined')),
    invited_by_member_id UUID REFERENCES community_members(id),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (thread_id, member_id)
);

ALTER TABLE chat_messages
    ADD COLUMN IF NOT EXISTS media_url TEXT,
    ADD COLUMN IF NOT EXISTS duration_sec INT,
    ADD COLUMN IF NOT EXISTS bubble_id TEXT;
