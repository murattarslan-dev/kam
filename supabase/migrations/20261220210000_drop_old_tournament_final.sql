-- Turnuva finali game işlevine taşındı (final.ts). Eski SQL yolu siliniyor.
-- Murat panelde SQL Editor'da çalıştırır.
drop trigger if exists battles_tournament_end on public.battles;
drop function if exists public.tournament_on_battle_end();
drop function if exists public.tournament_final_sync(text);
drop function if exists public.tournament_final_join(text, jsonb, integer);
drop function if exists public.tournament_final_vs_bot(text, jsonb, integer);
drop function if exists public.tournament_final_report(uuid, text, bigint, integer);
drop function if exists public.tournament_final_copy(text);
drop function if exists public.tournament_final_advance(text);
drop function if exists public.tournament_final_build(text);
drop function if exists public.tournament_final_mine(text, public.events);
drop function if exists public.tournament_bracket_mine(text, public.events);
drop function if exists public.tournament_bot_battle(text, public.tournament_bracket, text, jsonb, jsonb, integer);
drop function if exists public.tournament_tie(text, integer, integer);
drop function if exists public.tournament_leg_opens(public.events, integer, integer);
drop function if exists public.tournament_leg_closes(public.events, integer, integer);
drop function if exists public.tournament_round_opens(public.events, integer);
drop function if exists public.tournament_round_closes(public.events, integer);
drop function if exists public.tournament_cfg(public.events, text, integer);
drop table if exists public.tournament_final;
