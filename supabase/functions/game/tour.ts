// Turnuva ligi game işlevinde (Murat 20 Ara: bütün kurallar tek yerde).
// Katılımda takımı sunucu kurar; lig maçı sunucudaki bot savaşıdır
// (battle_start kind 'tournament'), savaş bitince puanı sunucu yazar.
// Şablon (Murat 20 Ara 13:19-14:22): kurallar events.config'te; ligde
// her biletle 5 rakip sunulur, puan rakibin gücüne göre, liste akçeyle
// yenilenir, reklamla günde ek bilet. Turnuva savaşı ganimet vermez.

import { Core, Json, RuleError, runCore, sql, Tx } from "./shared.ts";
import { lockStates, saveState } from "./shared.ts";
import { finalJoin, finalSync } from "./final.ts";

export const TOUR_ACTIONS = new Set([
  "tour_enter",
  "tour_final_sync",
  "tour_final_join",
  "tour_offers",
  "tour_refresh",
  "tour_ad_ticket",
]);

function cfg(e: Json, key: string, def: number): number {
  const v = Number(e?.config?.[key]);
  return Number.isFinite(v) && e?.config?.[key] != null ? v : def;
}

const TIERS = ["strong", "above", "even", "weak"] as const;
const DEFAULT_POINTS: Record<string, [number, number]> = {
  strong: [50, 5],
  above: [40, 8],
  even: [30, 10],
  weak: [15, 15],
};

/// Rakibe göre puan (galibiyet, yenilgi); kurallar events.config.points.
function pointsFor(e: Json, tier: string | null): [number, number] {
  const t = tier && TIERS.includes(tier as typeof TIERS[number])
    ? tier
    : "even";
  const v = e?.config?.points?.[t];
  if (Array.isArray(v) && v.length === 2) return [Number(v[0]), Number(v[1])];
  return DEFAULT_POINTS[t];
}

function refreshCost(e: Json, n: number): number {
  return Math.min(
    cfg(e, "refresh_max", 1000),
    cfg(e, "refresh_base", 100) * 2 ** Math.min(n, 20),
  );
}

async function eventRow(tx: Tx, event: unknown): Promise<Json> {
  const id = typeof event === "string" ? event : "";
  const [e] = await tx`select * from public.events where id = ${id}`;
  if (!e) throw new RuleError("not_found");
  return e;
}

function leagueOpen(e: Json, now: number) {
  if (now < new Date(e.starts_at).getTime()) {
    throw new RuleError("not_started");
  }
  const leagueEnds = new Date(e.config?.league_ends ?? e.ends_at).getTime();
  if (now >= leagueEnds) throw new RuleError("ended");
}

/// Türkiye günü değiştiyse günlük sayaçlar (bilet, yenileme, reklam
/// bileti, rakip listesi) sıfırlanır; kaydı kilitleyip döndürür.
async function lockEntry(tx: Tx, event: string, uid: string): Promise<Json> {
  await tx`update public.tournament_entries
    set tickets_used = 0, refreshes = 0, ad_tickets = 0, offers = null,
        ticket_day = (now() at time zone 'Europe/Istanbul')::date
    where event_id = ${event} and player_id = ${uid}
      and ticket_day is distinct from (now() at time zone 'Europe/Istanbul')::date`;
  const [en] = await tx`select * from public.tournament_entries
    where event_id = ${event} and player_id = ${uid} for update`;
  if (!en) throw new RuleError("no_entry");
  return en;
}

/// Yeni 5 rakip (kam_core pickOffers): puan, eşitlikte savaş gücü.
async function newOffers(
  k: Core,
  tx: Tx,
  e: Json,
  en: Json,
  uid: string,
  now: number,
): Promise<Json[]> {
  const rows = await tx`select x.player_id, x.points,
      coalesce(p.war_power, 0) as power
    from public.tournament_entries x
    left join public.profiles p on p.id = x.player_id
    where x.event_id = ${e.id} and x.team is not null`;
  const mine = rows.find((r) => r.player_id === uid);
  const out = runCore(k, null, "tour_offers", {
    me: uid,
    points: Number(en.points),
    power: Number(mine?.power ?? 0),
    others: rows
      .filter((r) => r.player_id !== uid)
      .map((r) => ({
        id: r.player_id,
        points: Number(r.points),
        power: Number(r.power),
      })),
  }, now);
  if (out.error) throw new RuleError(out.error);
  return out.result.offers as Json[];
}

