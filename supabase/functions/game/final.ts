// Turnuva finali game işlevinde (Murat 20 Ara: bütün kurallar tek yerde).
// Lig bitince ilk 8 rövanşlı elemeye çıkar (8 ya da daha az katılımcıda
// lig oynanmamış olsa da herkes; eksik yerde üst sıradaki bay geçer):
// 1-8, 4-5, 2-7, 3-6. Çeyrek ve yarı final iki maç (ayak), büyük final tek.
// Her maçın açılışı config.legs["tur-ayak"]'ta, penceresi window_min dk.
//   * İki finalist gelirse canlı PvP (battles kind 'turnuva'; hamleler
//     pvp_move ile, bitince ağaç ilerler). Ganimet ve Şan yok.
//   * Rakip copy_after_min dk içinde gelmezse gelen oyuncu, rakibin turnuva
//     takımıyla oynayan bota karşı sunucu savaşı oynar (kind 'hazirlik',
//     meta.final).
//   * İkisi de gelmezse bot-bot: sunucu baştan sona oynatır, hamleleri
//     izleyiciler için yazar.
//   * Pencere kapandıktan 30 dk sonra hâlâ karar yoksa maç berabere.
// Turu daha çok maç kazanan geçer; eşitlikte ligi üstte bitiren.

import {
  Core,
  Json,
  lockStates,
  RuleError,
  runCore,
  Tx,
  writeMoves,
} from "./shared.ts";
import { remindLeg } from "./push.ts";

const PAIRS = [1, 8, 4, 5, 2, 7, 3, 6];

function cfgNum(e: Json, key: string, def: number): number {
  const v = Number(e?.config?.[key]);
  return Number.isFinite(v) && e?.config?.[key] != null ? v : def;
}

export function legOpens(e: Json, round: number, leg: number): number | null {
  const v = e?.config?.legs?.[`${round}-${leg}`];
  return v ? new Date(v).getTime() : null;
}

export function legCloses(e: Json, round: number, leg: number): number | null {
  const o = legOpens(e, round, leg);
  return o == null ? null : o + cfgNum(e, "window_min", 60) * 60_000;
}

function copyAt(e: Json, round: number, leg: number): number {
  return (legOpens(e, round, leg) ?? 0) + cfgNum(e, "copy_after_min", 10) * 60_000;
}

function hasFinal(e: Json): boolean {
  return !!e?.config?.legs && !!e?.config?.league_ends;
}

const TR_DAYS = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"];

/// Türkiye saatiyle "Cmt 2.01 10:00".
function trTime(ms: number | null): string {
  if (ms == null) return "—";
  const t = new Date(ms + 3 * 3600_000);
  const two = (n: number) => String(n).padStart(2, "0");
  return `${TR_DAYS[t.getUTCDay()]} ${t.getUTCDate()}.${two(t.getUTCMonth() + 1)} ` +
    `${two(t.getUTCHours())}:${two(t.getUTCMinutes())}`;
}

