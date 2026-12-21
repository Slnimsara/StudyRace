-- ============================================================================
-- StudyRace — complete Supabase schema
-- Run this whole file once in Supabase Dashboard > SQL Editor.
-- It is safe to run again: tables, indexes, policies, functions, triggers,
-- seeded channels and the initial app version are all idempotent.
-- ============================================================================

create extension if not exists "pgcrypto";

-- ============================================================================
-- 1. Tables
-- ============================================================================

create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    username text not null,
    display_name text not null default '',
    avatar_emoji text not null default '🌟',
    avatar_color text not null default '#B8A9F0',
    avatar_url text,
    weekly_goal_hours numeric(4,1) not null default 10.0,
    show_on_leaderboard boolean not null default true,
    is_admin boolean not null default false,
    timezone text not null default 'UTC',
    rules_accepted_version integer not null default 0,
    rules_accepted_at timestamptz,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- Additive upgrades for projects created with an earlier version of this file.
alter table public.profiles add column if not exists is_admin boolean not null default false;
alter table public.profiles add column if not exists timezone text not null default 'UTC';
alter table public.profiles add column if not exists updated_at timestamptz not null default now();
alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists rules_accepted_version integer not null default 0;
alter table public.profiles add column if not exists rules_accepted_at timestamptz;

create unique index if not exists profiles_username_unique on public.profiles (lower(username));
create index if not exists idx_profiles_username_search on public.profiles (lower(username));

create table if not exists public.subjects (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    name text not null,
    emoji text not null default '📚',
    color_hex text not null default '#A7C7FF',
    created_at timestamptz not null default now(),
    unique (user_id, name)
);

create index if not exists idx_subjects_user on public.subjects(user_id, created_at);

create table if not exists public.study_sessions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    subject_id uuid references public.subjects(id) on delete set null,
    subject_name text not null default 'General Study',
    subject_emoji text not null default '📚',
    started_at timestamptz not null,
    ended_at timestamptz not null,
    duration_seconds integer not null check (duration_seconds between 60 and 43200),
    mode text not null default 'stopwatch',
    created_at timestamptz not null default now(),
    constraint study_sessions_mode_check check (mode in ('stopwatch', 'focus', 'pomodoro')),
    constraint study_sessions_time_check check (ended_at >= started_at)
);

create index if not exists idx_sessions_user_started on public.study_sessions(user_id, started_at desc);
create index if not exists idx_sessions_started on public.study_sessions(started_at desc);

create table if not exists public.friendships (
    id uuid primary key default gen_random_uuid(),
    requester_id uuid not null references public.profiles(id) on delete cascade,
    addressee_id uuid not null references public.profiles(id) on delete cascade,
    status text not null default 'pending' check (status in ('pending', 'accepted', 'declined', 'blocked')),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint friendships_distinct_users check (requester_id <> addressee_id)
);

create unique index if not exists friendships_unique_pair on public.friendships (
    least(requester_id, addressee_id),
    greatest(requester_id, addressee_id)
);
create index if not exists idx_friendships_requester on public.friendships(requester_id, status);
create index if not exists idx_friendships_addressee on public.friendships(addressee_id, status);

create table if not exists public.live_status (
    user_id uuid primary key references public.profiles(id) on delete cascade,
    is_studying boolean not null default false,
    subject_name text not null default 'Studying',
    subject_emoji text not null default '📚',
    started_at timestamptz,
    updated_at timestamptz not null default now()
);

create table if not exists public.nudges (
    id uuid primary key default gen_random_uuid(),
    from_user_id uuid not null references public.profiles(id) on delete cascade,
    to_user_id uuid not null references public.profiles(id) on delete cascade,
    message text not null default 'Keep going! 🌟',
    seen boolean not null default false,
    created_at timestamptz not null default now(),
    constraint nudges_distinct_users check (from_user_id <> to_user_id)
);

create index if not exists idx_nudges_to on public.nudges(to_user_id, created_at desc);

create table if not exists public.channels (
    id uuid primary key default gen_random_uuid(),
    name text not null,
    emoji text not null default '💬',
    color_hex text not null default '#B8A9F0',
    description text not null default '',
    sort_order integer not null,
    created_at timestamptz not null default now()
);

