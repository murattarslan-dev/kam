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
// Arena sıralama savaşı arena.ts'te, turnuva ödülleri prizes.ts'te, ortak
// boss etkinliği events.ts'te.
// Arkadaş daveti invites.ts'te.
// Kristal satın alma iap.ts'te, hediye kodları gifts.ts'te, boy sıralaması ranking.ts'te.
// Oba, arkadaşlık, engelleme ve özel sohbet işlemleri social.ts'te,
// telefon bildirimleri push.ts'te.
//
// kam_core.js web sürümüyle birlikte GitHub Pages'e yayınlanır
// (.github/workflows/deploy.yml) ve buradan KAM_CORE_URL ile yüklenir.

import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { PVP_ACTIONS, pvpAction } from "./pvp.ts";
import { TOUR_ACTIONS, tourAction, tourSettle, tourStart } from "./tour.ts";
import { finalBotDone, finalVsBot } from "./final.ts";
import {
  ARENA_LIST,
  arenaCandidates,
  arenaRival,
  arenaSettle,
  arenaStake,
} from "./arena.ts";
import { eventBoard, eventGate, eventTick, syncEvent } from "./events.ts";
import { closePrize, lockPrize, tourTick } from "./prizes.ts";
import { IAP_ACTIONS, iapAction } from "./iap.ts";
import { INVITE_ACTIONS, hasInviter, inviteAction, inviteCount } from "./invites.ts";
import { redeemCode } from "./gifts.ts";
import { playLog } from "./play_log.ts";
import { boyRanking } from "./ranking.ts";
import { clientReport } from "./reports.ts";
import { cronTick, PUSH_ACTIONS, pushAction, pushAfter, pushCheck } from "./push.ts";
import { SOCIAL_ACTIONS, socialAction } from "./social.ts";
import {
  broadcast,
  Json,
  later,
  loadCore,
  lockStates,
  logEconomy,
  Move,
  RuleError,
  runCore,
  saveState,
  seed,
  sql,
  syncProfile,
  writeMoves,
} from "./shared.ts";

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

