// Uygulama etkileşimi kayıtları (Murat 28 Ara): oturumlar, gezilen ekranlar
// ve bölüm oynanışları. Uygulama toplu yollar (lib/app/analytics/play_log.dart);
// cevabı kaybolan gönderim yeniden gelir, bu yüzden her satır kimliğiyle
// güncellenir ve ekran listesinin alınmış kısmı atlanır.

import { Json, RuleError, sql } from "./shared.ts";

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const STEP = /^[a-z_\/]{1,40}:\d{1,6}!?$/;
const OUTCOMES = ["acik", "bitti", "cikti"];
const DAY = 24 * 3600;
const MAX_STEPS = 1000;
const MAX_CHAPTERS = 20;
/// Bir oturumda saklanan en çok ekran.
const MAX_PATH = 5000;

const int = (v: unknown, max: number) =>
  Math.min(max, Math.max(0, Math.trunc(Number(v) || 0)));
const text = (v: unknown, max: number) =>
  typeof v === "string" ? v.replaceAll("\u0000", "").trim().slice(0, max) : "";

export async function playLog(uid: string, a: Json): Promise<Json> {
  if (!UUID.test(a.session)) throw new RuleError("bad_args");
  const from = int(a.from, MAX_PATH);
  const steps: string[] = (Array.isArray(a.path) ? a.path : []).slice(0, MAX_STEPS)
    .map((s: unknown) => typeof s === "string" && STEP.test(s) ? s : "bilinmeyen:0");
  const age = int(a.age, 30 * DAY);
  const active = Math.min(age + 1, int(a.active, 30 * DAY));

  await sql.begin(async (tx) => {
    const [s] = await tx`insert into public.play_sessions
        (id, player_id, started_at, version, platform)
      values (${a.session}, ${uid}, now() - ${age} * interval '1 second',
              ${text(a.version, 60)}, ${text(a.platform, 20)})
      on conflict (id) do update set last_at = now()
        where play_sessions.player_id = ${uid}
      returning path_n`;
    if (!s) throw new RuleError("bad_args");
    const fresh = steps.slice(Math.max(0, s.path_n - from))
      .slice(0, MAX_PATH - s.path_n);
    await tx`update public.play_sessions set
        active_s = greatest(active_s, ${active}),
        path = concat_ws(',', nullif(path, ''), ${fresh.join(",") || null}::text),
        path_n = path_n + ${fresh.length}
      where id = ${a.session}`;

    for (const c of (Array.isArray(a.chapters) ? a.chapters : []).slice(0, MAX_CHAPTERS)) {
      if (!UUID.test(c?.id) || !text(c.chapter, 20) || !OUTCOMES.includes(c.outcome)) {
        continue;
      }
      const skipped = (Array.isArray(c.skipped) ? c.skipped : []).slice(0, 50)
        .map((n: unknown) => int(n, 999));
      await tx`insert into public.chapter_plays as p
          (id, player_id, session_id, chapter, replay, started_at, last_at,
           read_s, battle_s, skipped, scene, line, tutorial, outcome)
        values (${c.id}, ${uid}, ${a.session}, ${text(c.chapter, 20)},
                ${c.replay === true}, now() - ${int(c.age, 30 * DAY)} * interval '1 second',
                now(), ${int(c.read, 30 * DAY)}, ${int(c.battle, 30 * DAY)},
                ${`{${skipped.join(",")}}`}::smallint[], ${int(c.scene, 999)},
                ${int(c.line, 999)},
                ${c.tutorial == null ? null : int(c.tutorial, 999)}, ${c.outcome})
        on conflict (id) do update set
          last_at = now(), read_s = excluded.read_s, battle_s = excluded.battle_s,
          skipped = excluded.skipped, scene = excluded.scene, line = excluded.line,
          tutorial = excluded.tutorial, outcome = excluded.outcome
        where p.player_id = ${uid} and p.outcome = 'acik'`;
    }
  });
  return {};
}
