alter table public.profiles add column if not exists plus boolean not null default false;
alter table public.profiles add column if not exists plus_since timestamptz;
create or replace function public.protect_plus() returns trigger language plpgsql as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    new.plus := old.plus;
    new.plus_since := old.plus_since;
  end if;
  return new;
end $$;
drop trigger if exists protect_plus on public.profiles;
create trigger protect_plus before update on public.profiles for each row execute function public.protect_plus();