/// İstemciye gösterilecek liste: ad, puan, güç ve olası puan değişimi.
async function offersView(tx: Tx, e: Json, en: Json): Promise<Json> {
  const offers = (en.offers ?? []) as Json[];
  const ids = offers.map((o) => o.id as string);
  const rows = ids.length
    ? await tx`select x.player_id, x.points, p.display_name,
          coalesce(p.war_power, 0) as power
        from public.tournament_entries x
        left join public.profiles p on p.id = x.player_id
        where x.event_id = ${e.id} and x.player_id in ${tx(ids)}`
    : [];
  const by = new Map(rows.map((r) => [r.player_id as string, r]));
  const tickets = cfg(e, "tickets", 5) + Number(en.ad_tickets);
  return {
    offers: offers.map((o) => {
      const r = by.get(o.id);
      const [win, loss] = pointsFor(e, o.tier);
      return {
        id: o.id,
        tier: o.tier,
        name: r?.display_name ?? "?",
        points: Number(r?.points ?? 0),
        power: Number(r?.power ?? 0),
        win,
        loss: Math.min(loss, Number(en.points)),
      };
    }),
    tickets_left: Math.max(0, tickets - Number(en.tickets_used)),
    ad_left: Math.max(0, cfg(e, "ad_tickets", 1) - Number(en.ad_tickets)),
    refresh_cost: refreshCost(e, Number(en.refreshes)),
  };
}

export async function tourAction(
  k: Core,
  uid: string,
  action: string,
  args: Record<string, unknown>,
  now: number,
): Promise<Json> {
  return await sql.begin(async (tx) => {
    const e = await eventRow(tx, args.event);
    if (action === "tour_enter") {
      // Katılım ya da takım değişikliği (takım her zaman serbest): kural
      // ve kısıtları kam_core denetler; giriş ücreti ilk katılımda.
      if (now >= new Date(e.ends_at).getTime()) throw new RuleError("ended");
      const [old] = await tx`select fee_paid from public.tournament_entries
        where event_id = ${e.id} and player_id = ${uid} for update`;
      const first = !old?.fee_paid;
      const st = (await lockStates(tx, [uid])).get(uid)!;
      const out = runCore(k, st.data, "tour_side", {
        team: args.team,
        rules: e.config ?? {},
        first,
      }, now);
      if (out.error) throw new RuleError(out.error);
      // İlk katılımda giriş ücreti düşülmüş olabilir: veri yazılır.
      if (first && Number(e.config?.entry?.fee_akce ?? 0) > 0) {
        await saveState(tx, uid, out, st, action);
      }
      await tx`insert into public.tournament_entries
                 (event_id, player_id, team, team_ids, fee_paid)
               values (${e.id}, ${uid}, ${tx.json(out.result.side)},
                       ${tx.json(args.team as Json)}, true)
               on conflict (event_id, player_id)
               do update set team = excluded.team, team_ids = excluded.team_ids,
                             fee_paid = true, updated_at = now()`;
      return {};
    }
    if (action === "tour_final_sync") {
      // FİNAL sekmesi açılınca: ağaç kurulur/ilerler, istemci tabloyu okur.
      await finalSync(k, tx, e, now);
      return {};
    }
    if (action === "tour_final_join") {
      return await finalJoin(k, tx, e, uid, now, args.ring === true);
    }
    leagueOpen(e, now);
    let en = await lockEntry(tx, e.id, uid);
    if (action === "tour_offers") {
      if (!Array.isArray(en.offers) || en.offers.length === 0) {
        const offers = await newOffers(k, tx, e, en, uid, now);
        [en] = await tx`update public.tournament_entries
          set offers = ${tx.json(offers)}
          where event_id = ${e.id} and player_id = ${uid} returning *`;
      }
      return await offersView(tx, e, en);
    }
    if (action === "tour_refresh") {
      const st = (await lockStates(tx, [uid])).get(uid)!;
      const out = runCore(k, st.data, "tour_refresh", {
        n: Number(en.refreshes),
        rules: e.config ?? {},
      }, now);
      if (out.error) throw new RuleError(out.error);
      await saveState(tx, uid, out, st, action);
      const offers = await newOffers(k, tx, e, en, uid, now);
      [en] = await tx`update public.tournament_entries
        set offers = ${tx.json(offers)}, refreshes = refreshes + 1
        where event_id = ${e.id} and player_id = ${uid} returning *`;
      return await offersView(tx, e, en);
    }
    if (action === "tour_ad_ticket") {
      // Ödüllü reklamla ek bilet (günde kurallardaki kadar).
      if (Number(en.ad_tickets) >= cfg(e, "ad_tickets", 1)) {
        throw new RuleError("no_ad_ticket");
      }
      [en] = await tx`update public.tournament_entries
        set ad_tickets = ad_tickets + 1
        where event_id = ${e.id} and player_id = ${uid} returning *`;
      return await offersView(tx, e, en);
    }
    throw new RuleError("unknown_action");
  });
}

