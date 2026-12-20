-- Kural işlevleri game işlevine taşındı (Murat 20 Ara 12:41: SQL'de yalnız
-- tablo + RLS). Artık çağrılmayan eski SQL işlevleri ve player_inventory
-- kalkar. Kalanlar: tetikleyiciler, RLS'in kullandığı oba_of/oba_role,
-- oba_name_of (oba_message_stamp), is_blocked_pair ve turnuva finali
-- işlevleri (final yeniden tasarlanacak).
-- Murat panelin SQL Editor'ünde iki parça halinde çalıştırır.

-- 1. parça: oba, arkadaşlık, engelleme, envanter
drop function if exists public.oba_create(text, text, text, text, bigint);
drop function if exists public.oba_update(text, text, text, bigint);
drop function if exists public.oba_join(bigint);
drop function if exists public.oba_answer(bigint, boolean);
drop function if exists public.oba_invite(uuid);
drop function if exists public.oba_leave();
drop function if exists public.oba_kick(uuid);
drop function if exists public.oba_set_role(uuid, text);
drop function if exists public.oba_disband();
drop function if exists public.oba_send_mail(text, text);
drop function if exists public.oba_offer_create(text, text, bigint, text, text, bigint);
drop function if exists public.oba_offer_cancel(bigint);
drop function if exists public.oba_offer_buy(bigint);
drop function if exists public.oba_add_member(bigint, uuid, text);
drop function if exists public.oba_remove_member(uuid, text);
drop function if exists public.oba_refund_offers(uuid);
drop function if exists public.oba_mail_to(uuid, bigint, text, uuid, jsonb);
drop function if exists public.oba_touch(bigint);
drop function if exists public.oba_system(bigint, text);
drop function if exists public.friend_request(uuid);
drop function if exists public.friend_answer(bigint, boolean);
drop function if exists public.friend_remove(uuid);
drop function if exists public.friend_count(uuid);
drop function if exists public.block_player(uuid);
drop function if exists public.unblock_player(uuid);
drop function if exists public.dm_mark_read(uuid);
drop function if exists public.inv_apply(bigint, jsonb, jsonb);
drop function if exists public.inv_init(bigint, jsonb, jsonb);
drop function if exists public.inv_json(public.player_inventory);
drop function if exists public.inv_add(uuid, text, text, bigint, boolean);
drop function if exists public.inv_valid(text, text);
drop table if exists public.player_inventory;

-- 2. parça: eski PvP ve turnuva ligi işlevleri, profiles.pvp_team
drop function if exists public.pvp_answer(uuid, boolean, jsonb, integer);
drop function if exists public.pvp_join_room(text, jsonb, integer);
drop function if exists public.pvp_ready(uuid, uuid, jsonb);
drop function if exists public.pvp_merciful(uuid, uuid);
drop function if exists public.pvp_challenge(uuid, jsonb, integer);
drop function if exists public.pvp_create_room(jsonb, integer);
drop function if exists public.pvp_invite_friend(uuid, jsonb, integer);
drop function if exists public.pvp_close_invites(uuid);
drop function if exists public.pvp_finish(uuid, text, bigint, integer);
drop function if exists public.pvp_apply_san(uuid, numeric);
drop function if exists public.pvp_begin(uuid);
drop function if exists public.pvp_cancel(uuid);
drop function if exists public.pvp_give_turn(uuid);
drop function if exists public.tournament_enter(text, jsonb);
drop function if exists public.tournament_start(text);
drop function if exists public.tournament_finish(uuid, boolean);
drop function if exists public.tournament_settle(uuid, boolean);
alter table public.profiles drop column if exists pvp_team;
