-- StudyRace Supabase schema
-- Run this in the Supabase SQL editor (SQL > New query) for a new project.

create extension if not exists "pgcrypto";

-- =========================
-- PROFILES
-- =========================
create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    username text unique not null,
    display_name text not null default '',
    avatar_emoji text not null default '🌟',
    avatar_color text not null default '#B8A9F0',
    weekly_goal_hours numeric(4,1) not null default 10.0,
    show_on_leaderboard boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- =========================
-- SUBJECTS
-- =========================
create table if not exists public.subjects (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    name text not null,
    emoji text not null default '📚',
    color_hex text not null default '#A7C7FF',
    created_at timestamptz not null default now(),
    unique (user_id, name)
);

-- =========================
-- STUDY SESSIONS
-- =========================
create table if not exists public.study_sessions (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.profiles(id) on delete cascade,
    subject_id uuid references public.subjects(id) on delete set null,
    subject_name text not null default 'Study',
    subject_emoji text not null default '📚',
    started_at timestamptz not null,
    ended_at timestamptz not null,
    duration_seconds integer not null check (duration_seconds >= 60 and duration_seconds <= 43200),
    mode text not null default 'stopwatch',
    created_at timestamptz not null default now()
);

create index if not exists idx_sessions_user_started on public.study_sessions(user_id, started_at desc);
create index if not exists idx_sessions_started on public.study_sessions(started_at desc);

-- =========================
-- FRIENDSHIPS
-- =========================
create table if not exists public.friendships (
    id uuid primary key default gen_random_uuid(),
    requester_id uuid not null references public.profiles(id) on delete cascade,
    addressee_id uuid not null references public.profiles(id) on delete cascade,
    status text not null check (status in ('pending', 'accepted', 'declined', 'blocked')),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (requester_id, addressee_id),
    check (requester_id <> addressee_id)
);

create index if not exists idx_friendships_users on public.friendships(requester_id, addressee_id);

-- =========================
-- LIVE STATUS
-- =========================
create table if not exists public.live_status (
    user_id uuid primary key references public.profiles(id) on delete cascade,
    is_studying boolean not null default false,
    subject_name text not null default '',
    subject_emoji text not null default '📚',
    started_at timestamptz,
    updated_at timestamptz not null default now()
);

-- =========================
-- NUDGES
-- =========================
create table if not exists public.nudges (
    id uuid primary key default gen_random_uuid(),
    from_user_id uuid not null references public.profiles(id) on delete cascade,
    to_user_id uuid not null references public.profiles(id) on delete cascade,
    message text not null default 'Keep going! 🌟',
    created_at timestamptz not null default now(),
    seen boolean not null default false
);

create index if not exists idx_nudges_to on public.nudges(to_user_id, created_at desc);

-- =========================
-- UPDATED AT TRIGGER
-- =========================
create or replace function public.handle_updated_at()
returns trigger as $$
begin
    new.updated_at = now();
    return new;
end;
$$ language plpgsql;

drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles
for each row execute function public.handle_updated_at();

drop trigger if exists friendships_updated_at on public.friendships;
create trigger friendships_updated_at before update on public.friendships
for each row execute function public.handle_updated_at();

-- =========================
-- VIEWS: LEADERBOARD TOTALS
-- =========================
create or replace view public.leaderboard_daily as
select
    p.id as user_id,
    p.username,
    p.display_name,
    p.avatar_emoji,
    p.avatar_color,
    coalesce(sum(s.duration_seconds), 0)::integer as total_seconds
from public.profiles p
left join public.study_sessions s
    on s.user_id = p.id
    and s.started_at >= date_trunc('day', now())
    and s.started_at < date_trunc('day', now()) + interval '1 day'
where p.show_on_leaderboard = true
group by p.id, p.username, p.display_name, p.avatar_emoji, p.avatar_color;

create or replace view public.leaderboard_weekly as
select
    p.id as user_id,
    p.username,
    p.display_name,
    p.avatar_emoji,
    p.avatar_color,
    coalesce(sum(s.duration_seconds), 0)::integer as total_seconds
from public.profiles p
left join public.study_sessions s
    on s.user_id = p.id
    and s.started_at >= date_trunc('week', now())
    and s.started_at < date_trunc('week', now()) + interval '1 week'
where p.show_on_leaderboard = true
group by p.id, p.username, p.display_name, p.avatar_emoji, p.avatar_color;

create or replace view public.leaderboard_monthly as
select
    p.id as user_id,
    p.username,
    p.display_name,
    p.avatar_emoji,
    p.avatar_color,
    coalesce(sum(s.duration_seconds), 0)::integer as total_seconds
from public.profiles p
left join public.study_sessions s
    on s.user_id = p.id
    and s.started_at >= date_trunc('month', now())
    and s.started_at < date_trunc('month', now()) + interval '1 month'
where p.show_on_leaderboard = true
group by p.id, p.username, p.display_name, p.avatar_emoji, p.avatar_color;

create or replace view public.leaderboard_all_time as
select
    p.id as user_id,
    p.username,
    p.display_name,
    p.avatar_emoji,
    p.avatar_color,
    coalesce(sum(s.duration_seconds), 0)::integer as total_seconds
from public.profiles p
left join public.study_sessions s on s.user_id = p.id
where p.show_on_leaderboard = true
group by p.id, p.username, p.display_name, p.avatar_emoji, p.avatar_color;

-- =========================
-- FUNCTION: TOTAL HOURS (for medal tier)
-- =========================
create or replace function public.total_hours_for_user(uid uuid)
returns numeric as $$
    select coalesce(sum(duration_seconds), 0)::numeric / 3600.0
    from public.study_sessions
    where user_id = uid;
