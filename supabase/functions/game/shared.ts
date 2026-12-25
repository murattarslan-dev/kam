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
  await tx`update public.profiles set war_power = ${power}, prologue_done = ${done}
           where id = ${id} and (war_power is distinct from ${power}
             or prologue_done is distinct from ${done})`;
}

export function seed(): number {
  return crypto.getRandomValues(new Uint32Array(1))[0];
}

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
export async function saveState(
  tx: Tx,
  id: string,
  out: CoreOut,
  rev: number,
): Promise<number> {
  await tx`update public.player_state
           set data = ${tx.json(out.state)}, rev = ${rev + 1}, updated_at = now()
           where player_id = ${id}`;
  await syncProfile(tx, id, out.state, out.public?.war_power ?? 0);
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
