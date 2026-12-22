// Arena sıralama savaşı (Murat 22 Ara). Kurallar kam_core'da
// (packages/kam_core/lib/src/arena.dart); burada rakip adayları getirilir
// ve Şan profile yazılır.

import { Json, Tx } from "./shared.ts";

/// Listenin kurulduğu eylemler (aday gerekir).
export const ARENA_LIST = new Set(["arena_offers", "arena_refresh"]);

/// Gücü yakın oyuncular (rastgele 40) ve verileri. Aralık geniş tutulur:
/// kesin seçimi kam_core takım gücüne göre yapar. Engellenenler çıkmaz.
export async function arenaCandidates(tx: Tx, uid: string): Promise<Json[]> {
  const rows = await tx`select p.id, p.display_name as name, s.data as state
    from public.profiles p
    join public.player_state s on s.player_id = p.id
    cross join (select greatest(war_power, 1)::numeric as mine
                from public.profiles where id = ${uid}) me
    where p.id <> ${uid} and p.war_power between me.mine * 0.4 and me.mine * 2.5
      and not exists (select 1 from public.player_blocks b
        where (b.blocker = ${uid} and b.blocked = p.id)
           or (b.blocker = p.id and b.blocked = ${uid}))
    order by random() limit 40`;
  return rows.map((r) => ({ id: r.id, name: r.name, state: r.state }));
}

/// Seçilen rakip oyuncunun verisi (gezgin kamsa ya da hesap yoksa null).
export async function arenaRival(tx: Tx, data: Json, offer: unknown): Promise<Json> {
  const id = data?.arena?.offers?.[Number(offer)]?.id;
  if (typeof id !== "string") return null;
  const [r] = await tx`select data from public.player_state where player_id = ${id}`;
  return r?.data ?? null;
}

/// Savaş açılırken yenilginin Şan'ı peşin düşer: yarım bırakmak, çıkmak ya
/// da uygulamayı kapatmak yenilgidir, ayrıca bir şey yazmak gerekmez.
export async function arenaStake(tx: Tx, uid: string, meta: Json): Promise<void> {
  const [p] = await tx`select san from public.profiles where id = ${uid} for update`;
  meta.taken = Math.min(Number(p?.san ?? 0), Number(meta.loss));
  await tx`update public.profiles set san = san - ${meta.taken} where id = ${uid}`;
}

/// Biten savaşın Şan değişimi: galibiyette peşin düşen geri gelir ve
/// kazanç eklenir, beraberlikte yalnız geri gelir. Saldırılan oyuncunun
/// Şan'ı değişmez (savaşta kendisi yok).
export async function arenaSettle(
  tx: Tx,
  uid: string,
  meta: Json,
  winner: string | null,
): Promise<number> {
  const taken = Number(meta.taken ?? 0);
  const delta = winner === "a" ? Number(meta.win) : winner === null ? 0 : -taken;
  const back = delta + taken;
  if (back > 0) {
    await tx`update public.profiles set san = san + ${back} where id = ${uid}`;
  }
  return delta;
}