create unique index if not exists channels_sort_order_unique on public.channels(sort_order);

create table if not exists public.messages (
    id uuid primary key default gen_random_uuid(),
    channel_id uuid not null references public.channels(id) on delete cascade,
    user_id uuid not null references public.profiles(id) on delete cascade,
    body text not null,
    kind text not null default 'text',
    audio_url text,
    audio_duration_ms integer,
    reply_to uuid references public.messages(id) on delete set null,
    is_deleted boolean not null default false,
    created_at timestamptz not null default now(),
    constraint messages_body_length check (char_length(btrim(body)) between 1 and 500),
    constraint messages_kind_check check (kind in ('text', 'voice'))
);

alter table public.messages add column if not exists kind text not null default 'text';
alter table public.messages add column if not exists audio_url text;
alter table public.messages add column if not exists audio_duration_ms integer;

create index if not exists idx_messages_channel_created on public.messages(channel_id, created_at desc);
create index if not exists idx_messages_created on public.messages(created_at desc);
create index if not exists idx_messages_user on public.messages(user_id);

create table if not exists public.last_read (
    channel_id uuid not null references public.channels(id) on delete cascade,
    user_id uuid not null references public.profiles(id) on delete cascade,
    last_read_at timestamptz not null default now(),
    primary key (channel_id, user_id)
);

