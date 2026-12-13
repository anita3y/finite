-- Finite: database setup. Paste all of this into Supabase → SQL Editor → New query → Run.

-- Profiles (one per account)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  name text not null,
  avatar_url text,
  created_at timestamptz default now()
);

-- Who you follow (your "friends")
create table if not exists public.follows (
  user_id uuid references public.profiles(id) on delete cascade,
  friend_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz default now(),
  primary key (user_id, friend_id)
);

-- Focus sessions (a live session has ended_at = null)
create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  minutes int default 0,
  sprite_url text,
  frame_count int default 0,
  created_at timestamptz default now()
);

-- Day posts
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null default current_date,
  summary text,
  focus_minutes int default 0,
  created_at timestamptz default now()
);

create table if not exists public.likes (
  post_id uuid references public.posts(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  primary key (post_id, user_id)
);

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 280),
  created_at timestamptz default now()
);

-- Row level security
alter table public.profiles enable row level security;
alter table public.follows  enable row level security;
alter table public.sessions enable row level security;
alter table public.posts    enable row level security;
alter table public.likes    enable row level security;
alter table public.comments enable row level security;

-- helper: can the signed-in user see this person's stuff? (themselves or someone they follow)
create or replace function public.can_see(owner uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select owner = auth.uid() or exists (
    select 1 from public.follows f where f.user_id = auth.uid() and f.friend_id = owner
  );
$$;

drop policy if exists "profiles read" on public.profiles;
create policy "profiles read" on public.profiles for select to authenticated using (true);
drop policy if exists "profiles own write" on public.profiles;
create policy "profiles own write" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists "profiles own insert" on public.profiles;
create policy "profiles own insert" on public.profiles for insert to authenticated with check (id = auth.uid());

drop policy if exists "follows read" on public.follows;
create policy "follows read" on public.follows for select to authenticated using (user_id = auth.uid() or friend_id = auth.uid());
drop policy if exists "follows add" on public.follows;
create policy "follows add" on public.follows for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "follows remove" on public.follows;
create policy "follows remove" on public.follows for delete to authenticated using (user_id = auth.uid());

drop policy if exists "sessions read" on public.sessions;
create policy "sessions read" on public.sessions for select to authenticated using (public.can_see(user_id));
drop policy if exists "sessions add" on public.sessions;
create policy "sessions add" on public.sessions for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "sessions edit" on public.sessions;
create policy "sessions edit" on public.sessions for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "sessions remove" on public.sessions;
create policy "sessions remove" on public.sessions for delete to authenticated using (user_id = auth.uid());

drop policy if exists "posts read" on public.posts;
create policy "posts read" on public.posts for select to authenticated using (public.can_see(user_id));
drop policy if exists "posts add" on public.posts;
create policy "posts add" on public.posts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "posts remove" on public.posts;
create policy "posts remove" on public.posts for delete to authenticated using (user_id = auth.uid());

drop policy if exists "likes read" on public.likes;
create policy "likes read" on public.likes for select to authenticated using (true);
drop policy if exists "likes add" on public.likes;
create policy "likes add" on public.likes for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "likes remove" on public.likes;
create policy "likes remove" on public.likes for delete to authenticated using (user_id = auth.uid());

drop policy if exists "comments read" on public.comments;
create policy "comments read" on public.comments for select to authenticated using (true);
drop policy if exists "comments add" on public.comments;
create policy "comments add" on public.comments for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "comments remove" on public.comments;
create policy "comments remove" on public.comments for delete to authenticated using (user_id = auth.uid());

-- Create a profile automatically when someone signs up
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, username, name)
  values (
    new.id,
    coalesce(nullif(lower(new.raw_user_meta_data->>'username'), ''), 'user' || substr(new.id::text, 1, 6)),
    coalesce(nullif(new.raw_user_meta_data->>'name', ''), 'Friend')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Storage: public buckets for timelapses and profile photos
insert into storage.buckets (id, name, public) values ('lapses', 'lapses', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('avatars', 'avatars', true) on conflict (id) do nothing;

drop policy if exists "media upload own folder" on storage.objects;
create policy "media upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id in ('lapses', 'avatars') and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "media update own folder" on storage.objects;
create policy "media update own folder" on storage.objects for update to authenticated
  using (bucket_id in ('lapses', 'avatars') and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "media read" on storage.objects;
create policy "media read" on storage.objects for select using (bucket_id in ('lapses', 'avatars'));

-- Grants for the API
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on function public.can_see(uuid) to authenticated;
