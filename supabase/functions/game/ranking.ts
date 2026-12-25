// Boylar arası sıralama (Murat 23 Ara): Boy Gücü ve Boy Şanı.
//
//   Boy Gücü: üyelerin savaş gücü toplamı.
//   Boy Şanı: üyelerin başlangıç Şan'ının (1000) üstünde kazandıklarının
//             toplamı. Düz toplam alınsaydı hiç savaşmayan kalabalık boy öne
//             geçerdi; 1000'in altındaki üye boyunu aşağı çekmez.
//
// Önsöz'ü bitirmemiş üyeler sayılmaz (Murat 25 Ara); hiç bitirmiş üyesi
// olmayan boy listede görünmez.
//
// Toplamlar saklanmaz, her istekte güncel üyelerden hesaplanır: üye katılıp
// ayrılınca ya da Şan'ı değişince ayrıca bir yere yazmak gerekmez.

import { Json, sql } from "./shared.ts";

const BASE_SAN = 1000;
const PAGE = 100;

/// İlk 100 boy ve oyuncunun kendi boyu (ilk 100'de olmasa da).
export async function boyRanking(uid: string, a: Json): Promise<Json> {
  const order = a.by === "san"
    ? sql`san desc, power desc, created_at, id`
    : sql`power desc, san desc, created_at, id`;
  const rows = await sql`
    with totals as (
      select o.id, o.name, o.tag, o.motto, o.banner, o.join_mode, o.min_power,
             o.leader_id, o.created_at, o.member_count,
             sum(coalesce(p.war_power, 0)) as power,
             sum(greatest(p.san - ${BASE_SAN}::int, 0)) as san
      from public.obalar o
      join public.oba_members m on m.oba_id = o.id
      join public.profiles p on p.id = m.player_id and p.prologue_done
      group by o.id
    ), ranked as (
      select *, row_number() over (order by ${order}) as rank from totals
    )
    select r.*, r.id = me.oba_id as mine
    from ranked r
    left join public.oba_members me on me.player_id = ${uid}
    where r.rank <= ${PAGE} or r.id = me.oba_id
    order by r.rank`;
  const list = rows.map((r) => ({
    id: Number(r.id),
    name: r.name,
    tag: r.tag,
    motto: r.motto,
    banner: r.banner,
    join_mode: r.join_mode,
    min_power: Number(r.min_power),
    leader_id: r.leader_id,
    member_count: Number(r.member_count),
    rank: Number(r.rank),
    power: Number(r.power),
    san: Number(r.san),
    mine: r.mine === true,
  }));
  return {
    top: list.filter((r) => r.rank <= PAGE),
    mine: list.find((r) => r.mine) ?? null,
  };
}
