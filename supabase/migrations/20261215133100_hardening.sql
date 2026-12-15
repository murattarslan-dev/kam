revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.set_hp_at() from public, anon, authenticated;
create index battle_moves_player_idx on public.battle_moves (player_id);
create index battles_winner_idx on public.battles (winner);
