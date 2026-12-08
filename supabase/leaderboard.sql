-- Leaderboard: every certified ticket in a league, so the app can rank players by baseballs won.
-- Shows no account IDs. A pick's choice stays hidden ("hidden") until its game has started,
-- so nobody can copy someone else's picks. Only invited players (and the administrator) can read it.
-- Run once in Supabase's SQL Editor (after tickets.sql, certify.sql and invites.sql).

create or replace function public.leaderboard_tickets(p_league text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'number', t.number, 'name', coalesce(p.name, t.name), 'wager', t.wager, 'legs', t.legs,
    'placed_at', t.placed_at, 'certified_at', t.certified_at, 'voided_at', null, 'player_no', t.player_no,
    'ticket_picks', (select coalesce(jsonb_agg(jsonb_build_object(
        'game_id', tp.game_id, 'matchup', tp.matchup, 'kind', tp.kind,
        'choice', case when tp.kickoff <= now() then tp.choice else 'hidden' end,
        'line', tp.line, 'kickoff', tp.kickoff)), '[]'::jsonb)
      from ticket_picks tp where tp.ticket_number = t.number)
  ) order by t.number), '[]'::jsonb)
  from tickets t left join players p on p.number = t.player_no
  where public.is_member() and t.league = p_league and t.certified_at is not null;
$$;
revoke all on function public.leaderboard_tickets(text) from public;
grant execute on function public.leaderboard_tickets(text) to authenticated;
