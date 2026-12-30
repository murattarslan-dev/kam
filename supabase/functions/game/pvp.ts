// PvP (dostluk ve meydan okuma) game işlevinde (Murat 20 Ara: bütün
// kurallar tek yerde). Kadroyu sunucu oyuncunun verisinden kurar; hamle
// REST ile gelir, kam_core doğrular, battle_moves'a yazılır ve
// `battle:<id>` odasından yayınlanır. Savaş bitince sonucu, Şan'ı ve
// ganimeti sunucu günlükten hesaplar (istemcinin bildirdiği sonuç yok).

import {
  broadcast,
  Core,
  Json,
  lockStates,
  Move,
  RuleError,
  runCore,
  saveState,
  sql,
  Tx,
  writeMoves,
} from "./shared.ts";
import { advance } from "./final.ts";
import { reachable } from "./push.ts";

/// Sıra süresi 60 sn; rakibin cihazı yollayamazsa 15 sn pay ile karşı
/// taraf süre aşımını yollayabilir.
const TIMEOUT_CLAIM_MS = 75_000;

async function sideFor(
  k: Core,
  tx: Tx,
  uid: string,
  team: unknown,
  full: boolean,
  now: number,
  maxed = false,
  ring: unknown = false,
): Promise<{ side: Json; v: number }> {
  const st = (await lockStates(tx, [uid])).get(uid)!;
  const out = runCore(k, st.data, "pvp_side", { team, full, maxed }, now);
  if (out.error) throw new RuleError(out.error);
  // Uygulama kritik halkasını biliyor; iki taraf da bilmiyorsa halka kapalı.
  if (ring === true) out.result.side.ring = true;
  return out.result;
}

async function closeInvites(tx: Tx, uid: string) {
  await tx`update public.battles
           set status = 'iptal', phase = null, ended_at = now(), invite_code = null
           where player_a = ${uid} and phase = 'davet'`;
}

async function isFriend(tx: Tx, a: string, b: string): Promise<boolean> {
  const [r] = await tx`select 1 from public.friendships
    where status = 'arkadas'
      and least(requester, addressee) = least(${a}::uuid, ${b}::uuid)
      and greatest(requester, addressee) = greatest(${a}::uuid, ${b}::uuid)`;
  return !!r;
}

async function isBlocked(tx: Tx, a: string, b: string): Promise<boolean> {
  const [r] = await tx`select 1 from public.player_blocks
    where (blocker = ${a} and blocked = ${b}) or (blocker = ${b} and blocked = ${a})`;
  return !!r;
}

/// Davet açan ve rakibini bekleyen savaş.
async function invite(
  tx: Tx,
  kind: "pvp" | "dostluk",
  uid: string,
  target: string | null,
  side: { side: Json; v: number },
  code: string | null,
  ttlSeconds: number,
  maxed = false,
): Promise<string> {
  await closeInvites(tx, uid);
  const setup = {
    v: side.v,
    mode: kind === "pvp" ? "pvp" : "friendly",
    a: side.side,
    // Tam gelişmiş dostluk (Murat 23 Ara): kabul edenin tarafı da böyle.
    ...(maxed ? { maxed: true } : {}),
  };
  const [b] = await tx`insert into public.battles
      (kind, player_a, player_b, seed, setup, status, phase, invite_code, expires_at)
    values (${kind}, ${uid}, ${target}, floor(random() * 2147483647)::bigint,
            ${tx.json(setup)}, 'suruyor', 'davet', ${code},
            now() + ${ttlSeconds + " seconds"}::interval)
    returning id`;
  return b.id as string;
}

/// İkinci oyuncu geldi: tarafı eklenir, 10 sn hazırlık başlar. Son 24
/// saatte bağışlayan taraf töre cezasından muaf (pvp_merciful).
async function ready(tx: Tx, b: Json, pb: string, side: Json) {
  const [m] = await tx`select m.player_id from public.battle_moves m
    join public.battles x on x.id = m.battle_id
    where ((x.player_a = ${b.player_a} and x.player_b = ${pb})
        or (x.player_a = ${pb} and x.player_b = ${b.player_a}))
      and m.move->>'t' = 'retreatAnswer' and (m.move->>'ok')::boolean
      and m.created_at > now() - interval '24 hours'
    order by m.created_at desc limit 1`;
  const setup: Json = { ...b.setup, b: side };
  if (m?.player_id === b.player_a) setup.toreExempt = "a";
  else if (m?.player_id === pb) setup.toreExempt = "b";
  await tx`update public.battles
           set player_b = ${pb}, setup = ${tx.json(setup)}, phase = 'hazirlik',
               invite_code = null, expires_at = null,
               starts_at = now() + interval '10 seconds'
           where id = ${b.id}`;
}

function str(v: unknown): string {
  if (typeof v !== "string" || !v) throw new RuleError("bad_args");
  return v;
}