/// Ağacı kurar (lig bittiyse, bir kez) ve finalistlere posta yollar.
async function build(tx: Tx, e: Json, now: number) {
  if (!hasFinal(e)) return;
  if (now < new Date(e.config.league_ends).getTime()) return;
  const [built] = await tx`select 1 from public.tournament_bracket
                           where event_id = ${e.id} limit 1`;
  if (built) return;
  await tx`select id from public.events where id = ${e.id} for update`;
  const [again] = await tx`select 1 from public.tournament_bracket
                           where event_id = ${e.id} limit 1`;
  if (again) return;
  const [{ n }] = await tx`select count(*)::int as n from public.tournament_entries
                           where event_id = ${e.id} and team is not null`;
  // 8'den fazla katılımcı varsa ligi oynamış ilk 8; yoksa herkes.
  const rows = await tx`select x.player_id from public.tournament_entries x
      left join public.profiles p on p.id = x.player_id
      where x.event_id = ${e.id} and x.team is not null
        and (${n <= 8} or x.wins + x.losses > 0)
      order by x.points desc, coalesce(p.war_power, 0) desc, x.updated_at
      limit 8`;
  const ids = rows.map((r) => r.player_id as string);
  for (let i = 0; i < 4; i++) {
    const sa = PAIRS[i * 2], sb = PAIRS[i * 2 + 1];
    const a = ids[sa - 1] ?? null, b = ids[sb - 1] ?? null;
    for (const leg of [1, 2]) {
      await tx`insert into public.tournament_bracket
          (event_id, round, slot, leg, ready, player_a, player_b, seed_a, seed_b)
        values (${e.id}, 1, ${i + 1}, ${leg}, true, ${a}, ${b},
                ${a ? sa : null}, ${b ? sb : null})`;
      await remindLeg(tx, e, 1, leg, legOpens(e, 1, leg), [a, b], now);
    }
  }
  await tx`insert into public.tournament_bracket (event_id, round, slot, leg) values
    (${e.id}, 2, 1, 1), (${e.id}, 2, 1, 2), (${e.id}, 2, 2, 1), (${e.id}, 2, 2, 2),
    (${e.id}, 3, 1, 1)`;
  const name = e.config?.name?.tr ?? "Turnuva";
  for (let i = 0; i < ids.length; i++) {
    const slot = PAIRS.indexOf(i + 1);
    const rival = ids[PAIRS[slot % 2 === 0 ? slot + 1 : slot - 1] - 1];
    await mail(tx, ids[i], `${name}: çeyrek finaldesin!`,
      `Ligi ${i + 1}. bitirdin. Çeyrek final ${trTime(legOpens(e, 1, 1))} ve ` +
        `${trTime(legOpens(e, 1, 2))} saatlerinde iki maç` +
        (rival ? "." : "; rakibin yok, bay geçiyorsun.") +
        ` Her maçın ${cfgNum(e, "window_min", 60)} dakikalık penceresi var; ` +
        `${cfgNum(e, "copy_after_min", 10)} dakika içinde gelmeyenin yerine bot oynar.`);
  }
}

async function mail(tx: Tx, player: string, title: string, body: string) {
  try {
    await tx.savepoint(async (sp) => {
      await sp`insert into public.mail (player_id, kind, data)
               values (${player}, 'sistem',
                       ${sp.json({ title, body, source: "turnuva" })})`;
    });
  } catch (e) {
    console.error("turnuva posta", e);
  }
}

type Tie = { done: boolean; winner: string | null; seed: number | null };

async function tie(tx: Tx, event: string, round: number, slot: number): Promise<Tie> {
  const legs = await tx`select * from public.tournament_bracket
    where event_id = ${event} and round = ${round} and slot = ${slot}
    order by leg`;
  if (!legs.length || legs.some((l) => !l.ready || !l.decided_by)) {
    return { done: false, winner: null, seed: null };
  }
  const f = legs[0];
  const a = f.player_a as string | null, b = f.player_b as string | null;
  if (!a || !b) {
    return { done: true, winner: a ?? b, seed: a ? f.seed_a : f.seed_b };
  }
  const wa = legs.filter((l) => l.winner === a).length;
  const wb = legs.filter((l) => l.winner === b).length;
  if (wa > wb || (wa === wb && Number(f.seed_a) <= Number(f.seed_b))) {
    return { done: true, winner: a, seed: f.seed_a };
  }
  return { done: true, winner: b, seed: f.seed_b };
}

async function teamOf(tx: Tx, event: string, player: string): Promise<Json> {
  const [t] = await tx`select team from public.tournament_entries
                       where event_id = ${event} and player_id = ${player}`;
  return t?.team ?? null;
}