$$ language sql stable;

-- =========================
-- FUNCTION: STREAK DAYS
-- =========================
create or replace function public.streak_days_for_user(uid uuid)
returns integer as $$
with daily as (
    select distinct date_trunc('day', started_at at time zone 'utc')::date as day
    from public.study_sessions
    where user_id = uid and duration_seconds >= 900
),
numbered as (
    select day, (current_date - day) as diff,
           row_number() over (order by day desc) as rn
    from daily
    where day <= current_date
)
select coalesce(count(*)::integer, 0)
from numbered
where day = current_date - (rn - 1) * interval '1 day';
$$ language sql stable;

-- =========================
-- ROW LEVEL SECURITY
-- =========================
alter table public.profiles enable row level security;
alter table public.subjects enable row level security;
alter table public.study_sessions enable row level security;
alter table public.friendships enable row level security;
alter table public.live_status enable row level security;
alter table public.nudges enable row level security;

-- Profiles: anyone authenticated can read public profiles; users write their own.
drop policy if exists "Profiles are viewable" on public.profiles;
create policy "Profiles are viewable" on public.profiles for select using (true);
drop policy if exists "Users insert own profile" on public.profiles;
create policy "Users insert own profile" on public.profiles for insert with check (auth.uid() = id);
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update using (auth.uid() = id);

-- Subjects: users manage their own.
drop policy if exists "Subjects select own" on public.subjects;
create policy "Subjects select own" on public.subjects for select using (auth.uid() = user_id);
drop policy if exists "Subjects insert own" on public.subjects;
create policy "Subjects insert own" on public.subjects for insert with check (auth.uid() = user_id);
drop policy if exists "Subjects update own" on public.subjects;
create policy "Subjects update own" on public.subjects for update using (auth.uid() = user_id);
drop policy if exists "Subjects delete own" on public.subjects;
create policy "Subjects delete own" on public.subjects for delete using (auth.uid() = user_id);

-- Sessions: users write own, can read friends + public leaderboard users.
drop policy if exists "Sessions select visible" on public.study_sessions;
create policy "Sessions select visible" on public.study_sessions for select using (
    auth.uid() = user_id
    or exists (
        select 1 from public.friendships f
        where f.status = 'accepted'
        and ((f.requester_id = auth.uid() and f.addressee_id = user_id)
          or (f.addressee_id = auth.uid() and f.requester_id = user_id))
    )
    or exists (select 1 from public.profiles p where p.id = user_id and p.show_on_leaderboard = true)
);
drop policy if exists "Sessions insert own" on public.study_sessions;
create policy "Sessions insert own" on public.study_sessions for insert with check (auth.uid() = user_id);
drop policy if exists "Sessions update own" on public.study_sessions;
create policy "Sessions update own" on public.study_sessions for update using (auth.uid() = user_id);
drop policy if exists "Sessions delete own" on public.study_sessions;
create policy "Sessions delete own" on public.study_sessions for delete using (auth.uid() = user_id);

-- Friendships: involved users can read/write.
drop policy if exists "Friendships select involved" on public.friendships;
create policy "Friendships select involved" on public.friendships for select using (
    auth.uid() = requester_id or auth.uid() = addressee_id
);
drop policy if exists "Friendships insert requester" on public.friendships;
create policy "Friendships insert requester" on public.friendships for insert with check (auth.uid() = requester_id);
drop policy if exists "Friendships update involved" on public.friendships;
create policy "Friendships update involved" on public.friendships for update using (
    auth.uid() = requester_id or auth.uid() = addressee_id
);

-- Live status: readable by all authenticated, writable by owner.
drop policy if exists "Live status viewable" on public.live_status;
create policy "Live status viewable" on public.live_status for select using (true);
drop policy if exists "Live status insert own" on public.live_status;
create policy "Live status insert own" on public.live_status for insert with check (auth.uid() = user_id);
drop policy if exists "Live status update own" on public.live_status;
create policy "Live status update own" on public.live_status for update using (auth.uid() = user_id);

-- Nudges: sender/recipient can read, sender can insert, recipient can update (seen).
drop policy if exists "Nudges select involved" on public.nudges;
create policy "Nudges select involved" on public.nudges for select using (
    auth.uid() = from_user_id or auth.uid() = to_user_id
);
drop policy if exists "Nudges insert sender" on public.nudges;
create policy "Nudges insert sender" on public.nudges for insert with check (auth.uid() = from_user_id);
drop policy if exists "Nudges update recipient" on public.nudges;
create policy "Nudges update recipient" on public.nudges for update using (auth.uid() = to_user_id);

-- =========================
-- REALTIME
-- =========================
-- Enable realtime for tables that need live updates (run in dashboard or via SQL):
alter publication supabase_realtime add table public.study_sessions;
alter publication supabase_realtime add table public.live_status;
alter publication supabase_realtime add table public.nudges;
alter publication supabase_realtime add table public.friendships;

-- =========================
-- AUTO-CREATE PROFILE ON SIGNUP
-- =========================
create or replace function public.handle_new_user()
returns trigger as $$
begin
    insert into public.profiles (id, username, display_name, avatar_emoji)
    values (
        new.id,
        coalesce(new.raw_user_meta_data->>'username', 'user_' || substr(new.id::text, 1, 8)),
        coalesce(new.raw_user_meta_data->>'display_name', 'New Racer'),
        coalesce(new.raw_user_meta_data->>'avatar_emoji', '🌟')
    );
    insert into public.live_status (user_id, is_studying) values (new.id, false);
    return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();