create table if not exists public.blocks (
    blocker_id uuid not null references public.profiles(id) on delete cascade,
    blocked_id uuid not null references public.profiles(id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (blocker_id, blocked_id),
    constraint blocks_distinct_users check (blocker_id <> blocked_id)
);

create table if not exists public.message_reports (
    id uuid primary key default gen_random_uuid(),
    message_id uuid not null references public.messages(id) on delete cascade,
    reporter_id uuid not null references public.profiles(id) on delete cascade,
    reason text not null default 'other',
    created_at timestamptz not null default now(),
    unique (message_id, reporter_id)
);

create index if not exists idx_reports_created on public.message_reports(created_at desc);

create table if not exists public.feedback (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    category text not null check (category in ('bug', 'idea', 'other')),
    message text not null check (char_length(btrim(message)) between 3 and 1000),
    rating integer check (rating between 1 and 5),
    platform text not null default 'ios',
    app_version text,
    created_at timestamptz not null default now()
);

create index if not exists idx_feedback_created on public.feedback(created_at desc);
create index if not exists idx_feedback_user on public.feedback(user_id, created_at desc);

create table if not exists public.announcements (
    id uuid primary key default gen_random_uuid(),
    title text not null,
    body text not null,
    kind text not null default 'news' check (kind in ('news', 'update', 'event')),
    link text,
    created_at timestamptz not null default now()
);

create index if not exists idx_announcements_created on public.announcements(created_at desc);

create table if not exists public.app_versions (
    id uuid primary key default gen_random_uuid(),
    latest_version text not null,
    min_version text not null,
    release_notes text not null default '',
    download_url text not null default '',
    force_update boolean not null default false,
    created_at timestamptz not null default now()
);

create index if not exists idx_app_versions_created on public.app_versions(created_at desc);

-- ============================================================================
-- 2. Updated-at trigger
-- ============================================================================

create or replace function public.handle_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles
for each row execute function public.handle_updated_at();

drop trigger if exists friendships_updated_at on public.friendships;
create trigger friendships_updated_at before update on public.friendships
for each row execute function public.handle_updated_at();

-- Lightweight server-side chat throttle. The composer already limits sends to
-- one per second; this keeps the same rule for every client.
create or replace function public.enforce_message_rate_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    if exists (
        select 1
        from public.messages m
        where m.user_id = new.user_id
          and m.created_at > now() - interval '1 second'
    ) then
        raise exception 'Please wait a moment before sending another message.';
    end if;
    return new;
end;
$$;

drop trigger if exists messages_rate_limit on public.messages;
create trigger messages_rate_limit before insert on public.messages
for each row execute function public.enforce_message_rate_limit();

-- ============================================================================
-- 3. Helpers
-- ============================================================================

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select coalesce((select p.is_admin from public.profiles p where p.id = auth.uid()), false);
$$;

create or replace function public.are_friends(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.friendships f
        where f.status = 'accepted'
          and ((f.requester_id = a and f.addressee_id = b)
            or (f.requester_id = b and f.addressee_id = a))
    );
$$;

revoke all on function public.is_admin() from public;
revoke all on function public.are_friends(uuid, uuid) from public;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.are_friends(uuid, uuid) to authenticated;

-- Users cannot promote themselves or rewrite immutable identity fields.
create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    if auth.uid() is not null and not public.is_admin() then
        new.is_admin := old.is_admin;
        new.username := old.username;
        new.id := old.id;
        new.created_at := old.created_at;
    end if;
    return new;
end;
$$;

drop trigger if exists profiles_protect_fields on public.profiles;
create trigger profiles_protect_fields before update on public.profiles
for each row execute function public.protect_profile_fields();

-- ============================================================================
-- 4. New-user trigger: profile, live status and starter subjects
-- ============================================================================

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    v_username text;
    v_display_name text;
    v_emoji text;
    v_color text;
    v_goal numeric;
    v_base text;
    v_suffix integer := 0;
begin
    v_username := regexp_replace(
        coalesce(new.raw_user_meta_data->>'username', ''),
        '[^A-Za-z0-9_]', '', 'g'
    );

    if char_length(v_username) < 3 then
        v_username := 'racer_' || substr(new.id::text, 1, 6);
    end if;

    v_username := left(v_username, 20);
    v_base := left(v_username, 14);

    -- Avoid a race between the app's availability check and the final insert.
    -- A counter guarantees the loop always moves forward; the UUID fallback is
    -- used only after many collisions and stays within the 20-character limit.
    while exists (select 1 from public.profiles where lower(username) = lower(v_username)) loop
        v_suffix := v_suffix + 1;
        if v_suffix > 9999 then
            v_username := 'racer_' || substr(replace(new.id::text, '-', ''), 1, 14);
            exit;
        end if;
        v_username := left(v_base, 14) || '_' || lpad(v_suffix::text, 4, '0');
    end loop;

    v_display_name := btrim(coalesce(new.raw_user_meta_data->>'display_name', ''));
    if v_display_name = '' then
        v_display_name := v_username;
    end if;

    v_emoji := left(coalesce(nullif(new.raw_user_meta_data->>'avatar_emoji', ''), '🌟'), 8);

    v_color := coalesce(new.raw_user_meta_data->>'avatar_color', '#B8A9F0');
    if v_color !~ '^#[0-9A-Fa-f]{6}$' then
        v_color := '#B8A9F0';
    end if;

    begin
        v_goal := coalesce((new.raw_user_meta_data->>'weekly_goal_hours')::numeric, 10);
    exception when others then
        v_goal := 10;
    end;
    v_goal := greatest(1, least(80, v_goal));

    insert into public.profiles (
        id, username, display_name, avatar_emoji, avatar_color,
        weekly_goal_hours, show_on_leaderboard, is_admin, timezone
    )
    values (
        new.id, v_username, v_display_name, v_emoji, v_color,
        v_goal, true, false, 'UTC'
    )
    on conflict (id) do nothing;

    insert into public.live_status (user_id, is_studying)
    values (new.id, false)
    on conflict (user_id) do nothing;

    insert into public.subjects (user_id, name, emoji, color_hex)
    values
        (new.id, 'Math', '📐', '#A7C7FF'),
        (new.id, 'Science', '🔬', '#B8F0D8'),
        (new.id, 'ICT', '💻', '#D6C7FF'),
        (new.id, 'English', '📖', '#FFD6B8'),
        (new.id, 'History', '🏛️', '#F7D6E8'),
        (new.id, 'Art', '🎨', '#FFE8A3')
    on conflict (user_id, name) do nothing;

    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- ============================================================================
-- 5. Leaderboard RPCs (period boundaries use the viewer's timezone)
-- ============================================================================

drop function if exists public.get_leaderboard(text, text);
create or replace function public.get_leaderboard(
    p_scope text default 'friends',
    p_period text default 'weekly'
)
returns table (
    "position" integer,
    user_id uuid,
    username text,
    display_name text,
    avatar_emoji text,
    avatar_color text,
    total_seconds integer,
    is_studying boolean,
    studying_subject text,
    avatar_url text
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_timezone text := 'UTC';
    v_start timestamptz;
begin
    if v_uid is null then
        return;
    end if;

    if p_scope not in ('friends', 'global') then
        raise exception 'Invalid leaderboard scope';
    end if;

    if p_period not in ('daily', 'weekly', 'monthly', 'alltime') then
        raise exception 'Invalid leaderboard period';
    end if;

    select coalesce(nullif(p.timezone, ''), 'UTC')
    into v_timezone
    from public.profiles p
    where p.id = v_uid;

    v_timezone := coalesce(v_timezone, 'UTC');

    v_start := case p_period
        when 'daily' then date_trunc('day', now() at time zone v_timezone) at time zone v_timezone
        when 'weekly' then date_trunc('week', now() at time zone v_timezone) at time zone v_timezone
        when 'monthly' then date_trunc('month', now() at time zone v_timezone) at time zone v_timezone
        else '-infinity'::timestamptz
    end;

    return query
    with friend_ids as (
        select case
            when f.requester_id = v_uid then f.addressee_id
            else f.requester_id
        end as friend_id
        from public.friendships f
        where f.status = 'accepted'
          and (f.requester_id = v_uid or f.addressee_id = v_uid)
    ),
    visible as (
        select p.id, p.username, p.display_name, p.avatar_emoji, p.avatar_color, p.avatar_url
        from public.profiles p
        where (p_scope = 'friends' and (p.id = v_uid or p.id in (select friend_id from friend_ids)))
           or (p_scope = 'global' and p.show_on_leaderboard = true)
    ),
    totals as (
        select
            v.id,
            v.username,
            v.display_name,
            v.avatar_emoji,
            v.avatar_color,
            v.avatar_url,
            coalesce(sum(s.duration_seconds), 0)::integer as total_seconds
        from visible v
        left join public.study_sessions s
            on s.user_id = v.id
           and s.started_at >= v_start
           and s.started_at <= now()
        group by v.id, v.username, v.display_name, v.avatar_emoji, v.avatar_color, v.avatar_url
    )
    select
        (row_number() over (order by t.total_seconds desc, t.username asc))::integer as "position",
        t.id,
        t.username,
        t.display_name,
        t.avatar_emoji,
        t.avatar_color,
        t.total_seconds,
        coalesce(ls.is_studying, false),
        case when coalesce(ls.is_studying, false) then ls.subject_name else null end,
        t.avatar_url
    from totals t
    left join public.live_status ls on ls.user_id = t.id
    order by t.total_seconds desc, t.username asc;
end;
$$;

create or replace function public.get_profile_stats(p_user_id uuid)
returns table (total_seconds integer)
language sql
stable
security definer
set search_path = public
as $$
    select coalesce(sum(s.duration_seconds), 0)::integer
    from public.study_sessions s
    where s.user_id = p_user_id;
$$;

-- Username checks run before sign-up, when the client has no authenticated
-- session yet, so this helper is intentionally available to anon as well.
create or replace function public.is_username_available(p_username text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select not exists (
        select 1
        from public.profiles p
        where lower(p.username) = lower(btrim(p_username))
    );
$$;

revoke all on function public.get_leaderboard(text, text) from public;
revoke all on function public.get_profile_stats(uuid) from public;
revoke all on function public.is_username_available(text) from public;
grant execute on function public.get_leaderboard(text, text) to authenticated;
grant execute on function public.get_profile_stats(uuid) to authenticated;
grant execute on function public.is_username_available(text) to anon, authenticated;

-- ============================================================================
-- 6. Account deletion RPC
-- ============================================================================

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
begin
    if v_uid is null then
        raise exception 'Not authenticated';
    end if;

    delete from auth.users where id = v_uid;
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;

-- ============================================================================
-- 7. Row Level Security
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.subjects enable row level security;
alter table public.study_sessions enable row level security;
alter table public.friendships enable row level security;
alter table public.live_status enable row level security;
alter table public.nudges enable row level security;
alter table public.channels enable row level security;
alter table public.messages enable row level security;
alter table public.last_read enable row level security;
alter table public.blocks enable row level security;
alter table public.message_reports enable row level security;
alter table public.feedback enable row level security;
alter table public.announcements enable row level security;
alter table public.app_versions enable row level security;

-- Profiles -------------------------------------------------------------------
drop policy if exists "Profiles are viewable by signed-in users" on public.profiles;
create policy "Profiles are viewable by signed-in users" on public.profiles
for select to authenticated using (true);

drop policy if exists "Users insert own profile" on public.profiles;
create policy "Users insert own profile" on public.profiles
for insert to authenticated with check (auth.uid() = id);

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles
for update to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

drop policy if exists "Admins update any profile" on public.profiles;
create policy "Admins update any profile" on public.profiles
for update to authenticated
using (public.is_admin())
with check (public.is_admin());

-- Subjects -------------------------------------------------------------------
drop policy if exists "Subjects select own" on public.subjects;
create policy "Subjects select own" on public.subjects
for select to authenticated using (auth.uid() = user_id);

drop policy if exists "Subjects insert own" on public.subjects;
create policy "Subjects insert own" on public.subjects
for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Subjects update own" on public.subjects;
create policy "Subjects update own" on public.subjects
for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Subjects delete own" on public.subjects;
create policy "Subjects delete own" on public.subjects
for delete to authenticated using (auth.uid() = user_id);

-- Sessions -------------------------------------------------------------------
drop policy if exists "Sessions select visible" on public.study_sessions;
create policy "Sessions select visible" on public.study_sessions
for select to authenticated using (
    auth.uid() = user_id
    or public.are_friends(auth.uid(), user_id)
);

drop policy if exists "Sessions insert own" on public.study_sessions;
create policy "Sessions insert own" on public.study_sessions
for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Sessions update own" on public.study_sessions;
create policy "Sessions update own" on public.study_sessions
for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Sessions delete own" on public.study_sessions;
create policy "Sessions delete own" on public.study_sessions
for delete to authenticated using (auth.uid() = user_id);

-- Friendships ----------------------------------------------------------------
drop policy if exists "Friendships select involved" on public.friendships;
create policy "Friendships select involved" on public.friendships
for select to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id);

drop policy if exists "Friendships insert requester" on public.friendships;
create policy "Friendships insert requester" on public.friendships
for insert to authenticated with check (auth.uid() = requester_id);

drop policy if exists "Friendships update involved" on public.friendships;
create policy "Friendships update involved" on public.friendships
for update to authenticated
using (auth.uid() = requester_id or auth.uid() = addressee_id)
with check (auth.uid() = requester_id or auth.uid() = addressee_id);

drop policy if exists "Friendships delete involved" on public.friendships;
create policy "Friendships delete involved" on public.friendships
for delete to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id);

-- Live status ----------------------------------------------------------------
drop policy if exists "Live status select self or friends" on public.live_status;
create policy "Live status select self or friends" on public.live_status
for select to authenticated using (
    auth.uid() = user_id or public.are_friends(auth.uid(), user_id)
);

drop policy if exists "Live status insert own" on public.live_status;
create policy "Live status insert own" on public.live_status
for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Live status update own" on public.live_status;
create policy "Live status update own" on public.live_status
for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Nudges ---------------------------------------------------------------------
drop policy if exists "Nudges select involved" on public.nudges;
create policy "Nudges select involved" on public.nudges
for select to authenticated using (auth.uid() = from_user_id or auth.uid() = to_user_id);

drop policy if exists "Nudges insert sender" on public.nudges;
create policy "Nudges insert sender" on public.nudges
for insert to authenticated with check (auth.uid() = from_user_id);

drop policy if exists "Nudges update recipient" on public.nudges;
create policy "Nudges update recipient" on public.nudges
for update to authenticated using (auth.uid() = to_user_id) with check (auth.uid() = to_user_id);

-- Channels -------------------------------------------------------------------
drop policy if exists "Channels select signed in" on public.channels;
create policy "Channels select signed in" on public.channels
for select to authenticated using (true);

drop policy if exists "Admins manage channels" on public.channels;
create policy "Admins manage channels" on public.channels
for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Messages -------------------------------------------------------------------
drop policy if exists "Messages select signed in" on public.messages;
create policy "Messages select signed in" on public.messages
for select to authenticated using (true);

drop policy if exists "Messages insert own" on public.messages;
create policy "Messages insert own" on public.messages
for insert to authenticated with check (
    auth.uid() = user_id
    and is_deleted = false
    and char_length(btrim(body)) between 1 and 500
);

drop policy if exists "Messages soft delete own" on public.messages;
create policy "Messages soft delete own" on public.messages
for update to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

drop policy if exists "Admins update messages" on public.messages;
create policy "Admins update messages" on public.messages
for update to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins delete messages" on public.messages;
create policy "Admins delete messages" on public.messages
for delete to authenticated using (public.is_admin());

-- Last read ------------------------------------------------------------------
drop policy if exists "Last read select own" on public.last_read;
create policy "Last read select own" on public.last_read
for select to authenticated using (auth.uid() = user_id);

drop policy if exists "Last read insert own" on public.last_read;
create policy "Last read insert own" on public.last_read
for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Last read update own" on public.last_read;
create policy "Last read update own" on public.last_read
for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "Last read delete own" on public.last_read;
create policy "Last read delete own" on public.last_read
for delete to authenticated using (auth.uid() = user_id);

-- Blocks ---------------------------------------------------------------------
drop policy if exists "Blocks select own" on public.blocks;
create policy "Blocks select own" on public.blocks
for select to authenticated using (auth.uid() = blocker_id);

drop policy if exists "Blocks insert own" on public.blocks;
create policy "Blocks insert own" on public.blocks
for insert to authenticated with check (auth.uid() = blocker_id);

drop policy if exists "Blocks delete own" on public.blocks;
create policy "Blocks delete own" on public.blocks
for delete to authenticated using (auth.uid() = blocker_id);

-- Reports --------------------------------------------------------------------
drop policy if exists "Reports insert own" on public.message_reports;
create policy "Reports insert own" on public.message_reports
for insert to authenticated with check (auth.uid() = reporter_id);

drop policy if exists "Admins read reports" on public.message_reports;
create policy "Admins read reports" on public.message_reports
for select to authenticated using (public.is_admin());

drop policy if exists "Admins delete reports" on public.message_reports;
create policy "Admins delete reports" on public.message_reports
for delete to authenticated using (public.is_admin());

-- Feedback -------------------------------------------------------------------
drop policy if exists "Feedback insert own" on public.feedback;
create policy "Feedback insert own" on public.feedback
for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Admins read feedback" on public.feedback;
create policy "Admins read feedback" on public.feedback
for select to authenticated using (public.is_admin());

-- Announcements --------------------------------------------------------------
drop policy if exists "Announcements select signed in" on public.announcements;
create policy "Announcements select signed in" on public.announcements
for select to authenticated using (true);

drop policy if exists "Admins manage announcements" on public.announcements;
create policy "Admins manage announcements" on public.announcements
for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Versions -------------------------------------------------------------------
drop policy if exists "Versions select signed in" on public.app_versions;
create policy "Versions select signed in" on public.app_versions
for select to authenticated using (true);

drop policy if exists "Admins manage versions" on public.app_versions;
create policy "Admins manage versions" on public.app_versions
for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ============================================================================
-- 8. Grants
-- ============================================================================

grant usage on schema public to anon, authenticated;

grant select on public.profiles to authenticated;
grant insert, update on public.profiles to authenticated;

grant select, insert, update, delete on public.subjects to authenticated;
grant select, insert, update, delete on public.study_sessions to authenticated;
grant select, insert, update, delete on public.friendships to authenticated;
grant select, insert, update on public.live_status to authenticated;
grant select, insert, update on public.nudges to authenticated;
grant select on public.channels to authenticated;
grant insert, update, delete on public.channels to authenticated;
grant select, insert, update, delete on public.messages to authenticated;
grant select, insert, update, delete on public.last_read to authenticated;
grant select, insert, delete on public.blocks to authenticated;
grant select, insert, delete on public.message_reports to authenticated;
grant select, insert on public.feedback to authenticated;
grant select, insert, update, delete on public.announcements to authenticated;
grant select, insert, update, delete on public.app_versions to authenticated;

-- ============================================================================
-- 9. Realtime publication
-- ============================================================================

do $$
declare
    t text;
begin
    if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
        create publication supabase_realtime;
    end if;

    foreach t in array array['study_sessions', 'live_status', 'messages', 'announcements', 'app_versions', 'friendships']
    loop
        if not exists (
            select 1 from pg_publication_tables
            where pubname = 'supabase_realtime'
              and schemaname = 'public'
              and tablename = t
        ) then
            execute format('alter publication supabase_realtime add table public.%I', t);
        end if;
    end loop;
end;
$$;

-- ============================================================================
-- 10. Storage buckets (avatars, voice) and policies
-- ============================================================================
-- Public buckets: files are readable by URL. Writes are limited to each user's
-- own folder (first path segment must be the user's auth uid).

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true), ('voice', 'voice', true)
on conflict (id) do update set public = excluded.public;

drop policy if exists "Avatar images are publicly readable" on storage.objects;
create policy "Avatar images are publicly readable" on storage.objects
for select to public using (bucket_id = 'avatars');

drop policy if exists "Users upload own avatar" on storage.objects;
create policy "Users upload own avatar" on storage.objects
for insert to authenticated
with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users update own avatar" on storage.objects;
create policy "Users update own avatar" on storage.objects
for update to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users delete own avatar" on storage.objects;
create policy "Users delete own avatar" on storage.objects
for delete to authenticated
using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Voice messages are publicly readable" on storage.objects;
create policy "Voice messages are publicly readable" on storage.objects
for select to public using (bucket_id = 'voice');

drop policy if exists "Users upload own voice" on storage.objects;
create policy "Users upload own voice" on storage.objects
for insert to authenticated
with check (bucket_id = 'voice' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users update own voice" on storage.objects;
create policy "Users update own voice" on storage.objects
for update to authenticated
using (bucket_id = 'voice' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'voice' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users delete own voice" on storage.objects;
create policy "Users delete own voice" on storage.objects
for delete to authenticated
using (bucket_id = 'voice' and (storage.foldername(name))[1] = auth.uid()::text);

-- ============================================================================
-- 11. Seed study rooms (exact tab order) and the initial version row
-- ============================================================================

insert into public.channels (id, name, emoji, color_hex, description, sort_order)
values
    ('11111111-1111-4111-8111-111111111101', 'General Study', '📚', '#B8A9F0', 'Introduce yourself, share wins and stay accountable.', 1),
    ('11111111-1111-4111-8111-111111111102', 'Math',           '📐', '#A7C7FF', 'Formulas, homework and problem-solving together.', 2),
    ('11111111-1111-4111-8111-111111111103', 'Science',        '🔬', '#B8F0D8', 'Biology, chemistry, physics and curious questions.', 3),
    ('11111111-1111-4111-8111-111111111104', 'ICT',            '💻', '#D6C7FF', 'Programming, databases and digital projects.', 4),
    ('11111111-1111-4111-8111-111111111105', 'English',        '📖', '#FFD6B8', 'Reading, writing, essays and language practice.', 5),
    ('11111111-1111-4111-8111-111111111106', 'Exam Prep',      '🎯', '#F7D6E8', 'Revision plans, past papers and final countdowns.', 6)
on conflict (id) do update set
    name = excluded.name,
    emoji = excluded.emoji,
    color_hex = excluded.color_hex,
    description = excluded.description,
    sort_order = excluded.sort_order;

insert into public.app_versions (latest_version, min_version, release_notes, download_url, force_update)
select
    '1.0.0',
    '1.0.0',
    'Welcome to StudyRace: calm focus timers, medal milestones, study rooms and friendly leaderboards.',
    'https://apps.apple.com/',
    false
where not exists (select 1 from public.app_versions);

-- ============================================================================
-- 11. Make yourself an admin (run once, replace the username)
-- ============================================================================
-- update public.profiles set is_admin = true where username = 'YOUR_USERNAME';