/// Kimse gelmedi: bot-bot savaşı sunucuda oynatılır, hamleler yazılır.
async function botBot(k: Core, tx: Tx, e: Json, m: Json, now: number) {
  const seed = Math.floor(Math.random() * 2147483647);
  const setup = {
    v: 1,
    mode: "friendly",
    event: e.id,
    round: m.round,
    slot: m.slot,
    leg: m.leg,
    bot: "ab",
    seed,
    first: Math.random() < 0.5 ? "a" : "b",
    a: await teamOf(tx, e.id, m.player_a),
    b: await teamOf(tx, e.id, m.player_b),
  };
  if (!setup.a || !setup.b) return null;
  const out = runCore(k, null, "battle_auto", { setup }, now);
  if (out.error) {
    console.error("bot-bot", out.error);
    return null;
  }
  const winner = out.result.winner ?? null;
  const [bt] = await tx`insert into public.battles
      (kind, player_a, player_b, seed, setup, status, phase, starts_at, ended_at,
       winner, result)
    values ('turnuva', ${m.player_a}, ${m.player_b}, ${seed}, ${tx.json(setup)},
            'bitti', 'savas', now(), now(),
            ${winner === "a" ? m.player_a : winner === "b" ? m.player_b : null},
            ${tx.json({ winner, reason: out.result.reason, bot: "ab" })})
    returning id`;
  // Hamle günlüğü yalnız 'savas' evresindeki savaşa yazılabilir
  // (check_move_no); evre sonra kapanır (status değişmez, tetik çalışmaz).
  await writeMoves(tx, bt.id, m.player_a, out.result.moves, 0);
  await tx`update public.battles set phase = null where id = ${bt.id}`;
  await tx`update public.tournament_bracket set battle_id = ${bt.id}
           where event_id = ${e.id} and round = ${m.round}
             and slot = ${m.slot} and leg = ${m.leg}`;
  return { id: bt.id as string, winner };
}

/// Kararları işler, geçenleri üst tura taşır, kimsenin gelmediği maçları
/// bot-bot oynatır. Tekrar çağrılabilir.
export async function advance(k: Core, tx: Tx, eventId: string, now: number) {
  const [e] = await tx`select * from public.events where id = ${eventId}`;
  if (!e || !hasFinal(e)) return;
  for (const r of [1, 2, 3]) {
    if (r > 1) {
      const slots = await tx`select distinct slot from public.tournament_bracket
        where event_id = ${e.id} and round = ${r} and not ready`;
      for (const { slot } of slots) {
        const t1 = await tie(tx, e.id, r - 1, slot * 2 - 1);
        const t2 = await tie(tx, e.id, r - 1, slot * 2);
        if (!t1.done || !t2.done) continue;
        await tx`update public.tournament_bracket
          set ready = true, player_a = ${t1.winner}, seed_a = ${t1.seed},
              player_b = ${t2.winner}, seed_b = ${t2.seed}
          where event_id = ${e.id} and round = ${r} and slot = ${slot}`;
        for (const leg of r === 2 ? [1, 2] : [1]) {
          await remindLeg(tx, e, r, leg, legOpens(e, r, leg), [t1.winner, t2.winner], now);
        }
        const name = e.config?.name?.tr ?? "Turnuva";
        const round = r === 2 ? "Yarı final" : "Büyük final";
        for (const p of [t1.winner, t2.winner]) {
          if (!p) continue;
          await mail(tx, p, `${name}: ${round.toLowerCase()}desin!`,
            `${round} ${trTime(legOpens(e, r, 1))}` +
              (r === 2 ? ` ve ${trTime(legOpens(e, r, 2))} saatlerinde iki maç.` : " saatinde.") +
              ` ${cfgNum(e, "copy_after_min", 10)} dakika içinde gelmeyenin yerine bot oynar.`);
        }
      }
    }
    const legs = await tx`select * from public.tournament_bracket
      where event_id = ${e.id} and round = ${r} and ready and decided_by is null
      order by slot, leg for update`;
    for (const m of legs) {
      let w: string | null = null;
      let how: string | null = null;
      let bt: Json = null;
      if (!m.player_a || !m.player_b) {
        w = m.player_a ?? m.player_b;
        how = "bay";
      } else {
        if (m.battle_id) {
          [bt] = await tx`select * from public.battles where id = ${m.battle_id}`;
          if (bt?.status === "bitti" && bt.setup?.meta?.final) {
            // Bota karşı oynandı: battles.winner yalnız insan kazanınca dolu.
            w = bt.winner ??
              (bt.player_a === m.player_a ? m.player_b : m.player_a);
            how = "kopya";
          } else if (bt?.status === "bitti" && bt.winner) {
            w = bt.winner;
            how = bt.setup?.bot ? "kopya" : "canli";
          } else if (bt?.status === "bitti") {
            how = "berabere";
          }
        }
        const opens = legOpens(e, r, m.leg) ?? Infinity;
        const closes = legCloses(e, r, m.leg) ?? Infinity;
        const idle = !bt || bt.status !== "suruyor" || bt.phase === "davet";
        if (
          !how && idle && now >= copyAt(e, r, m.leg) + 120_000 && now < closes &&
          now >= opens
        ) {
          if (bt?.status === "suruyor") {
            await tx`update public.battles set status = 'iptal', phase = null,
                       ended_at = now() where id = ${bt.id}`;
          }
          const res = await botBot(k, tx, e, m, now);
          if (res) {
            w = res.winner === "a"
              ? m.player_a
              : res.winner === "b"
              ? m.player_b
              : null;
            how = w ? "kopya" : "berabere";
          }
        }
        if (!how && now >= closes + 30 * 60_000) how = "berabere";
      }
      if (how) {
        await tx`update public.tournament_bracket
          set winner = ${w}, decided_by = ${how}
          where event_id = ${e.id} and round = ${r}
            and slot = ${m.slot} and leg = ${m.leg}`;
        if (m.battle_id) {
          await tx`update public.battles set status = 'iptal', phase = null,
                     ended_at = now()
                   where id = ${m.battle_id} and status = 'suruyor'`;
        }
      }
    }
  }
}

