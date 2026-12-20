-- Bot ve hikaye savaşları da sunucuda (Murat 20 Ara): battles satırı,
-- hamleler game işlevinden. Bu savaşlara istemci doğrudan hamle yazamaz.
alter table public.battles drop constraint battles_kind_check;
alter table public.battles add constraint battles_kind_check
  check (kind = any (array['hikaye','pvp','dostluk','turnuva','hazirlik']));

drop policy if exists moves_insert on public.battle_moves;
create policy moves_insert on public.battle_moves for insert to authenticated
with check (
  player_id = (select auth.uid())
  and exists (
    select 1 from public.battles b
    where b.id = battle_moves.battle_id
      and b.status = 'suruyor'
      and b.kind in ('pvp','dostluk','turnuva')
      and ((select auth.uid()) = b.player_a or (select auth.uid()) = b.player_b)
  )
);