/// Lig maçı açılırken: bilet, seçilen rakip (o günkü listeden), maç
/// kaydı. Yarım kalan maçlar yenilgi sayılır. Rakip listesi boşsa
/// (başka katılımcı yok) oyuncu kendi yansımasıyla (Ayna Bekçisi) savaşır.
export async function tourStart(
  tx: Tx,
  uid: string,
  event: string,
  opponent: unknown,
  now: number,
): Promise<{ args: Record<string, unknown>; info: Json }> {
  const e = await eventRow(tx, event);
  leagueOpen(e, now);
  const open = await tx`select id from public.tournament_matches
    where event_id = ${e.id} and player_id = ${uid}
      and status = 'suruyor' and not final`;
  for (const m of open) await tourSettle(tx, m.id, false);
  const en = await lockEntry(tx, e.id, uid);
  const used = Number(en.tickets_used);
  const tickets = cfg(e, "tickets", 5) + Number(en.ad_tickets);
  if (used >= tickets) throw new RuleError("no_ticket");

  const offers = (Array.isArray(en.offers) ? en.offers : []) as Json[];
  const pick = offers.find((o) => o.id === opponent);
  if (offers.length > 0 && !pick) throw new RuleError("bad_opponent");
  const [opp] = pick
    ? await tx`select player_id, team, points from public.tournament_entries
               where event_id = ${e.id} and player_id = ${pick.id}`
    : [];
  if (pick && !opp?.team) throw new RuleError("bad_opponent");
  const tier = pick?.tier ?? "even";
  // Bilet harcanır, liste bir sonraki bilet için yenilenecek.
  await tx`update public.tournament_entries
           set tickets_used = ${used + 1}, offers = null,
               last_opponent = coalesce(${opp?.player_id ?? null}::uuid, last_opponent),
               updated_at = now()
           where event_id = ${e.id} and player_id = ${uid}`;
  const [m] = await tx`insert into public.tournament_matches
      (event_id, player_id, opponent_id, seed, tier)
    values (${e.id}, ${uid}, ${opp?.player_id ?? null},
            floor(random() * 2147483647)::bigint, ${tier})
    returning id`;
  const [name] = opp
    ? await tx`select display_name from public.profiles where id = ${opp.player_id}`
    : [];
  const health = e.config?.health === "remaining" ? "remaining" : "full";
  return {
    args: {
      mySide: en.team,
      team: Array.isArray(en.team_ids) ? en.team_ids : undefined,
      rules: e.config ?? {},
      rivalSide: opp?.team ?? null,
      meta: { tour: { event: e.id, match: m.id, health } },
    },
    info: {
      match_id: m.id,
      opponent_id: opp?.player_id ?? null,
      opponent_name: name?.display_name ?? null,
      opponent_points: opp?.points ?? null,
      tier,
      tickets_left: tickets - used - 1,
    },
  };
}

/// Lig maçının sonucu: puan rakibin gücüne göre. Puan değişimini döndürür.
export async function tourSettle(
  tx: Tx,
  matchId: string,
  won: boolean,
): Promise<number | null> {
  const [m] = await tx`select * from public.tournament_matches
                       where id = ${matchId} for update`;
  if (!m || m.status !== "suruyor") return null;
  if (m.final) {
    // Eski final kopya maçı (artık açılmıyor).
    await tx`update public.tournament_matches
             set status = 'bitti', won = ${won}, delta = 0, ended_at = now()
             where id = ${matchId}`;
    return 0;
  }
  const [e] = await tx`select * from public.events where id = ${m.event_id}`;
  const [en] = await tx`select * from public.tournament_entries
    where event_id = ${m.event_id} and player_id = ${m.player_id} for update`;
  // Puan rakibin gücüne göre (Murat 20 Ara 14:06); yenilgide 0'ın altı yok.
  const [win, loss] = pointsFor(e, m.tier ?? null);
  let d: number;
  if (won) {
    const s = Number(en.streak) + 1;
    d = win;
    await tx`update public.tournament_entries
             set points = points + ${d}, wins = wins + 1, streak = ${s},
                 best_streak = greatest(best_streak, ${s}), updated_at = now()
             where event_id = ${m.event_id} and player_id = ${m.player_id}`;
  } else {
    d = -Math.min(Number(en.points), loss);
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
