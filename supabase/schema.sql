-- Riwaq core schema — apply only to the dedicated Riwaq Supabase project.
-- Requires Supabase's standard auth and storage schemas.
begin;

create extension if not exists pgcrypto with schema extensions;

do $$ begin
  create type public.profile_visibility as enum ('public', 'private');
exception when duplicate_object then null; end $$;
do $$ begin
  create type public.post_visibility as enum ('public', 'followers', 'private');
exception when duplicate_object then null; end $$;
do $$ begin
  create type public.follow_status as enum ('pending', 'accepted');
exception when duplicate_object then null; end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null,
  display_name text not null default '',
  bio text not null default '',
  avatar_path text,
  visibility public.profile_visibility not null default 'public',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_username_format check (username ~ '^[a-zA-Z0-9_]{3,30}$'),
  constraint profiles_display_name_length check (char_length(display_name) <= 80),
  constraint profiles_bio_length check (char_length(bio) <= 280)
);

create unique index if not exists profiles_username_lower_uq on public.profiles (lower(username));

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null default '',
  visibility public.post_visibility not null default 'public',
  request_key uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint posts_body_length check (char_length(body) <= 5000),
  constraint posts_body_or_media check (char_length(trim(body)) > 0 or exists (
    select 1 from public.post_media pm where pm.post_id = id
  ))
);
create unique index if not exists posts_author_request_key_uq on public.posts(author_id, request_key);
create index if not exists posts_feed_created_idx on public.posts(created_at desc, id desc);
create index if not exists posts_author_created_idx on public.posts(author_id, created_at desc);

create table if not exists public.post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  storage_path text not null unique,
  mime_type text not null check (mime_type in ('image/jpeg','image/png','image/webp')),
  byte_size bigint not null check (byte_size > 0 and byte_size <= 10485760),
  width integer check (width between 1 and 12000),
  height integer check (height between 1 and 12000),
  position smallint not null default 0 check (position between 0 and 9),
  created_at timestamptz not null default now(),
  constraint post_media_path_owner check (split_part(storage_path, '/', 1) = owner_id::text)
);
create index if not exists post_media_post_idx on public.post_media(post_id, position);

create table if not exists public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
create index if not exists likes_post_idx on public.likes(post_id);

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint comments_body_length check (char_length(trim(body)) between 1 and 2000)
);
create index if not exists comments_post_created_idx on public.comments(post_id, created_at asc, id asc);
create index if not exists comments_author_created_idx on public.comments(author_id, created_at desc);

create table if not exists public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followed_id uuid not null references public.profiles(id) on delete cascade,
  status public.follow_status not null default 'accepted',
  created_at timestamptz not null default now(),
  primary key (follower_id, followed_id),
  constraint follows_no_self check (follower_id <> followed_id)
);
create index if not exists follows_followed_status_idx on public.follows(followed_id, status, created_at desc);
create index if not exists follows_follower_status_idx on public.follows(follower_id, status, created_at desc);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  kind text not null check (kind in ('follow','like','comment')),
  post_id uuid references public.posts(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  constraint notifications_not_self check (actor_id is null or actor_id <> recipient_id)
);
create index if not exists notifications_recipient_created_idx on public.notifications(recipient_id, created_at desc);
create index if not exists notifications_unread_idx on public.notifications(recipient_id, created_at desc) where read_at is null;

-- Maintain server-owned timestamps. Clients cannot set these columns through grants.
create or replace function public.riwaq_touch_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function public.riwaq_touch_updated_at() from public, anon, authenticated;

drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at before update on public.profiles
for each row execute function public.riwaq_touch_updated_at();
drop trigger if exists posts_touch_updated_at on public.posts;
create trigger posts_touch_updated_at before update on public.posts
for each row execute function public.riwaq_touch_updated_at();
drop trigger if exists comments_touch_updated_at on public.comments;
create trigger comments_touch_updated_at before update on public.comments
for each row execute function public.riwaq_touch_updated_at();

alter table public.profiles enable row level security;
alter table public.posts enable row level security;
alter table public.post_media enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.follows enable row level security;
alter table public.notifications enable row level security;

-- Remove previous policies of these names to make this script safely re-runnable.
drop policy if exists profiles_read_visible on public.profiles;
drop policy if exists profiles_insert_self on public.profiles;
drop policy if exists profiles_update_self on public.profiles;
drop policy if exists posts_read_visible on public.posts;
drop policy if exists posts_insert_self on public.posts;
drop policy if exists posts_update_self on public.posts;
drop policy if exists posts_delete_self on public.posts;
drop policy if exists media_read_visible on public.post_media;
drop policy if exists media_insert_own_post on public.post_media;
drop policy if exists media_delete_own_post on public.post_media;
drop policy if exists likes_read_visible on public.likes;
drop policy if exists likes_insert_self_visible_post on public.likes;
drop policy if exists likes_delete_self on public.likes;
drop policy if exists comments_read_visible on public.comments;
drop policy if exists comments_insert_self_visible_post on public.comments;
drop policy if exists comments_update_self on public.comments;
drop policy if exists comments_delete_self on public.comments;
drop policy if exists follows_read_involved on public.follows;
drop policy if exists follows_insert_self on public.follows;
drop policy if exists follows_update_target on public.follows;
drop policy if exists follows_delete_involved on public.follows;
drop policy if exists notifications_read_recipient on public.notifications;
drop policy if exists notifications_update_recipient on public.notifications;

