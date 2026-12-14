-- ============================================================================
-- StudyRace update 2 (v1.1): avatar URLs + voice message fields
-- Run this in Supabase Dashboard > SQL Editor.
-- Safe to run again (idempotent). New columns are added at the END of views.
-- ============================================================================

-- 1) Profile avatar URL -------------------------------------------------------
alter table public.profiles add column if not exists avatar_url text;

-- 2) Voice message fields ----------------------------------------------------
alter table public.messages add column if not exists kind text not null default 'text';
alter table public.messages add column if not exists audio_url text;
alter table public.messages add column if not exists audio_duration_ms integer;

do $$
begin
    if not exists (
        select 1 from pg_constraint
        where conname = 'messages_kind_check'
          and conrelid = 'public.messages'::regclass
    ) then
        alter table public.messages
            add constraint messages_kind_check check (kind in ('text', 'voice'));
    end if;
end;
$$;

-- 3) Storage buckets (public). Users may only write inside their own folder. -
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

-- 4) Leaderboard RPC (avatar_url added at the END) ---------------------------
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

revoke all on function public.get_leaderboard(text, text) from public;
grant execute on function public.get_leaderboard(text, text) to authenticated;