/// Yalnız bu işlevin kendi çağırdığı kural eylemleri: argümanlarını sunucu
/// kurar, istemciden gelirse reddedilir (ör. uydurma savaştan ganimet).
const INTERNAL_ACTIONS = new Set([
  "arena_quit",
  "battle_auto",
  "battle_settle",
  "event_gate",
  "iap_grant",
  "prize_grant",
  "pvp_side",
  "tour_prizes",
  "tour_side",
]);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "method" });

  const cronKey = req.headers.get("x-kam-cron");
  if (cronKey) {
    try {
      if (req.headers.get("x-kam-check")) {
        const check = await pushCheck(cronKey);
        return reply(check ? 200 : 401, { check });
      }
      const ok = await cronTick(cronKey, loadCore, tourTick);
      return reply(ok ? 200 : 401, { ok });
    } catch (e) {
      console.error("cron", e);
      return reply(500, { error: "server" });
    }
  }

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
  if (!action || INTERNAL_ACTIONS.has(action)) return reply(400, { error: "bad_action" });

  const k = await loadCore();
  const now = Date.now();
  const args: Record<string, unknown> = { ...(body.args ?? {}) };
  // İstemci sunucunun koyacağı alanları gönderemez.
  delete args.record;
  delete args.log;
  delete args.rivalState;
  delete args.candidates;
  delete args.prize;
  delete args.invited;
  delete args.hasInviter;
  delete args.linked;
  delete args.gate;
  if (action === "link_reward") {
    args.linked = (userData.user.identities ?? []).some((i) =>
      i.provider === "google" || i.provider === "apple"
    );
  }

  if (PUSH_ACTIONS.has(action)) {
    try {
      return reply(200, { result: await pushAction(uid, action, args) });
    } catch (e) {
      if (e instanceof RuleError) return reply(400, { error: e.code });
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }

  if (action === "client_report" || action === "play_log") {
    try {
      const write = action === "play_log" ? playLog : clientReport;
      return reply(200, { result: await write(uid, args) });
    } catch (e) {
      if (e instanceof RuleError) return reply(400, { error: e.code });
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }

  if (action === "boy_ranking" || action === "event_board") {
    try {
      const result = action === "event_board"
        ? await eventBoard(k, uid, now)
        : await boyRanking(uid, args);
      return reply(200, { result, now });
    } catch (e) {
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }

  if (IAP_ACTIONS.has(action) || action === "code_redeem") {
    try {
      const out = action === "code_redeem"
        ? await redeemCode(k, uid, args, now)
        : await iapAction(k, uid, action, args, now);
      return reply(200, { ...out, now });
    } catch (e) {
      if (e instanceof RuleError) return reply(400, { error: e.code, now });
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }

  if (action === "battle_quit") {
    // Savaştan çıkıldı: savaş kapanır, turnuva maçıysa yenilgi yazılır.
    try {
      const result = await sql.begin(async (tx) => {
        const id = typeof args.id === "string" ? args.id : "";
        const [b] = await tx`update public.battles
          set status = 'iptal', ended_at = now()
          where id = ${id} and player_a = ${uid} and status = 'suruyor'
            and kind in ${tx(BATTLE_KINDS)}
          returning setup`;
        const arena = b?.setup?.meta?.arena;
        if (arena) {
          // Sıralama savaşı: Şan açılışta düştü; kaybedilen can kalır.
          const st = (await lockStates(tx, [uid])).get(uid)!;
          const log = await tx`select move from public.battle_moves
                               where battle_id = ${id} order by move_no`;
          const out = runCore(k, st.data, "arena_quit", {
            record: b.setup,
            log: log.map((r) => r.move),
          }, now);
          if (out.error) console.error("arena_quit", out.error);
          else await saveState(tx, uid, out, st, action);
          return { arena: { delta: -Number(arena.taken ?? 0) } };
        }
        const tour = b?.setup?.meta?.tour;
        if (tour?.match) await tourSettle(tx, tour.match, false);
        const fin = b?.setup?.meta?.final;
        if (fin) await finalBotDone(k, tx, fin, id, false, uid, now);
        return {};
      });
      return reply(200, { result, now });
    } catch (e) {
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }

  if (
    PVP_ACTIONS.has(action) || TOUR_ACTIONS.has(action) ||
    SOCIAL_ACTIONS.has(action) || INVITE_ACTIONS.has(action)
  ) {
    try {
      const result = PVP_ACTIONS.has(action)
        ? await pvpAction(k, uid, action, args, now)
        : TOUR_ACTIONS.has(action)
        ? await tourAction(k, uid, action, args, now)
        : INVITE_ACTIONS.has(action)
        ? await inviteAction(uid, action, args, now)
        : await socialAction(uid, action, args);
      later(pushAfter(uid, action, args, result));
      return reply(200, { result, now, core: k.version });
    } catch (e) {
      if (e instanceof RuleError) return reply(400, { error: e.code, now });
      console.error("game", action, e);
      return reply(500, { error: "server" });
    }
  }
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
      if (action === "battle_start" && args.kind === "copy") {
        // Dijital kopya: rakibin verisi sunucudan (yalnız okunur).
        const target = typeof args.target === "string" ? args.target : "";
        const [t] = target
          ? await tx`select data from public.player_state where player_id = ${target}`
          : [];
        args.rivalState = t?.data ?? null;
      }
      if (ARENA_LIST.has(action)) {
        // Hazır liste dururken aday aramaya gerek yok.
        const has = row.data?.arena?.offers?.length > 0;
        args.candidates = action === "arena_offers" && has
          ? []
          : await arenaCandidates(tx, uid);
      }
      const arenaStart = action === "battle_start" && args.kind === "arena";
      if (arenaStart) args.rivalState = await arenaRival(tx, row.data, args.offer);
      const prizeMail = action === "mail_claim"
        ? await lockPrize(tx, uid, args.id)
        : null;
      if (prizeMail) args.prize = prizeMail.data.prize;
      if (action === "invite_claim") args.invited = await inviteCount(tx, uid);
      if (action === "event_quarter") args.gate = (await eventGate(tx, k, now)).gate;
      if (action === "invite_gift") args.hasInviter = await hasInviter(tx, uid);
      let tourInfo: Json = null;
      let finalLeg: Json = null;
      if (action === "battle_start" && args.kind === "tournament_final") {
        // Final: rakip gelmedi, rakibin takımıyla oynayan bota karşı.
        const event = typeof args.event === "string" ? args.event : "";
        const t = await finalVsBot(k, tx, uid, event, now);
        Object.assign(args, t.args, { kind: "tournament" });
        tourInfo = t.info;
        finalLeg = t.leg;
      } else if (action === "battle_start" && args.kind === "tournament") {
        // Turnuva lig maçı: bilet, rakip ve taraflar sunucudan.
        const event = typeof args.event === "string" ? args.event : "";
        const t = await tourStart(tx, uid, event, args.opponent, now);
        Object.assign(args, t.args);
        tourInfo = t.info;
      }

      const res = JSON.parse(k.handle(JSON.stringify({
        state: row.data,
        action,
        args,
        now,
        seed: seed(),
      })));
      // Turnuva maçı kurulamadıysa bilet ve maç kaydı geri alınır.
      if (res.error && tourInfo) throw new RuleError(res.error);
      let rev = row.rev as number;
      const unchanged = res.error || action === "state" ||
        (!res.result?.save &&
          ((action === "battle_start" && !arenaStart) ||
            (action === "battle_move" && !res.result?.rewards && !res.result?.hp)));
      if (!unchanged) {
        rev += 1;
        await tx`update public.player_state
                 set data = ${tx.json(res.state)}, rev = ${rev}, updated_at = now()
                 where player_id = ${uid}`;
        await syncEvent(tx, k, uid, row.data, res.state, now);
      }
      await syncProfile(tx, uid, res.state, res.public?.war_power ?? 0);

      if (!res.error && prizeMail) await closePrize(tx, prizeMail, now);

      if (!res.error && action === "battle_start") {
        const rec = res.result.record;
        if (arenaStart) await arenaStake(tx, uid, rec.meta.arena);
        // Yarım kalan eski savaşlar kapanır. Yarım hikaye savaşını yalnız
        // yeni bir hikaye savaşı kapatır: oyuncu bölüme dönünce sürdürebilir
        // (Murat 23 Ara).
        const story = rec.kind === "hikaye";
        await tx`update public.battles set status = 'iptal', ended_at = now()
                 where player_a = ${uid} and kind in ${tx(BATTLE_KINDS)}
                   and (${story} or kind <> 'hikaye')
                   and status = 'suruyor'`;
        const [b] = await tx`insert into public.battles
            (kind, player_a, seed, setup, status, phase, starts_at)
          values (${rec.kind}, ${uid}, ${res.result.seed ?? 0},
                  ${tx.json(rec)}, 'suruyor', 'savas', now())
          returning id`;
        battle = b;
        res.result.id = b.id;
        if (finalLeg) {
          // İzleyiciler ve sonuç için maç bu savaşa bağlanır.
          await tx`update public.tournament_bracket set battle_id = ${b.id}
                   where event_id = ${finalLeg.event_id} and round = ${finalLeg.round}
                     and slot = ${finalLeg.slot} and leg = ${finalLeg.leg}`;
        }
        if (tourInfo) res.result.info = tourInfo;
      }
      if (!res.error && battle) {
        const moves = (res.result.moves ?? []) as Move[];
        await writeMoves(tx, battle.id as string, uid, moves, logLen);
        let end: Record<string, unknown> | null = null;
        if (res.result.over) {
          end = { winner: res.result.winner ?? null, reason: res.result.reason };
          await tx`update public.battles
                   set status = 'bitti', ended_at = now(),
                       winner = ${res.result.winner === "a" ? uid : null},
                       result = ${tx.json(end as Json)}
                   where id = ${battle.id as string}`;
          const fin = (args.record as Json)?.meta?.final;
          if (fin) {
            const w = res.result.winner;
            await finalBotDone(
              k,
              tx,
              fin,
              battle.id as string,
              w === "a" ? true : w === "b" ? false : null,
              uid,
              now,
            );
          }
          const arena = (args.record as Json)?.meta?.arena;
          if (arena) {
            const w = (res.result.winner ?? null) as string | null;
            const delta = await arenaSettle(tx, uid, arena, w);
            res.result.arena = { delta };
            end.arena = { delta };
          }
          const tour = (args.record as Json)?.meta?.tour;
          if (tour?.match) {
            const delta = await tourSettle(tx, tour.match, res.result.winner === "a");
            res.result.tour = { delta };
            end.tour = { delta };
          }
        }
        toBroadcast = { id: battle.id as string, moves, end };
      }
      return { ...res, rev, before: unchanged ? null : row.data };
    });
    if (out.before) {
      const rec = args.record as Json;
      const kind = rec?.meta?.arena ? "arena" : rec?.meta?.tour ? "turnuva" : rec?.kind;
      later(logEconomy(
        uid,
        action === "battle_move" && kind ? `battle_move:${kind}` : action,
        out.before,
        out.state,
      ));
    }
    if (action === "state") {
      await tourTick(k, now);
      await eventTick(k, now);
    }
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
    if (e instanceof RuleError) return reply(400, { error: e.code, now });
    console.error("game", action, e);
    return reply(500, { error: "server" });
  }
});
