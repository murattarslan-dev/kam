// game işlevinin ortak parçaları: kural çekirdeği, veritabanı, yayın.

import postgres from "npm:postgres@3.4.5";

const CORE_URL = Deno.env.get("KAM_CORE_URL") ??
  "https://murattarslan-dev.github.io/kam/server/kam_core.js";
const CORE_TTL_MS = 5 * 60 * 1000;

export type Core = { handle: (input: string) => string; version: number };

let core: Core | null = null;
let coreAt = 0;
let coreTag = "";

export async function loadCore(): Promise<Core> {
  if (core && Date.now() - coreAt < CORE_TTL_MS) return core;
  try {
    const res = await fetch(CORE_URL, {
      headers: coreTag ? { "If-None-Match": coreTag } : {},
    });
    if (res.status === 304 && core) {
      coreAt = Date.now();
      return core;
    }
    if (!res.ok) throw new Error(`kam_core ${res.status}`);
    const code = await res.text();
    const g = globalThis as Record<string, unknown>;
    g.self ??= globalThis;
    (0, eval)(code);
    core = g.kamCore as Core;
    coreAt = Date.now();
    coreTag = res.headers.get("etag") ?? "";
  } catch (e) {
    // Yeni sürüm alınamazsa eldeki çekirdekle devam edilir.
    if (!core) throw e;
    console.error("kam_core yenilenemedi", e);
    coreAt = Date.now();
  }
  return core!;
}

// deno-lint-ignore no-explicit-any
export type Json = any;

export type CoreOut = {
  state: Json;
  result: Json;
  error?: string | null;
  public?: Json;
  version?: number;
};

/// Kural çekirdeğini bir oyuncunun verisiyle çalıştırır.
export function runCore(
  k: Core,
  state: Json,
  action: string,
  args: Record<string, unknown>,
  now: number,
): CoreOut {
  return JSON.parse(k.handle(JSON.stringify({
    state,
    action,
    args,
    now,
    seed: seed(),
  })));
}

export const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, {
  prepare: false,
  max: 3,
  idle_timeout: 20,
});

export type Tx = postgres.TransactionSql;

/// kam_core story.dart prologueChapters ile aynı.
export const PROLOGUE_CHAPTERS = 4;

/// Savaş gücünü ve Önsöz'ün bitip bitmediğini herkesin okuduğu profile işler.
export async function syncProfile(tx: Tx, id: string, state: Json, power: number) {
  const done = Number(state?.story?.done ?? 0) >= PROLOGUE_CHAPTERS;
  const frame = state?.look?.frame ?? null, title = state?.look?.title ?? null;
  await tx`update public.profiles set war_power = ${power}, prologue_done = ${done},
             frame = ${frame}, title = ${title}
           where id = ${id} and (war_power is distinct from ${power}
             or prologue_done is distinct from ${done}
             or frame is distinct from ${frame}
             or title is distinct from ${title})`;
}

export function seed(): number {
  return crypto.getRandomValues(new Uint32Array(1))[0];
}

/// Cevabı bekletmeyen iş (bildirim, kayıt); hatası oyunu etkilemez.
export function later(work: Promise<unknown>) {
  const safe = work.catch((e) => console.error("later", e));
  // deno-lint-ignore no-explicit-any
  (globalThis as any).EdgeRuntime?.waitUntil?.(safe);
}

const COINS = ["akce", "crystals", "ore", "shards"] as const;

/// Oyuncunun kazandığı ve harcadığı; [source] eylemin adı. Gün başına bir
/// satırda toplanır (daily_economy, Murat 28 Ara). Birini verip ötekini
/// alan takas iki yana da yazılır.
export async function logEconomy(
  id: string,
  source: string,
  before: Json,
  after: Json,
) {
  const d = economyDiff(before, after);
  if (!d.some((n) => n > 0)) return;
  await sql`insert into public.daily_economy as e
      (player_id, day, source, times, akce_in, akce_out, crystals_in,
       crystals_out, ore_in, ore_out, shards_in, shards_out)
    values (${id}, (now() at time zone 'utc')::date, ${source}, 1, ${d[0]},
            ${d[1]}, ${d[2]}, ${d[3]}, ${d[4]}, ${d[5]}, ${d[6]}, ${d[7]})
    on conflict (player_id, day, source) do update set
      times = e.times + 1,
      akce_in = e.akce_in + excluded.akce_in,
      akce_out = e.akce_out + excluded.akce_out,
      crystals_in = e.crystals_in + excluded.crystals_in,
      crystals_out = e.crystals_out + excluded.crystals_out,
      ore_in = e.ore_in + excluded.ore_in,
      ore_out = e.ore_out + excluded.ore_out,
      shards_in = e.shards_in + excluded.shards_in,
      shards_out = e.shards_out + excluded.shards_out`;
}

