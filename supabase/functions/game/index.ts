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
  try {
    const out = await sql.begin(async (tx) => {
      await tx`insert into public.player_state (player_id) values (${uid})
               on conflict (player_id) do nothing`;
      const [row] = await tx`select data, rev from public.player_state
                             where player_id = ${uid} for update`;
      const res = JSON.parse(k.handle(JSON.stringify({
        state: row.data,
        action,
        args: body.args ?? {},
        now,
        seed: seed(),
      })));
      let rev = row.rev as number;
      if (!res.error) {
        rev += 1;
        await tx`update public.player_state
                 set data = ${tx.json(res.state)}, rev = ${rev}, updated_at = now()
                 where player_id = ${uid}`;
      }
      const power = res.public?.war_power ?? 0;
      await tx`update public.profiles set war_power = ${power}
               where id = ${uid} and war_power is distinct from ${power}`;
      return { ...res, rev };
    });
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