/// Ağacı kurar ve ilerletir (istemci FİNAL sekmesini açınca, maça girerken).
export async function finalSync(k: Core, tx: Tx, e: Json, now: number) {
  await build(tx, e, now);
  await advance(k, tx, e.id, now);
}

/// Oyuncunun sıradaki (karar verilmemiş) maçı.
async function myLeg(tx: Tx, e: Json, uid: string): Promise<Json> {
  const [m] = await tx`select * from public.tournament_bracket
    where event_id = ${e.id} and ready and decided_by is null
      and (player_a = ${uid} or player_b = ${uid})
    order by round, leg limit 1 for update`;
  return m ?? null;
}

/// Final tarafı: turnuvanın kurallarına göre (kısıt, can anahtarı).
async function finalSide(
  k: Core,
  tx: Tx,
  e: Json,
  uid: string,
  now: number,
): Promise<Json> {
  const [en] = await tx`select team_ids, team from public.tournament_entries
    where event_id = ${e.id} and player_id = ${uid}`;
  if (!en) throw new RuleError("no_entry");
  if (!Array.isArray(en.team_ids)) return en.team;
  const st = (await lockStates(tx, [uid])).get(uid)!;
  const out = runCore(k, st.data, "tour_side", {
    team: en.team_ids,
    rules: e.config ?? {},
  }, now);
  if (out.error) return en.team;
  return out.result.side;
}

/// Maça gir: canlı maç odası açılır ya da rakibin açtığına katılınır.
export async function finalJoin(
  k: Core,
  tx: Tx,
  e: Json,
  uid: string,
  now: number,
  ring = false,
): Promise<Json> {
  await finalSync(k, tx, e, now);
  const m = await myLeg(tx, e, uid);
  if (!m) throw new RuleError("no_match");
  const opens = legOpens(e, m.round, m.leg) ?? Infinity;
  const closes = legCloses(e, m.round, m.leg) ?? 0;
  if (now < opens || now >= closes) throw new RuleError("no_match");
  const k2 = m.player_a === uid ? "a" : "b";
  let bt: Json = null;
  if (m.battle_id) {
    [bt] = await tx`select * from public.battles where id = ${m.battle_id} for update`;
  }
  if (bt?.status === "suruyor" && (bt.setup?.bot || bt.setup?.meta?.final)) {
    throw new RuleError("bot_playing");
  }
  const side = { ...(await finalSide(k, tx, e, uid, now)) };
  // Uygulama kritik halkasını biliyor (pvp.ts sideFor ile aynı).
  if (ring) side.ring = true;
  if (!bt || bt.status !== "suruyor") {
    const setup = {
      v: 1,
      mode: "friendly",
      event: e.id,
      round: m.round,
      slot: m.slot,
      leg: m.leg,
      [k2]: side,
    };
    const [b] = await tx`insert into public.battles
        (kind, player_a, player_b, seed, setup, status, phase, expires_at)
      values ('turnuva', ${m.player_a}, ${m.player_b},
              floor(random() * 2147483647)::bigint, ${tx.json(setup)},
              'suruyor', 'davet', ${new Date(closes).toISOString()})
      returning id`;
    await tx`update public.tournament_bracket set battle_id = ${b.id}
             where event_id = ${e.id} and round = ${m.round}
               and slot = ${m.slot} and leg = ${m.leg}`;
    return { battle_id: b.id, phase: "davet", copy_at: copyAt(e, m.round, m.leg) };
  }
  if (bt.phase === "davet") {
    const setup = { ...bt.setup, [k2]: side };
    if (setup.a && setup.b) {
      [bt] = await tx`update public.battles
        set setup = ${tx.json(setup)}, phase = 'hazirlik',
            starts_at = now() + interval '10 seconds', expires_at = null
        where id = ${bt.id} returning *`;
    } else {
      [bt] = await tx`update public.battles set setup = ${tx.json(setup)}
                      where id = ${bt.id} returning *`;
    }
  }
  return { battle_id: bt.id, phase: bt.phase, copy_at: copyAt(e, m.round, m.leg) };
}

