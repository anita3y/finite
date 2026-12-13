create table if not exists public.nudges (
  id bigint generated always as identity primary key,
  from_id uuid not null references public.profiles(id) on delete cascade,
  to_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null default 'nudge',
  seen boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists nudges_to_idx on public.nudges (to_id, seen, created_at desc);
alter table public.nudges enable row level security;
drop policy if exists "read my nudges" on public.nudges;
create policy "read my nudges" on public.nudges for select using (to_id = auth.uid() or from_id = auth.uid());
drop policy if exists "send nudges to friends" on public.nudges;
create policy "send nudges to friends" on public.nudges for insert with check (from_id = auth.uid() and exists (select 1 from public.follows f where f.user_id = auth.uid() and f.friend_id = to_id));
drop policy if exists "mark my nudges seen" on public.nudges;
create policy "mark my nudges seen" on public.nudges for update using (to_id = auth.uid()) with check (to_id = auth.uid());
grant select, insert, update on public.nudges to authenticated;