export const PVP_ACTIONS = new Set([
  "pvp_room",
  "pvp_join",
  "pvp_challenge",
  "pvp_invite",
  "pvp_answer",
  "pvp_cancel",
  "pvp_give_turn",
  "pvp_begin",
  "pvp_move",
]);

export async function pvpAction(
  k: Core,
  uid: string,
  action: string,
  args: Record<string, unknown>,
  now: number,
): Promise<Json> {
  let toBroadcast: { id: string; moves: Move[]; end: Json } | null = null;
  const result = await sql.begin(async (tx) => {
    switch (action) {
      case "pvp_room": {
        const side = await sideFor(k, tx, uid, args.team, true, now, false, args.ring);
        let code = "";
        for (;;) {
          code = String(Math.floor(Math.random() * 1_000_000)).padStart(6, "0");
          const [x] = await tx`select 1 from public.battles
                               where invite_code = ${code} and phase = 'davet'`;
          if (!x) break;
        }
        const id = await invite(tx, "dostluk", uid, null, side, code, 15 * 60);
        return { id, code };
      }
      case "pvp_challenge":
      case "pvp_invite": {
        const target = str(args.target);
        if (target === uid) throw new RuleError("own");
        if (await isBlocked(tx, uid, target)) throw new RuleError("blocked");
        const pvp = action === "pvp_challenge";
        if (!pvp && !(await isFriend(tx, uid, target))) {
          throw new RuleError("not_friend");
        }
        // Ganimetli savaş kalan canla, ganimetsiz tam canla.
        // Tam gelişmiş kadro yalnız dostlukta.
        const maxed = !pvp && args.maxed === true;
        // Çevrimdışı rakip bildirimle çağrılır: oyunu açacak kadar süre.
        const call = args.call === true;
        if (call && !(await reachable(tx, target))) throw new RuleError("unreachable");
        // Tam gelişmişte rakip takımını o an kurar: süre uzun.
        const ttl = (maxed ? 120 : 30) + (call ? 90 : 0);
        const side = await sideFor(k, tx, uid, args.team, !pvp, now, maxed, args.ring);
        const id = await invite(
          tx,
          pvp ? "pvp" : "dostluk",
          uid,
          target,
          side,
          null,
          ttl,
          maxed,
        );
        return { id, ttl };
      }
      case "pvp_join": {
        const code = str(args.code);
        const [b] = await tx`select * from public.battles
          where invite_code = ${code} and phase = 'davet' and kind = 'dostluk'
            and expires_at > now()
          for update`;
        if (!b) throw new RuleError("not_found");
        if (b.player_a === uid) throw new RuleError("own");
        if (await isBlocked(tx, uid, b.player_a)) throw new RuleError("blocked");
        const side = await sideFor(k, tx, uid, args.team, true, now, false, args.ring);
        await closeInvites(tx, uid);
        await ready(tx, b, uid, side.side);
        return { id: b.id };
      }
      case "pvp_answer": {
        const id = str(args.id);
        const [b] = await tx`select * from public.battles where id = ${id} for update`;
        if (!b || b.player_b !== uid || b.phase !== "davet") return { ok: false };
        if (args.accept !== true || new Date(b.expires_at).getTime() <= now) {
          await tx`update public.battles
                   set status = 'iptal', phase = null, ended_at = now()
                   where id = ${id}`;
          return { ok: false };
        }
        const side = await sideFor(k, tx, uid, args.team, b.kind !== "pvp", now,
          b.kind === "dostluk" && b.setup?.maxed === true, args.ring);
        await closeInvites(tx, uid);
        await ready(tx, b, uid, side.side);
        return { ok: true };
      }
      case "pvp_cancel": {
        await tx`update public.battles
                 set status = 'iptal', phase = null, ended_at = now(), invite_code = null
                 where id = ${str(args.id)}
                   and (player_a = ${uid}
                        or (kind = 'turnuva' and player_b = ${uid}))
                   and phase in ('davet', 'hazirlik')`;
        return {};
      }
      case "pvp_give_turn": {
        const id = str(args.id);
        const [b] = await tx`select * from public.battles where id = ${id} for update`;
        if (
          !b || b.phase !== "hazirlik" ||
          new Date(b.starts_at).getTime() <= now
        ) return { ok: false };
        const my = b.player_a === uid ? "a" : b.player_b === uid ? "b" : null;
        if (!my) return { ok: false };
        const setup = {
          ...b.setup,
          seed: Number(b.seed),
          gentleman: my,
          first: my === "a" ? "b" : "a",
        };
        await tx`update public.battles set phase = 'savas', setup = ${tx.json(setup)}
                 where id = ${id}`;
        return { ok: true };
      }
      case "pvp_begin": {
        const id = str(args.id);
        let [b] = await tx`select * from public.battles where id = ${id} for update`;
        if (!b || (b.player_a !== uid && b.player_b !== uid)) return {};
        if (b.phase === "hazirlik" && new Date(b.starts_at).getTime() <= now) {
          const setup = {
            ...b.setup,
            seed: Number(b.seed),
            first: Math.random() < 0.5 ? "a" : "b",
          };
          [b] = await tx`update public.battles
                         set phase = 'savas', setup = ${tx.json(setup)}
                         where id = ${id} returning *`;
        }
        if (b.phase === "savas" || b.status === "bitti") return { setup: b.setup };
        return {};
      }
      case "pvp_move": {
        const id = str(args.id);
        // Önce savaş satırı kilitlenir: iki oyuncunun istekleri sıraya girer.
        const [b] = await tx`select * from public.battles
          where id = ${id} and kind in ('pvp', 'dostluk', 'turnuva')
          for update`;
        if (!b || (b.player_a !== uid && b.player_b !== uid)) {
          throw new RuleError("no_battle");
        }
        if (b.status !== "suruyor" || b.phase !== "savas") {
          throw new RuleError("battle_over");
        }
        const side = b.player_a === uid ? "a" : "b";
        const log = await tx`select move, created_at from public.battle_moves
                             where battle_id = ${id} order by move_no`;
        const lastAt = log.length
          ? new Date(log[log.length - 1].created_at).getTime()
          : new Date(b.starts_at ?? b.created_at).getTime();
        const moved = runCore(k, null, "pvp_move", {
          setup: b.setup,
          log: log.map((r) => r.move),
          side,
          action: args.action,
          n: args.n,
          timeoutOk: now - lastAt > TIMEOUT_CLAIM_MS,
        }, now);
        if (moved.error) throw new RuleError(moved.error);
        const moves = moved.result.moves as Move[];
        await writeMoves(tx, id, uid, moves, log.length);
        const res: Json = { moves, over: moved.result.over === true };
        let end: Json = null;
        if (res.over) {
          const winner = moved.result.winner ?? null;
          end = { winner, reason: moved.result.reason };
          if (b.kind === "pvp") {
            end.san = await applySan(tx, b, winner);
            end.rewards = await settle(k, tx, b, [
              ...log.map((r) => r.move),
              ...moves.map((m) => m.m),
            ], now);
          }
          await tx`update public.battles
                   set status = 'bitti', phase = null, ended_at = now(),
                       winner = ${winner === "a"
                         ? b.player_a
                         : winner === "b"
                         ? b.player_b
                         : null},
                       result = ${tx.json({ ...(b.result ?? {}), ...end })}
                   where id = ${id}`;
          if (b.kind === "turnuva" && b.setup?.event) {
            // Canlı final maçı: ganimet ve Şan yok, ağaç ilerler.
            await advance(k, tx, b.setup.event, now);
          }
          Object.assign(res, end);
        }
        toBroadcast = { id, moves, end };
        return res;
      }
    }
    throw new RuleError("unknown_action");
  });
  if (toBroadcast) {
    const t = toBroadcast as { id: string; moves: Move[]; end: Json };
    await broadcast(t.id, t.moves, t.end);
  }
  return result;
}

