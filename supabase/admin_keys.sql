-- The administrator's personal data-service keys (CollegeFootballData, balldontlie, The Odds API),
-- kept so every device the administrator signs in on gets them filled in automatically.
-- Only the administrator can read or change them; players never see them.
-- Run once in Supabase's SQL Editor (after setup.sql).

create table if not exists public.admin_keys (
  name       text primary key check (name in ('cfbdKey', 'nbaKey', 'oddsKey')),
  value      text not null check (char_length(value) between 1 and 200),
  updated_at timestamptz not null default now()
);

alter table public.admin_keys enable row level security;
drop policy if exists "admin keys: admin only" on public.admin_keys;
create policy "admin keys: admin only" on public.admin_keys for all using (public.is_admin()) with check (public.is_admin());
revoke all on public.admin_keys from anon;
grant select, insert, update, delete on public.admin_keys to authenticated;