/// [akçe giren, çıkan, kristal giren, çıkan, maden..., parça...].
function economyDiff(before: Json, after: Json): number[] {
  const out: number[] = [];
  for (const coin of COINS) {
    const a = amounts(before?.[coin]), b = amounts(after?.[coin]);
    let gain = 0, loss = 0;
    for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) {
      const n = Math.round((Number(b[k]) || 0) - (Number(a[k]) || 0));
      if (n > 0) gain += n;
      else loss -= n;
    }
    out.push(gain, loss);
  }
  return out;
}

/// Akçe ve kristal tek sayı, maden ve parça türüne göre sayılardır.
const amounts = (v: Json): Json =>
  typeof v === "object" && v !== null ? v : { "": v };

/// Kurala takılan istek: işlem geri alınır, istemciye kod döner.
export class RuleError extends Error {
  constructor(public code: string) {
    super(code);
  }
}

export type Move = {
  n: number;
  m: unknown;
  h: number;
  side: string;
  bot?: boolean;
};

/// Oyuncuların player_state satırlarını kimlik sırasıyla kilitler (iki
/// oyunculu işlerde kilitlenme olmasın).
export async function lockStates(
  tx: Tx,
  ids: string[],
): Promise<Map<string, { data: Json; rev: number }>> {
  const sorted = [...new Set(ids)].sort();
  for (const id of sorted) {
    await tx`insert into public.player_state (player_id) values (${id})
             on conflict (player_id) do nothing`;
  }
  const rows = await tx`select player_id, data, rev from public.player_state
                        where player_id in ${tx(sorted)}
                        order by player_id for update`;
  return new Map(rows.map((r) => [r.player_id as string, {
    data: r.data,
    rev: r.rev as number,
  }]));
}

/// Yeni veriyi yazar ve savaş gücünü profile işler; yeni sürümü döndürür.
/// [st] lockStates'ten gelen eski veri, [source] ekonomi kaydındaki adı.
export async function saveState(
  tx: Tx,
  id: string,
  out: CoreOut,
  st: { data: Json; rev: number },
  source: string,
): Promise<number> {
  const rev = st.rev;
  await tx`update public.player_state
           set data = ${tx.json(out.state)}, rev = ${rev + 1}, updated_at = now()
           where player_id = ${id}`;
  await syncProfile(tx, id, out.state, out.public?.war_power ?? 0);
  later(logEconomy(id, source, st.data, out.state));
  return rev + 1;
}

/// Hamleleri battle_moves'a yazar.
export async function writeMoves(
  tx: Tx,
  battleId: string,
  playerId: string,
  moves: Move[],
  after: number,
) {
  let n = after;
  for (const m of moves) {
    if (m.n !== ++n) throw new Error("move order");
    await tx`insert into public.battle_moves
               (battle_id, move_no, player_id, move, result)
             values (${battleId}, ${m.n}, ${playerId},
                     ${tx.json(m.m as Json)},
                     ${tx.json({ h: m.h, side: m.side, bot: m.bot ?? false })})`;
  }
}

/// Savaş odasına yayın (Realtime REST yayını; dinleyen her cihaz alır).
export async function broadcast(
  battleId: string,
  moves: Move[],
  end: Record<string, unknown> | null,
) {
  const messages: unknown[] = moves.map((m) => ({
    topic: `battle:${battleId}`,
    event: "move",
    payload: m,
    private: false,
  }));
  if (end) {
    messages.push({
      topic: `battle:${battleId}`,
      event: "end",
      payload: end,
      private: false,
    });
  }
  if (!messages.length) return;
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  try {
    const res = await fetch(
      `${Deno.env.get("SUPABASE_URL")}/realtime/v1/api/broadcast`,
      {
        method: "POST",
        headers: {
          apikey: key,
          Authorization: `Bearer ${key}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ messages }),
      },
    );
    if (!res.ok) console.error("broadcast", res.status, await res.text());
  } catch (e) {
    console.error("broadcast", e);
  }
}
