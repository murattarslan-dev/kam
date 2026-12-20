// Oyunun tek yazıcısı (Murat 20 Ara: bütün veri ve hesaplar sunucuda).
//
// POST { action, args } (Authorization: Bearer <oyuncunun oturum anahtarı>)
// → { state, result, error, now, rev }
//
// Oyuncunun player_state satırı bir Postgres işlemi içinde FOR UPDATE ile
// kilitlenir, kurallar kam_core'da (saf Dart, dart2js ile JS'e derlenmiş;
// packages/kam_core/bin/kam_core_js.dart) çalışır, sonuç aynı işlemde
// yazılır. Savaş gücü profiles.war_power'a buradan yazılır.
//
// Savaşlar (Murat 20 Ara): bot ve hikaye dahil her savaş bir battles
// satırıdır. battle_start kaydı ve (ilk sıra bottaysa) botun açılış
// hamlelerini yazar; battle_move hamleyi doğrular, botun cevabını oynatır,
// hamleleri battle_moves'a yazar ve `battle:<id>` odasından yayınlar.
// Hamleyi gönderen cihaz aynı hamleleri REST cevabında da alır.
//
// kam_core.js web sürümüyle birlikte GitHub Pages'e yayınlanır
// (.github/workflows/deploy.yml) ve buradan KAM_CORE_URL ile yüklenir.

import postgres from "npm:postgres@3.4.5";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const CORE_URL = Deno.env.get("KAM_CORE_URL") ??
  "https://murattarslan-dev.github.io/kam/server/kam_core.js";
const CORE_TTL_MS = 5 * 60 * 1000;

type Core = { handle: (input: string) => string; version: number };

let core: Core | null = null;
let coreAt = 0;
let coreTag = "";

async function loadCore(): Promise<Core> {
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

const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, {
  prepare: false,
  max: 3,
  idle_timeout: 20,
});

const auth = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_ANON_KEY")!,
);

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

const BATTLE_KINDS = ["hikaye", "hazirlik"];

type Move = { n: number; m: unknown; h: number; side: string; bot?: boolean };

/// Savaş odasına yayın (Realtime REST yayını; dinleyen her cihaz alır).
async function broadcast(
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

function seed(): number {
  return crypto.getRandomValues(new Uint32Array(1))[0];
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "method" });

  const token = (req.headers.get("Authorization") ?? "").replace(
    /^Bearer\s+/i,
    "",
  );
  const { data: userData, error: authError } = await auth.auth.getUser(token);
  if (authError || !userData?.user) return reply(401, { error: "auth" });
  const uid = userData.user.id;

  let body: { action?: string; args?: Record<string, unknown> };
  try {
    body = await req.json();
  } catch {
    return reply(400, { error: "bad_json" });
  }
  const action = typeof body.action === "string" ? body.action : "";
  if (!action) return reply(400, { error: "bad_action" });

  const k = await loadCore();
  const now = Date.now();
  const args: Record<string, unknown> = { ...(body.args ?? {}) };
  let toBroadcast: { id: string; moves: Move[]; end: Record<string, unknown> | null } | null = null;
  try {
    const out = await sql.begin(async (tx) => {
      await tx`insert into public.player_state (player_id) values (${uid})
               on conflict (player_id) do nothing`;
      const [row] = await tx`select data, rev from public.player_state
                             where player_id = ${uid} for update`;

      // Savaş hamlesi: kayıt ve günlük sunucudan (istemcininki yok sayılır).
      let battle: Record<string, unknown> | null = null;
      let logLen = 0;
      if (action === "battle_move") {
        const id = typeof args.id === "string" ? args.id : "";
        const [b] = id
          ? await tx`select id, setup from public.battles
                     where id = ${id} and player_a = ${uid}
                       and kind in ${tx(BATTLE_KINDS)} and status = 'suruyor'
                     for update`
          : [];
        if (!b) return { error: "no_battle", state: row.data, rev: row.rev };
        const log = await tx`select move from public.battle_moves
                             where battle_id = ${id} order by move_no`;
        battle = b;
        logLen = log.length;
        args.record = b.setup;
        args.log = log.map((r) => r.move);
      }

      const res = JSON.parse(k.handle(JSON.stringify({
        state: row.data,
        action,
        args,
        now,
        seed: seed(),
      })));
      let rev = row.rev as number;
      const unchanged = res.error || action === "state" ||
        action === "battle_start" ||
        (action === "battle_move" && !res.result?.rewards);
      if (!unchanged) {
        rev += 1;
        await tx`update public.player_state
                 set data = ${tx.json(res.state)}, rev = ${rev}, updated_at = now()
                 where player_id = ${uid}`;
      }
      const power = res.public?.war_power ?? 0;
      await tx`update public.profiles set war_power = ${power}
               where id = ${uid} and war_power is distinct from ${power}`;

      if (!res.error && action === "battle_start") {
        const rec = res.result.record;
        // Yarım kalan eski bot/hikaye savaşları kapanır.
        await tx`update public.battles set status = 'iptal', ended_at = now()
                 where player_a = ${uid} and kind in ${tx(BATTLE_KINDS)}
                   and status = 'suruyor'`;
        const [b] = await tx`insert into public.battles
            (kind, player_a, seed, setup, status, phase, starts_at)
          values (${rec.kind}, ${uid}, ${res.result.seed ?? 0},
                  ${tx.json(rec)}, 'suruyor', 'savas', now())
          returning id`;
        battle = b;
        res.result.id = b.id;
      }
      if (!res.error && battle) {
        const moves = (res.result.moves ?? []) as Move[];
        for (const m of moves) {
          if (m.n !== ++logLen) throw new Error("move order");
          await tx`insert into public.battle_moves
                     (battle_id, move_no, player_id, move, result)
                   values (${battle.id as string}, ${m.n}, ${uid},
                           ${tx.json(m.m as Record<string, unknown>)},
                           ${tx.json({ h: m.h, side: m.side, bot: m.bot ?? false })})`;
        }
        let end: Record<string, unknown> | null = null;
        if (res.result.over) {
          end = { winner: res.result.winner ?? null, reason: res.result.reason };
          await tx`update public.battles
                   set status = 'bitti', ended_at = now(),
                       winner = ${res.result.winner === "a" ? uid : null},
                       result = ${tx.json(end)}
                   where id = ${battle.id as string}`;
        }
        toBroadcast = { id: battle.id as string, moves, end };
      }
      return { ...res, rev };
    });
    if (toBroadcast) {
      const t = toBroadcast as { id: string; moves: Move[]; end: Record<string, unknown> | null };
      await broadcast(t.id, t.moves, t.end);
    }
    return reply(out.error ? 400 : 200, {
      state: out.state,
      result: out.result,
      error: out.error,
      public: out.public,
      now,
      rev: out.rev,
      core: out.version,
    });
  } catch (e) {
    console.error("game", action, e);
    return reply(500, { error: "server" });
  }
});
