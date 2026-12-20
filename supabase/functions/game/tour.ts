// Turnuva ligi game işlevinde (Murat 20 Ara: bütün kurallar tek yerde).
// Katılımda takımı sunucu kurar; lig maçı sunucudaki bot savaşıdır
// (battle_start kind 'tournament'), savaş bitince puanı sunucu yazar.

import { Core, Json, RuleError, runCore, sql, Tx } from "./shared.ts";
import { lockStates } from "./shared.ts";

export const TOUR_ACTIONS = new Set(["tour_enter"]);

function cfg(e: Json, key: string, def: number): number {
  const v = Number(e?.config?.[key]);
  return Number.isFinite(v) && e?.config?.[key] != null ? v : def;
}

export async function tourAction(
  k: Core,
  uid: string,
  action: string,
  args: Record<string, unknown>,
  now: number,
): Promise<Json> {
  return await sql.begin(async (tx) => {
    if (action === "tour_enter") {
      const event = typeof args.event === "string" ? args.event : "";
      const [e] = await tx`select * from public.events where id = ${event}`;
      if (!e) throw new RuleError("not_found");
      if (now >= new Date(e.ends_at).getTime()) throw new RuleError("ended");
      const st = (await lockStates(tx, [uid])).get(uid)!;
      const out = runCore(k, st.data, "pvp_side", {
        team: args.team,
        full: true,
      }, now);
      if (out.error) throw new RuleError(out.error);
      await tx`insert into public.tournament_entries (event_id, player_id, team)
               values (${event}, ${uid}, ${tx.json(out.result.side)})
               on conflict (event_id, player_id)
               do update set team = excluded.team, updated_at = now()`;
      return {};
    }
    throw new RuleError("unknown_action");
  });
}

/// Lig maçı açılırken: bilet, rakip (puanı yakın oyuncunun kopyası), maç
/// kaydı. Yarım kalan maçlar yenilgi sayılır.
export async function tourStart(
  tx: Tx,
  uid: string,
  event: string,
  now: number,
): Promise<{ args: Record<string, unknown>; info: Json }> {
  const [e] = await tx`select * from public.events where id = ${event}`;
  if (!e) throw new RuleError("not_found");
  if (now < new Date(e.starts_at).getTime()) throw new RuleError("not_started");
  const leagueEnds = new Date(e.config?.league_ends ?? e.ends_at).getTime();
  if (now >= leagueEnds) throw new RuleError("ended");
  const [en0] = await tx`select * from public.tournament_entries
                         where event_id = ${event} and player_id = ${uid} for update`;
  if (!en0) throw new RuleError("no_entry");
  const open = await tx`select id from public.tournament_matches
    where event_id = ${event} and player_id = ${uid}
      and status = 'suruyor' and not final`;
  for (const m of open) await tourSettle(tx, m.id, false);
  const [en] = await tx`select *, (now() at time zone 'Europe/Istanbul')::date as today
                        from public.tournament_entries
                        where event_id = ${event} and player_id = ${uid}`;
  const sameDay = en.ticket_day &&
    new Date(en.ticket_day).toISOString().slice(0, 10) ===
      new Date(en.today).toISOString().slice(0, 10);
  const used = sameDay ? Number(en.tickets_used) : 0;
  const tickets = cfg(e, "tickets", 5);
  if (used >= tickets) throw new RuleError("no_ticket");

  const [opp] = await tx`select t.player_id, t.team, t.points from (
      select x.player_id, x.team, x.points from public.tournament_entries x
      where x.event_id = ${event} and x.player_id <> ${uid}
      order by (x.player_id = ${en.last_opponent ?? null}::uuid) nulls first,
               abs(x.points - ${en.points}), random()
      limit 5) t
    order by random() limit 1`;
  await tx`update public.tournament_entries
           set ticket_day = (now() at time zone 'Europe/Istanbul')::date,
               tickets_used = ${used + 1},
               last_opponent = coalesce(${opp?.player_id ?? null}::uuid, last_opponent),
               updated_at = now()
           where event_id = ${event} and player_id = ${uid}`;
  const [m] = await tx`insert into public.tournament_matches
      (event_id, player_id, opponent_id, seed)
    values (${event}, ${uid}, ${opp?.player_id ?? null},
            floor(random() * 2147483647)::bigint)
    returning id`;
  const [name] = opp
    ? await tx`select display_name from public.profiles where id = ${opp.player_id}`
    : [];
  return {
    args: {
      mySide: en.team,
      rivalSide: opp?.team ?? null,
      meta: { tour: { event, match: m.id } },
    },
    info: {
      match_id: m.id,
      opponent_id: opp?.player_id ?? null,
      opponent_name: name?.display_name ?? null,
      opponent_points: opp?.points ?? null,
      tickets_left: tickets - used - 1,
    },
  };
}

/// Lig maçının sonucu: +30 (3. galibiyetten sonra +10 seri), yenilgi -10
/// (0'ın altı yok). Puan değişimini döndürür.
export async function tourSettle(
  tx: Tx,
  matchId: string,
  won: boolean,
): Promise<number | null> {
  const [m] = await tx`select * from public.tournament_matches
                       where id = ${matchId} for update`;
  if (!m || m.status !== "suruyor") return null;
  if (m.final) {
    await tx`update public.tournament_matches
             set status = 'bitti', won = ${won}, delta = 0, ended_at = now()
             where id = ${matchId}`;
    await tx`select public.tournament_final_advance(${m.event_id})`;
    return 0;
  }
  const [e] = await tx`select * from public.events where id = ${m.event_id}`;
  const [en] = await tx`select * from public.tournament_entries
    where event_id = ${m.event_id} and player_id = ${m.player_id} for update`;
  let d: number;
  if (won) {
    const s = Number(en.streak) + 1;
    d = cfg(e, "win", 30);
    if (s >= cfg(e, "streak_from", 3)) d += cfg(e, "streak_bonus", 10);
    await tx`update public.tournament_entries
             set points = points + ${d}, wins = wins + 1, streak = ${s},
                 best_streak = greatest(best_streak, ${s}), updated_at = now()
             where event_id = ${m.event_id} and player_id = ${m.player_id}`;
  } else {
    d = -Math.min(Number(en.points), cfg(e, "loss", 10));
    await tx`update public.tournament_entries
             set points = points + ${d}, losses = losses + 1, streak = 0,
                 updated_at = now()
             where event_id = ${m.event_id} and player_id = ${m.player_id}`;
  }
  await tx`update public.tournament_matches
           set status = 'bitti', won = ${won}, delta = ${d}, ended_at = now()
           where id = ${matchId}`;
  return d;
}
