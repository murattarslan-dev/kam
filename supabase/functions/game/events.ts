// Ortak boss etkinliği (Erlik'in Kapısı). Kurallar kam_core
// boss_event.dart'ta; burada yalnız ortak toplam (event_entries), sıralama
// ve bitiş ödülleri var.

import { Core, Json, runCore, sql, Tx } from "./shared.ts";

type Gate = {
  event: string;
  ended: boolean;
  gate: number;
  prizes: Json[];
  total: number;
  players: number;
};

function rules(k: Core, total: number, players: number, now: number): Json {
  const out = runCore(k, null, "event_gate", { total, players }, now);
  if (out.error) throw new Error(`event_gate ${out.error}`);
  return out.result;
}

/// Kapının durumu: bugüne dek ulaşılan en yüksek pay (binde).
export async function eventGate(tx: Tx, k: Core, now: number): Promise<Gate> {
  const { event } = rules(k, 0, 0, now);
  const [r] = await tx`select coalesce(sum(points), 0)::int as total,
      count(*)::int as players, coalesce(max(gate), 0)::int as best
    from public.event_entries where event_id = ${event}`;
  const g = rules(k, r.total, r.players, now);
  return {
    ...g,
    gate: Math.max(g.gate, r.best),
    total: r.total,
    players: r.players,
  };
}

/// Oyuncunun puanı değiştiyse ortak tabloya yazar.
export async function syncEvent(
  tx: Tx,
  k: Core,
  uid: string,
  before: Json,
  after: Json,
  now: number,
) {
  const e = after?.event;
  if (!e?.id || !(e.points > 0)) return;
  if (before?.event?.id === e.id && before.event.points === e.points) return;
  await tx`insert into public.event_entries (event_id, player_id, points)
    values (${e.id}, ${uid}, ${e.points})
    on conflict (event_id, player_id)
    do update set points = excluded.points, updated_at = now()`;
  const g = await eventGate(tx, k, now);
  await tx`update public.event_entries set gate = greatest(gate, ${g.gate})
    where event_id = ${e.id} and player_id = ${uid}`;
}

/// Etkinlik ekranı: kapı, katılan sayısı, ilk 50 ve oyuncunun sırası.
export async function eventBoard(k: Core, uid: string, now: number): Promise<Json> {
  return await sql.begin(async (tx) => {
    const g = await eventGate(tx, k, now);
    const top = await tx`select * from (
        select e.player_id as id, p.display_name as name, e.points,
          rank() over (order by e.points desc, e.updated_at)::int as rank
        from public.event_entries e
        join public.profiles p on p.id = e.player_id
        where e.event_id = ${g.event}) t
      where rank <= 50 or id = ${uid} order by rank`;
    return {
      gate: g.gate,
      players: g.players,
      top: top.filter((r) => r.rank <= 50),
      me: top.find((r) => r.id === uid) ?? null,
    };
  });
}

const TICK_MS = 60_000;
let tickAt = 0;

/// Etkinlik bitince dereceye girenlere ödül postası (bir kez).
export async function eventTick(k: Core, now: number) {
  if (now - tickAt < TICK_MS) return;
  tickAt = now;
  try {
    const { event, ended, prizes } = rules(k, 0, 0, now);
    if (!ended) return;
    await sql.begin(async (tx) => {
      // İki istek birden dağıtmasın.
      const [lock] = await tx`select
        pg_try_advisory_xact_lock(hashtext(${`event:${event}`})) as ok`;
      if (!lock.ok) return;
      const rows = await tx`select player_id, prized, points from public.event_entries
        where event_id = ${event} order by points desc, updated_at
        limit ${prizes.length}`;
      for (const [i, r] of rows.entries()) {
        if (r.prized) continue;
        const points = Number(r.points).toLocaleString("tr-TR");
        await tx`insert into public.mail (player_id, kind, data)
          values (${r.player_id}, 'sistem', ${tx.json({
            source: "boss_odul",
            event,
            name: "",
            rank: i + 1,
            note: {
              title: { tr: "Erlik'in Kapısı", en: "Erlik's Gate" },
              body: {
                tr: `Kapı kapandı. ${points} hasar puanıyla ${i + 1}. oldun.`,
                en: `The gate has closed. You placed #${i + 1} with ${points} damage points.`,
              },
            },
            prize: prizes[i],
          })})`;
        await tx`update public.event_entries set prized = true
          where event_id = ${event} and player_id = ${r.player_id}`;
      }
    });
  } catch (e) {
    console.error("etkinlik ödülü", e);
  }
}
