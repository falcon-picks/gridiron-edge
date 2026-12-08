-- Saved (locked) squares. The administrator can save squares for a player (by their permanent
-- player number, which belongs to their device). Every new board automatically puts that
-- player's name on their saved squares, and open boards get them filled in right away.
-- The administrator can pause a player's saved squares, resume them, or remove them.
-- Run once in Supabase's SQL Editor (after boards.sql, board_player_numbers.sql and players.sql).

create table if not exists public.square_locks (
  square     int primary key check (square between 0 and 99),   -- 0 = top-left, row by row
  player_no  bigint not null references public.players (number) on delete cascade,
  active     boolean not null default true,                     -- false = paused
  created_at timestamptz not null default now()
);

alter table public.square_locks enable row level security;
drop policy if exists "square locks: anyone reads" on public.square_locks;
create policy "square locks: anyone reads" on public.square_locks for select using (true);
drop policy if exists "square locks: admin writes" on public.square_locks;
create policy "square locks: admin writes" on public.square_locks for all using (public.is_admin()) with check (public.is_admin());
grant select on public.square_locks to anon, authenticated;
grant insert, update, delete on public.square_locks to authenticated;

-- Puts every active saved square on one board (skips squares someone already has).
create or replace function public.fill_saved_squares(p_board bigint) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into board_squares (board_id, square, name, user_id, player_no)
  select p_board, l.square, p.name, p.user_id, p.number
  from square_locks l join players p on p.number = l.player_no
  where l.active
  on conflict (board_id, square) do nothing;
  get diagnostics n = row_count;
  return n;
end;
$$;
revoke all on function public.fill_saved_squares(bigint) from public, anon, authenticated;

-- New boards get the saved squares automatically.
create or replace function public.boards_fill_saved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform public.fill_saved_squares(new.id);
  return new;
end;
$$;
drop trigger if exists boards_fill_saved on public.boards;
create trigger boards_fill_saved after insert on public.boards for each row execute function public.boards_fill_saved();

-- Administrator: fill saved squares on every board that's still open (numbers not drawn, game not started).
create or replace function public.apply_saved_squares() returns int
language plpgsql security definer set search_path = public as $$
declare b record; total int := 0;
begin
  if not public.is_admin() then raise exception 'Only the administrator can do that'; end if;
  for b in select id from boards where top_digits is null and (kickoff is null or kickoff > now()) loop
    total := total + public.fill_saved_squares(b.id);
  end loop;
  return total;
end;
$$;
revoke all on function public.apply_saved_squares() from public;
grant execute on function public.apply_saved_squares() to authenticated;