create policy profiles_read_visible on public.profiles for select to authenticated
using (
  id = (select auth.uid())
  or visibility = 'public'
  or exists (
    select 1 from public.follows f
    where f.follower_id = (select auth.uid())
      and f.followed_id = profiles.id and f.status = 'accepted'
  )
);
create policy profiles_insert_self on public.profiles for insert to authenticated
with check (id = (select auth.uid()));
create policy profiles_update_self on public.profiles for update to authenticated
using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy posts_read_visible on public.posts for select to authenticated
using (
  author_id = (select auth.uid())
  or visibility = 'public'
  or (
    visibility = 'followers' and exists (
      select 1 from public.follows f
      where f.follower_id = (select auth.uid())
        and f.followed_id = posts.author_id and f.status = 'accepted'
    )
  )
);
create policy posts_insert_self on public.posts for insert to authenticated
with check (author_id = (select auth.uid()));
create policy posts_update_self on public.posts for update to authenticated
using (author_id = (select auth.uid())) with check (author_id = (select auth.uid()));
create policy posts_delete_self on public.posts for delete to authenticated
using (author_id = (select auth.uid()));

create policy media_read_visible on public.post_media for select to authenticated
using (
  exists (select 1 from public.posts p where p.id = post_media.post_id)
);
create policy media_insert_own_post on public.post_media for insert to authenticated
with check (
  owner_id = (select auth.uid())
  and exists (select 1 from public.posts p where p.id = post_media.post_id and p.author_id = (select auth.uid()))
);
create policy media_delete_own_post on public.post_media for delete to authenticated
using (
  owner_id = (select auth.uid())
  and exists (select 1 from public.posts p where p.id = post_media.post_id and p.author_id = (select auth.uid()))
);

create policy likes_read_visible on public.likes for select to authenticated
using (exists (select 1 from public.posts p where p.id = likes.post_id));
create policy likes_insert_self_visible_post on public.likes for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (select 1 from public.posts p where p.id = likes.post_id)
);
create policy likes_delete_self on public.likes for delete to authenticated
using (user_id = (select auth.uid()));

create policy comments_read_visible on public.comments for select to authenticated
using (exists (select 1 from public.posts p where p.id = comments.post_id));
create policy comments_insert_self_visible_post on public.comments for insert to authenticated
with check (
  author_id = (select auth.uid())
  and exists (select 1 from public.posts p where p.id = comments.post_id)
);
create policy comments_update_self on public.comments for update to authenticated
using (author_id = (select auth.uid())) with check (author_id = (select auth.uid()));
create policy comments_delete_self on public.comments for delete to authenticated
using (author_id = (select auth.uid()));

create policy follows_read_involved on public.follows for select to authenticated
using (follower_id = (select auth.uid()) or followed_id = (select auth.uid()));
create policy follows_insert_self on public.follows for insert to authenticated
with check (follower_id = (select auth.uid()));
create policy follows_update_target on public.follows for update to authenticated
using (followed_id = (select auth.uid())) with check (followed_id = (select auth.uid()));
create policy follows_delete_involved on public.follows for delete to authenticated
using (follower_id = (select auth.uid()) or followed_id = (select auth.uid()));

create policy notifications_read_recipient on public.notifications for select to authenticated
using (recipient_id = (select auth.uid()));
create policy notifications_update_recipient on public.notifications for update to authenticated
using (recipient_id = (select auth.uid())) with check (recipient_id = (select auth.uid()));

-- Explicit grants: no anonymous access; clients cannot forge IDs/timestamps on server-owned columns.
revoke all on public.profiles, public.posts, public.post_media, public.likes,
  public.comments, public.follows, public.notifications from anon, authenticated;
grant select on public.profiles, public.posts, public.post_media, public.likes,
  public.comments, public.follows, public.notifications to authenticated;
grant insert (id, username, display_name, bio, avatar_path, visibility)
  on public.profiles to authenticated;
grant update (username, display_name, bio, avatar_path, visibility)
  on public.profiles to authenticated;
grant insert (id, author_id, body, visibility, request_key)
  on public.posts to authenticated;
grant update (body, visibility) on public.posts to authenticated;
grant delete on public.posts to authenticated;
grant insert (id, post_id, owner_id, storage_path, mime_type, byte_size, width, height, position)
  on public.post_media to authenticated;
grant delete on public.post_media to authenticated;
grant insert (user_id, post_id) on public.likes to authenticated;
grant delete on public.likes to authenticated;
grant insert (id, post_id, author_id, body) on public.comments to authenticated;
grant update (body) on public.comments to authenticated;
grant delete on public.comments to authenticated;
grant insert (follower_id, followed_id) on public.follows to authenticated;
grant update (status) on public.follows to authenticated;
grant delete on public.follows to authenticated;
grant update (read_at) on public.notifications to authenticated;

-- Private image bucket. The application must use signed URLs for private media.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('riwaq-media', 'riwaq-media', false, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists riwaq_storage_read_visible on storage.objects;
drop policy if exists riwaq_storage_insert_own_folder on storage.objects;
drop policy if exists riwaq_storage_delete_own_folder on storage.objects;
create policy riwaq_storage_read_visible on storage.objects for select to authenticated
using (
  bucket_id = 'riwaq-media'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or exists (
      select 1 from public.post_media pm
      join public.posts p on p.id = pm.post_id
      where pm.storage_path = name
    )
  )
);
create policy riwaq_storage_insert_own_folder on storage.objects for insert to authenticated
with check (
  bucket_id = 'riwaq-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
create policy riwaq_storage_delete_own_folder on storage.objects for delete to authenticated
using (
  bucket_id = 'riwaq-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

commit;
