// Turnuva ödülleri (Murat 22 Ara: tablo onaylı). Turnuva bitince her
// oyuncuya en yüksek basamağının ödülü posta olarak yazılır; oyuncu
// postadan alır (mail_claim). Zamanlanmış iş yok: oyunu açan ilk oyuncunun
// isteği bitmiş turnuvayı kapatır (tourTick). Ödül tablosu kam_core'da
// (TourRules.defaultPrizes), events.config.prizes ile değiştirilebilir.

import { Core, Json, RuleError, runCore, sql, Tx } from "./shared.ts";
import { finalSync } from "./final.ts";

const TICK_MS = 60_000;
let tickAt = 0;

/// Bitmiş, ödülü dağıtılmamış turnuvalar. Finali olanda ağaç da ilerler:
/// kimse FİNAL sekmesini açmasa da maçlar oynanır.
export async function tourTick(k: Core, now: number) {
  if (now - tickAt < TICK_MS) return;
  tickAt = now;
  try {
    const due = await sql`select id from public.events
      where kind = 'turnuva' and not (config ? 'prizes_sent')
        and coalesce((config->>'league_ends')::timestamptz, ends_at)
            <= ${new Date(now).toISOString()}`;
    for (const { id } of due) {
      await sql.begin(async (tx) => {
        // Aynı turnuvayı iki istek birden işlemesin; sırada bekleme yok.
        const [e] = await tx`select * from public.events
          where id = ${id} for update skip locked`;
        if (!e || e.config?.prizes_sent) return;
        await finalSync(k, tx, e, now);
        await sendPrizes(k, tx, e, now);
      });
    }
  } catch (e) {
    // Oyuncunun kendi isteği bundan etkilenmez; sonraki istekte denenir.
    console.error("turnuva ödülü", e);
  }
}

type Row = { player: string; place: string; rank: number };

/// Basamaklar: final ağacından ilk 8, gerisi lig sırasından. Ödül için en az
/// bir savaş gerekir (lig maçı ya da kendi oynadığı final maçı).
async function places(tx: Tx, e: Json): Promise<Row[] | null> {
  const legs = await tx`select * from public.tournament_bracket
    where event_id = ${e.id} order by round, slot, leg`;
  const out = new Map<string, string>();
  if (legs.length) {
    const last = legs.filter((l) => l.round === 3);
    if (!last.length || last.some((l) => !l.ready || !l.decided_by)) return null;
    for (const l of legs) {
      const p = l.round === 1 ? "quarterfinalist" : l.round === 2 ? "semifinalist" : "finalist";
      for (const id of [l.player_a, l.player_b]) if (id) out.set(id, p);
    }
    const f = last[0];
    const champion = f.winner ??
      (Number(f.seed_a ?? 99) <= Number(f.seed_b ?? 99) ? f.player_a : f.player_b);
    if (champion) out.set(champion, "champion");
  }
  const entries = await tx`select x.player_id from public.tournament_entries x
    left join public.profiles p on p.id = x.player_id
    where x.event_id = ${e.id} and (x.wins + x.losses > 0 or exists (
      select 1 from public.tournament_bracket b
      join public.battles t on t.id = b.battle_id
      where b.event_id = x.event_id
        and ((b.decided_by = 'canli' and x.player_id in (b.player_a, b.player_b))
          or (t.player_a = x.player_id and t.setup->'meta' ? 'final'))))
    order by x.points desc, coalesce(p.war_power, 0) desc, x.updated_at`;
  const ranked = entries.map((r) => r.player_id as string);
  // Finale çıkanlar 1-8 sayılır, gerisi 9'dan başlar.
  let rank = Math.max(out.size, legs.length ? 8 : 0);
  return ranked.map((player, i) => {
    const place = out.get(player);
    if (place) return { player, place, rank: i + 1 };
    rank += 1;
    return { player, place: rank <= 50 ? "league" : "joined", rank };
  });
}

async function sendPrizes(k: Core, tx: Tx, e: Json, now: number) {
  const list = await places(tx, e);
  if (!list) return; // final henüz sürüyor
  const [{ over }] = await tx`select ${new Date(now).toISOString()}::timestamptz
      >= ${e.ends_at}::timestamptz as over`;
  const [tree] = await tx`select 1 from public.tournament_bracket
                          where event_id = ${e.id} limit 1`;
  if (!tree && !over) return;
  const prizes = runCore(k, null, "tour_prizes", { rules: e.config ?? {} }, now);
  if (prizes.error) throw new Error(`tour_prizes ${prizes.error}`);
  for (const r of list) {
    await tx`insert into public.mail (player_id, kind, data)
      values (${r.player}, 'sistem', ${tx.json({
        source: "turnuva_odul",
        event: e.id,
        name: e.config?.name ?? null,
        place: r.place,
        rank: r.rank,
        prize: prizes.result[r.place],
      })})`;
  }
  await tx`update public.events
    set config = config || ${tx.json({ prizes_sent: new Date(now).toISOString() })}
    where id = ${e.id}`;
}

/// Alınacak ödül: posta satırı kilitlenir; başkasının, ödülsüz ya da
/// alınmış posta reddedilir.
export async function lockPrize(tx: Tx, uid: string, id: unknown): Promise<Json> {
  const [m] = await tx`select id, data from public.mail
    where id = ${Number(id) || 0} and player_id = ${uid} for update`;
  if (!m?.data?.prize) throw new RuleError("not_found");
  if (m.data.claimed) throw new RuleError("claimed");
  return m;
}

export async function closePrize(tx: Tx, m: Json, now: number) {
  await tx`update public.mail
    set data = data || ${tx.json({ claimed: new Date(now).toISOString() })},
        read_at = coalesce(read_at, now())
    where id = ${m.id}`;
}