/// Rakip gelmedi: rakibin takımıyla oynayan bota karşı sunucu savaşı
/// kurulumu (battle_start'a eklenecek argümanlar).
export async function finalVsBot(
  k: Core,
  tx: Tx,
  uid: string,
  event: string,
  now: number,
): Promise<{ args: Record<string, unknown>; leg: Json; info: Json }> {
  const [e] = await tx`select * from public.events where id = ${event}`;
  if (!e) throw new RuleError("not_found");
  await finalSync(k, tx, e, now);
  const m = await myLeg(tx, e, uid);
  if (!m) throw new RuleError("no_match");
  if (now < copyAt(e, m.round, m.leg)) throw new RuleError("too_early");
  if (now >= (legCloses(e, m.round, m.leg) ?? 0)) throw new RuleError("no_match");
  if (m.battle_id) {
    const [bt] = await tx`select * from public.battles where id = ${m.battle_id} for update`;
    if (bt?.status === "suruyor") {
      if (bt.phase === "hazirlik" || (bt.phase === "savas" && !bt.setup?.meta)) {
        throw new RuleError("rival_here");
      }
      await tx`update public.battles set status = 'iptal', phase = null,
                 ended_at = now() where id = ${bt.id}`;
    }
  }
  const mine = m.player_a === uid ? "a" : "b";
  const rival = mine === "a" ? m.player_b : m.player_a;
  const [en] = await tx`select team_ids, team from public.tournament_entries
    where event_id = ${e.id} and player_id = ${uid}`;
  const rivalSide = await teamOf(tx, e.id, rival);
  const [name] = await tx`select display_name from public.profiles where id = ${rival}`;
  return {
    args: {
      mySide: en?.team ?? null,
      team: Array.isArray(en?.team_ids) ? en.team_ids : undefined,
      rules: e.config ?? {},
      rivalSide,
      meta: {
        final: {
          event: e.id,
          round: m.round,
          slot: m.slot,
          leg: m.leg,
          me: mine,
        },
      },
    },
    leg: m,
    info: { opponent_id: rival, opponent_name: name?.display_name ?? null },
  };
}

/// Bota karşı final savaşı bitti (ya da çıkıldı): maç sonucu yazılır,
/// ağaç ilerler. [won] null: berabere.
export async function finalBotDone(
  k: Core,
  tx: Tx,
  meta: Json,
  battleId: string,
  won: boolean | null,
  uid: string,
  now: number,
) {
  const [m] = await tx`select * from public.tournament_bracket
    where event_id = ${meta.event} and round = ${meta.round}
      and slot = ${meta.slot} and leg = ${meta.leg} for update`;
  if (!m || m.decided_by || m.battle_id !== battleId) return;
  const rival = m.player_a === uid ? m.player_b : m.player_a;
  await tx`update public.tournament_bracket
    set winner = ${won == null ? null : won ? uid : rival},
        decided_by = ${won == null ? "berabere" : "kopya"}
    where event_id = ${meta.event} and round = ${meta.round}
      and slot = ${meta.slot} and leg = ${meta.leg}`;
  await advance(k, tx, meta.event, now);
}