/// Şan (Elo, K=32), yalnız meydan okumada.
async function applySan(
  tx: Tx,
  b: Json,
  winner: string | null,
): Promise<{ a: number; b: number }> {
  const rows = await tx`select id, san from public.profiles
                        where id in ${tx([b.player_a, b.player_b])}
                        order by id for update`;
  const san = (id: string) => Number(rows.find((r) => r.id === id)?.san ?? 1000);
  const ra = san(b.player_a);
  const rb = san(b.player_b);
  const score = winner === "a" ? 1 : winner === "b" ? 0 : 0.5;
  const ea = 1 / (1 + Math.pow(10, (rb - ra) / 400));
  const d = Math.round(32 * (score - ea));
  await tx`update public.profiles set san = greatest(0, san + ${d}) where id = ${b.player_a}`;
  await tx`update public.profiles set san = greatest(0, san - ${d}) where id = ${b.player_b}`;
  return { a: d, b: -d };
}

/// Ganimetli savaşın iki oyuncuya düşen gelişimi ve ganimeti.
async function settle(
  k: Core,
  tx: Tx,
  b: Json,
  log: Json[],
  now: number,
): Promise<Json> {
  const states = await lockStates(tx, [b.player_a, b.player_b]);
  const out: Json = {};
  for (const [side, id] of [["a", b.player_a], ["b", b.player_b]]) {
    const st = states.get(id)!;
    const r = runCore(k, st.data, "battle_settle", {
      setup: b.setup,
      log,
      side,
      pvp: true,
    }, now);
    if (r.error) {
      console.error("battle_settle", id, r.error);
      continue;
    }
    await saveState(tx, id, r, st, "pvp");
    out[side] = r.result;
  }
  return out;
}
