// Oba, arkadaşlık, engelleme ve özel sohbet işlemleri game işlevinde
// (Murat 20 Ara: bütün kurallar tek yerde, SQL'de yalnız tablo + RLS).
// Eski SQL işlevlerinin (oba_*, friend_*, block_player...) birebir
// karşılığı; hata kodları da aynı (OB001..., FR001...).
//
// Envanter (akçe, cevher, parça) player_state.data üstünde değişir; 10
// parçaya ulaşan sahipsiz kahraman sonraki eylemde çekirdeğin normalize()
// adımıyla açılır.

import { Json, later, lockStates, logEconomy, RuleError, sql, Tx } from "./shared.ts";

export const SOCIAL_ACTIONS = new Set([
  "oba_create",
  "oba_update",
  "oba_join",
  "oba_answer",
  "oba_invite",
  "oba_leave",
  "oba_kick",
  "oba_set_role",
  "oba_disband",
  "oba_send_mail",
  "oba_offer_create",
  "oba_offer_cancel",
  "oba_offer_buy",
  "friend_request",
  "friend_answer",
  "friend_remove",
  "block_player",
  "unblock_player",
  "dm_mark_read",
]);

const MAX_MEMBERS = 30;
const MAX_HELPERS = 4;
const MAX_OFFERS = 5;
const MAX_APPLICATIONS = 5;
const CREATE_COST = 1000;
const MAX_FRIENDS = 100;
const MAX_PENDING = 50;
const ORES = ["od", "sub", "toprak", "agac", "temur", "yel"];
const STAFF = ["lider", "yardimci"];

function str(v: unknown): string {
  return typeof v === "string" ? v : "";
}

function num(v: unknown): number {
  const n = Number(v);
  return Number.isFinite(n) ? Math.trunc(n) : NaN;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function uuid(v: unknown, code: string): string {
  const s = str(v);
  if (!UUID.test(s)) throw new RuleError(code);
  return s;
}

function id(v: unknown, code: string): number {
  const n = num(v);
  if (!Number.isSafeInteger(n) || n <= 0) throw new RuleError(code);
  return n;
}

export async function socialAction(
  uid: string,
  action: string,
  args: Record<string, unknown>,
): Promise<Json> {
  try {
    return await sql.begin((tx) => run(tx, uid, action, args));
  } catch (e) {
    throw ruleOf(e);
  }
}

/// Tablo tetikleyicilerinin ve kısıtlarının hatalarını kurala çevirir.
function ruleOf(e: unknown): unknown {
  if (e instanceof RuleError) return e;
  const code = (e as { code?: string })?.code ?? "";
  if (/^(OB|FR|PV)\d{3}$/.test(code)) return new RuleError(code);
  return e;
}

// ---------------------------------------------------------------- envanter

function invValid(kind: string, itemId: string): boolean {
  if (kind === "akce") return true;
  if (kind === "ore") return ORES.includes(itemId);
  if (kind === "shard") return /^[A-Za-z]{2,24}$/.test(itemId);
  return false;
}

type InvChange = { player: string; kind: string; id: string; qty: number };

/// Envanter değişikliklerini sırayla uygular (oyuncular kimlik sırasıyla
/// kilitlenir). Eksiye düşen değişiklik OB007.
async function invApply(tx: Tx, changes: InvChange[], source: string) {
  if (!changes.length) return;
  const states = await lockStates(tx, changes.map((c) => c.player));
  const before = structuredClone(states);
  const touched = new Set<string>();
  for (const c of changes) {
    if (!invValid(c.kind, c.id)) throw new RuleError("OB008");
    if (c.qty === 0) continue;
    const d = states.get(c.player)!.data ?? {};
    states.get(c.player)!.data = d;
    let box: Record<string, unknown> = d;
    let key = "akce";
    if (c.kind !== "akce") {
      const top = c.kind === "ore" ? "ore" : "shards";
      if (typeof d[top] !== "object" || d[top] === null) d[top] = {};
      box = d[top];
      key = c.id;
    }
    const next = (Number(box[key]) || 0) + c.qty;
    if (next < 0) throw new RuleError("OB007");
    box[key] = next;
    touched.add(c.player);
  }
  for (const p of touched) {
    const s = states.get(p)!;
    await tx`update public.player_state
             set data = ${tx.json(s.data)}, rev = rev + 1, updated_at = now()
             where player_id = ${p}`;
    later(logEconomy(p, source, before.get(p)!.data, s.data));
  }
}

// --------------------------------------------------------------- yardımcılar

async function membership(
  tx: Tx,
  player: string,
): Promise<{ oba_id: number; role: string } | null> {
  const [m] = await tx`select oba_id, role from public.oba_members
                       where player_id = ${player}`;
  return m ? { oba_id: Number(m.oba_id), role: m.role as string } : null;
}

async function nameOf(tx: Tx, player: string): Promise<string> {
  const [p] = await tx`select display_name from public.profiles where id = ${player}`;
  return (p?.display_name as string | null) ?? "?";
}

async function prologueDone(tx: Tx, player: string): Promise<boolean> {
  const [p] = await tx`select prologue_done from public.profiles where id = ${player}`;
  return p?.prologue_done === true;
}

async function touch(tx: Tx, oba: number) {
  await tx`update public.obalar set
             member_count = (select count(*) from public.oba_members where oba_id = ${oba}),
             rev = rev + 1
           where id = ${oba}`;
}

async function system(tx: Tx, oba: number, body: string) {
  await tx`insert into public.oba_messages (oba_id, kind, body)
           values (${oba}, 'sistem', ${body.slice(0, 300)})`;
}

/// Oba postası; yazılamazsa asıl işlem bozulmaz.
async function mailTo(
  tx: Tx,
  player: string,
  oba: number,
  event: string,
  sender: string,
  extra: Json = {},
) {
  try {
    await tx.savepoint(async (sp) => {
      await sp`insert into public.mail (player_id, kind, sender_id, data)
               select ${player}, 'oba', ${sender},
                 jsonb_build_object('oba_id', ${oba}::bigint, 'oba_name', o.name,
                                    'event', ${event}::text) || ${sp.json(extra)}::jsonb
               from public.obalar o where o.id = ${oba}`;
    });
  } catch (e) {
    console.error("oba posta", e);
  }
}

async function refundOffers(tx: Tx, player: string) {
  const offers = await tx`select * from public.oba_offers
                          where seller_id = ${player} and status = 'acik' for update`;
  await invApply(tx, offers.map((f) => ({
    player,
    kind: f.give_kind as string,
    id: f.give_id as string,
    qty: Number(f.give_qty),
  })), "oba_offer_cancel");
  if (offers.length) {
    await tx`update public.oba_offers set status = 'iptal', closed_at = now()
             where id in ${tx(offers.map((f) => f.id))}`;
  }
}

async function addMember(tx: Tx, oba: number, player: string, role = "uye") {
  const [o] = await tx`select id from public.obalar where id = ${oba} for update`;
  if (!o) throw new RuleError("OB006");
  if (await membership(tx, player)) throw new RuleError("OB001");
  const [{ n }] = await tx`select count(*)::int as n from public.oba_members
                           where oba_id = ${oba}`;
  if (n >= MAX_MEMBERS) throw new RuleError("OB005");
  await tx`insert into public.oba_members (player_id, oba_id, role)
           values (${player}, ${oba}, ${role})`;
  await tx`update public.oba_requests set status = 'iptal', updated_at = now()
           where player_id = ${player} and status = 'bekliyor'`;
  await touch(tx, oba);
  await system(tx, oba, `${await nameOf(tx, player)} boya katıldı.`);
}

/// Lider çıkıyorsa liderlik en eski yardımcıya (yoksa en eski üyeye)
/// geçer; son kişi çıkarsa oba dağılır.
async function removeMember(tx: Tx, player: string, note: string | null) {
  const [m] = await tx`select oba_id, role from public.oba_members
                       where player_id = ${player} for update`;
  if (!m) return;
  const oba = Number(m.oba_id);
  await tx`select 1 from public.obalar where id = ${oba} for update`;
  await refundOffers(tx, player);
  await tx`delete from public.oba_members where player_id = ${player}`;
  const [left] = await tx`select 1 from public.oba_members where oba_id = ${oba} limit 1`;
  if (!left) {
    await tx`delete from public.obalar where id = ${oba}`;
    return;
  }
  if (m.role === "lider") {
    const [h] = await tx`select player_id from public.oba_members where oba_id = ${oba}
                         order by (role = 'yardimci') desc, joined_at asc limit 1`;
    const heir = h.player_id as string;
    await tx`update public.oba_members set role = 'lider' where player_id = ${heir}`;
    await tx`update public.obalar set leader_id = ${heir} where id = ${oba}`;
    await system(tx, oba, `${await nameOf(tx, heir)} boyun yeni lideri.`);
  }
  await touch(tx, oba);
  if (note !== null) await system(tx, oba, `${await nameOf(tx, player)} ${note}`);
}

async function staffOf(tx: Tx, uid: string) {
  const m = await membership(tx, uid);
  if (!m) throw new RuleError("OB002");
  if (!STAFF.includes(m.role)) throw new RuleError("OB003");
  return m;
}

const JOIN_MODES = ["acik", "basvuru", "davet"];

// Kısa ad (etiket, Murat 20 Ara): genel sohbette oyuncu adının yanında
// görünür. 2-4 harf/rakam, Türkçe büyük harfe çevrilir, obalar arasında tek.
const TAG_RE = /^[A-ZÇĞİÖŞÜ0-9]{2,4}$/u;

function normTag(v: unknown): string {
  const t = str(v).trim().toLocaleUpperCase("tr-TR");
  if (!TAG_RE.test(t)) throw new RuleError("OB008");
  return t;
}

async function tagTaken(tx: Tx, tag: string, except: number): Promise<boolean> {
  const [r] = await tx`select 1 from public.obalar
                       where tag = ${tag} and id <> ${except}`;
  return !!r;
}

function checkObaFields(a: Record<string, unknown>, partial: boolean) {
  const motto = a.motto == null ? null : str(a.motto).trim();
  const mode = a.join_mode == null ? null : str(a.join_mode);
  const banner = a.banner == null ? null : str(a.banner);
  const minPower = a.min_power == null ? null : Math.max(0, num(a.min_power));
  if (motto !== null && motto.length > 120) throw new RuleError("OB008");
  if (mode !== null && !JOIN_MODES.includes(mode)) throw new RuleError("OB008");
  if (banner !== null && !/^[A-Za-z]{2,24}$/.test(banner)) throw new RuleError("OB008");
  if (minPower !== null && !Number.isSafeInteger(minPower)) throw new RuleError("OB008");
  if (!partial) {
    return {
      motto: motto ?? "",
      mode: mode ?? "acik",
      banner: banner ?? "bozkurt",
      minPower: minPower ?? 0,
    };
  }
  return { motto, mode, banner, minPower };
}

async function friendCount(tx: Tx, player: string): Promise<number> {
  const [{ n }] = await tx`select count(*)::int as n from public.friendships
                           where status = 'arkadas'
                             and ${player} in (requester, addressee)`;
  return n;
}

/// Addaki küfür yıldızlanır, baş harfi kalır (veritabanındaki kelime listesi).
async function cleanName(tx: Tx, name: string): Promise<string> {
  const [r] = await tx`select public.censor_name(${name}) as name`;
  return r.name;
}

/// Kısa adda yıldız olamaz: küfürse kabul edilmez.
async function cleanTag(tx: Tx, raw: unknown): Promise<string> {
  const tag = normTag(raw);
  if (await cleanName(tx, tag) !== tag) throw new RuleError("OB008");
  return tag;
}

// ------------------------------------------------------------------ işlemler

async function run(
  tx: Tx,
  uid: string,
  action: string,
  a: Record<string, unknown>,
): Promise<Json> {
  // Önsöz'ü bitirmeyen oyuncu boylarda yer almaz (Murat 25 Ara). Kuraldan
  // önce girmiş üye boyda kalır, yalnız ayrılabilir.
  if (action.startsWith("oba_") && action !== "oba_leave" &&
    !(await prologueDone(tx, uid))) {
    throw new RuleError("OB016");
  }
  switch (action) {
    // ----------------------------------------------------------------- oba
    case "oba_create": {
      const raw = str(a.name).trim();
      if (raw.length < 3 || raw.length > 20) throw new RuleError("OB008");
      const name = await cleanName(tx, raw);
      const tag = await cleanTag(tx, a.tag);
      const f = checkObaFields(a, false);
      if (await membership(tx, uid)) throw new RuleError("OB001");
      const [taken] = await tx`select 1 from public.obalar
                               where lower(btrim(name)) = lower(${name})`;
      if (taken) throw new RuleError("OB004");
      if (await tagTaken(tx, tag, 0)) throw new RuleError("OB015");
      await invApply(tx, [{ player: uid, kind: "akce", id: "", qty: -CREATE_COST }], action);
      let oba: number;
      try {
        const [o] = await tx.savepoint((sp) =>
          sp`insert into public.obalar (name, tag, motto, banner, join_mode, min_power, leader_id)
             values (${name}, ${tag}, ${f.motto}, ${f.banner}, ${f.mode}, ${f.minPower}, ${uid})
             returning id`
        );
        oba = Number(o.id);
      } catch (e) {
        const code = (e as { code?: string })?.code;
        const constraint = (e as { constraint_name?: string })?.constraint_name ?? "";
        if (code === "23505") {
          throw new RuleError(constraint.includes("tag") ? "OB015" : "OB004");
        }
        if (code === "23514") throw new RuleError("OB008");
        throw e;
      }
      await tx`insert into public.oba_members (player_id, oba_id, role)
               values (${uid}, ${oba}, 'lider')`;
      await tx`update public.oba_requests set status = 'iptal', updated_at = now()
               where player_id = ${uid} and status = 'bekliyor'`;
      await touch(tx, oba);
      await system(tx, oba, `${await nameOf(tx, uid)} boyu kurdu.`);
      return { id: oba };
    }

    case "oba_update": {
      const m = await staffOf(tx, uid);
      const f = checkObaFields(a, true);
      // Adı ve kısa adı yalnız lider değiştirir.
      const tag = a.tag == null ? null : await cleanTag(tx, a.tag);
      if (tag !== null) {
        if (m.role !== "lider") throw new RuleError("OB003");
        if (await tagTaken(tx, tag, Number(m.oba_id))) throw new RuleError("OB015");
      }
      const name = a.name == null
        ? null
        : await cleanName(tx, str(a.name).trim());
      if (name !== null) {
        if (name.length < 3 || name.length > 20) throw new RuleError("OB008");
        if (m.role !== "lider") throw new RuleError("OB003");
        const [taken] = await tx`select 1 from public.obalar
                                 where lower(btrim(name)) = lower(${name})
                                   and id <> ${m.oba_id}`;
        if (taken) throw new RuleError("OB004");
      }
      await tx`update public.obalar set
                 name = coalesce(${name}, name),
                 tag = coalesce(${tag}, tag),
                 motto = coalesce(${f.motto}, motto),
                 join_mode = coalesce(${f.mode}, join_mode),
                 banner = coalesce(${f.banner}, banner),
                 min_power = coalesce(${f.minPower}::bigint, min_power),
                 rev = rev + 1
               where id = ${m.oba_id}`;
      return {};
    }

    case "oba_join": {
      const oba = id(a.oba, "OB006");
      if (await membership(tx, uid)) throw new RuleError("OB001");
      const [o] = await tx`select * from public.obalar where id = ${oba}`;
      if (!o) throw new RuleError("OB006");
      const [invited] = await tx`select 1 from public.oba_requests
        where oba_id = ${oba} and player_id = ${uid}
          and kind = 'davet' and status = 'bekliyor'`;
      if (invited) {
        await addMember(tx, oba, uid);
        return { status: "katildi" };
      }
      const [p] = await tx`select coalesce(war_power, 0) as pw from public.profiles
                           where id = ${uid}`;
      if (Number(p?.pw ?? 0) < Number(o.min_power)) throw new RuleError("OB011");
      if (o.join_mode === "davet") throw new RuleError("OB012");
      if (o.join_mode === "acik") {
        await addMember(tx, oba, uid);
        return { status: "katildi" };
      }
      const [open] = await tx`select 1 from public.oba_requests
        where oba_id = ${oba} and player_id = ${uid} and status = 'bekliyor'`;
      if (open) return { status: "bekliyor" };
      const [{ n }] = await tx`select count(*)::int as n from public.oba_requests
        where player_id = ${uid} and kind = 'basvuru' and status = 'bekliyor'`;
      if (n >= MAX_APPLICATIONS) throw new RuleError("OB009");
      await tx`insert into public.oba_requests (oba_id, player_id, kind, by_id)
               values (${oba}, ${uid}, 'basvuru', ${uid})`;
      await touch(tx, oba);
      return { status: "basvurdu" };
    }

    case "oba_answer": {
      const reqId = id(a.request, "OB010");
      const accept = a.accept === true;
      const [q] = await tx`select * from public.oba_requests where id = ${reqId} for update`;
      if (!q || q.status !== "bekliyor") throw new RuleError("OB010");
      const oba = Number(q.oba_id);
      const me = await membership(tx, uid);
      const staff = me?.oba_id === oba && STAFF.includes(me.role);
      const cancel = async () => {
        await tx`update public.oba_requests set status = 'iptal', updated_at = now()
                 where id = ${reqId}`;
        await touch(tx, oba);
        return { ok: false };
      };
      if (q.kind === "basvuru") {
        if (q.player_id === uid && !accept) return await cancel();
        if (!staff) throw new RuleError("OB003");
      } else {
        if (staff && !accept) return await cancel();
        if (q.player_id !== uid) throw new RuleError("OB003");
      }
      if (!accept) {
        await tx`update public.oba_requests set status = 'red', by_id = ${uid},
                   updated_at = now() where id = ${reqId}`;
        await touch(tx, oba);
        if (q.kind === "basvuru") await mailTo(tx, q.player_id, oba, "basvuru_red", uid);
        return { ok: false };
      }
      await tx`update public.oba_requests set status = 'kabul', by_id = ${uid},
                 updated_at = now() where id = ${reqId}`;
      await addMember(tx, oba, q.player_id);
      if (q.kind === "basvuru") await mailTo(tx, q.player_id, oba, "basvuru_kabul", uid);
      return { ok: true };
    }

    case "oba_invite": {
      const player = uuid(a.player, "OB008");
      const m = await staffOf(tx, uid);
      const [p] = await tx`select 1 from public.profiles where id = ${player}`;
      if (!p) throw new RuleError("OB008");
      if (!(await prologueDone(tx, player))) throw new RuleError("OB017");
      if (await membership(tx, player)) throw new RuleError("OB001");
      const [blocked] = await tx`select 1 from public.player_blocks
                                 where blocker = ${player} and blocked = ${uid}`;
      if (blocked) throw new RuleError("OB003");
      const [open] = await tx`select kind from public.oba_requests
        where oba_id = ${m.oba_id} and player_id = ${player} and status = 'bekliyor'`;
      if (open) {
        // Oyuncu zaten başvurmuşsa davet kabul sayılır.
        if (open.kind === "basvuru") await addMember(tx, m.oba_id, player);
        return {};
      }
      await tx`insert into public.oba_requests (oba_id, player_id, kind, by_id)
               values (${m.oba_id}, ${player}, 'davet', ${uid})`;
      await touch(tx, m.oba_id);
      await mailTo(tx, player, m.oba_id, "davet", uid);
      return {};
    }

    case "oba_leave": {
      if (!(await membership(tx, uid))) throw new RuleError("OB002");
      await removeMember(tx, uid, "boydan ayrıldı.");
      return {};
    }

    case "oba_kick": {
      const player = uuid(a.player, "OB008");
      const me = await membership(tx, uid);
      if (!me) throw new RuleError("OB002");
      const [t] = await tx`select role from public.oba_members
                           where player_id = ${player} and oba_id = ${me.oba_id}`;
      if (!t || player === uid) throw new RuleError("OB008");
      if (!(me.role === "lider" || (me.role === "yardimci" && t.role === "uye"))) {
        throw new RuleError("OB003");
      }
      await removeMember(tx, player, "boydan çıkarıldı.");
      await mailTo(tx, player, me.oba_id, "atildi", uid);
      return {};
    }

    case "oba_set_role": {
      const player = uuid(a.player, "OB008");
      const role = str(a.role);
      const me = await membership(tx, uid);
      if (!me) throw new RuleError("OB002");
      if (me.role !== "lider") throw new RuleError("OB003");
      if (player === uid || !["lider", "yardimci", "uye"].includes(role)) {
        throw new RuleError("OB008");
      }
      const oba = me.oba_id;
      const [t] = await tx`select 1 from public.oba_members
                           where player_id = ${player} and oba_id = ${oba}`;
      if (!t) throw new RuleError("OB008");
      await tx`select 1 from public.obalar where id = ${oba} for update`;
      if (role === "yardimci") {
        const [{ n }] = await tx`select count(*)::int as n from public.oba_members
          where oba_id = ${oba} and role = 'yardimci' and player_id <> ${player}`;
        if (n >= MAX_HELPERS) throw new RuleError("OB014");
      }
      if (role === "lider") {
        await tx`update public.oba_members set role = 'yardimci' where player_id = ${uid}`;
        await tx`update public.oba_members set role = 'lider' where player_id = ${player}`;
        await tx`update public.obalar set leader_id = ${player} where id = ${oba}`;
        await system(tx, oba, `${await nameOf(tx, player)} boyun yeni lideri.`);
      } else {
        await tx`update public.oba_members set role = ${role} where player_id = ${player}`;
        if (role === "yardimci") {
          await system(tx, oba, `${await nameOf(tx, player)} yardımcı oldu.`);
        }
      }
      await touch(tx, oba);
      return {};
    }

    case "oba_disband": {
      const me = await membership(tx, uid);
      if (!me) throw new RuleError("OB002");
      if (me.role !== "lider") throw new RuleError("OB003");
      const oba = me.oba_id;
      await tx`select 1 from public.obalar where id = ${oba} for update`;
      const members = await tx`select player_id from public.oba_members where oba_id = ${oba}`;
      for (const m of members) {
        await refundOffers(tx, m.player_id);
        if (m.player_id !== uid) await mailTo(tx, m.player_id, oba, "dagildi", uid);
      }
      await tx`delete from public.obalar where id = ${oba}`;
      return {};
    }

    case "oba_send_mail": {
      const m = await staffOf(tx, uid);
      const title = str(a.title).trim();
      const body = str(a.body).trim();
      if (body.length < 1 || body.length > 1000 || title.length > 60) {
        throw new RuleError("OB008");
      }
      const [{ n }] = await tx`select count(distinct created_at)::int as n from public.mail
        where sender_id = ${uid} and kind = 'oba' and data ->> 'event' = 'posta'
          and created_at > now() - interval '24 hours'`;
      if (n >= 5) throw new RuleError("OB014");
      const sender = await nameOf(tx, uid);
      const rows = await tx`insert into public.mail (player_id, kind, sender_id, data)
        select m.player_id, 'oba', ${uid}, jsonb_build_object(
          'oba_id', ${m.oba_id}::bigint, 'oba_name', o.name, 'event', 'posta',
          'title', ${title}::text, 'body', ${body}::text, 'sender_name', ${sender}::text)
        from public.oba_members m join public.obalar o on o.id = m.oba_id
        where m.oba_id = ${m.oba_id}
        returning id`;
      return { sent: rows.length };
    }

    // ------------------------------------------------------------ oba pazarı
    case "oba_offer_create": {
      const me = await membership(tx, uid);
      if (!me) throw new RuleError("OB002");
      const gk = str(a.give_kind);
      const wk = str(a.want_kind);
      const gid = gk === "akce" ? "" : str(a.give_id);
      const wid = wk === "akce" ? "" : str(a.want_id);
      const gq = num(a.give_qty);
      const wq = num(a.want_qty);
      const okQty = (q: number) => Number.isSafeInteger(q) && q >= 1 && q <= 1000000;
      if (!invValid(gk, gid) || !invValid(wk, wid) || (gk === wk && gid === wid) ||
        !okQty(gq) || !okQty(wq)) {
        throw new RuleError("OB008");
      }
      const [{ n }] = await tx`select count(*)::int as n from public.oba_offers
                               where seller_id = ${uid} and status = 'acik'`;
      if (n >= MAX_OFFERS) throw new RuleError("OB009");
      await invApply(tx, [{ player: uid, kind: gk, id: gid, qty: -gq }], action);
      const [f] = await tx`insert into public.oba_offers
          (oba_id, seller_id, give_kind, give_id, give_qty, want_kind, want_id, want_qty)
        values (${me.oba_id}, ${uid}, ${gk}, ${gid}, ${gq}, ${wk}, ${wid}, ${wq})
        returning id`;
      return { id: Number(f.id) };
    }

    case "oba_offer_cancel": {
      const offer = id(a.offer, "OB010");
      const [f] = await tx`select * from public.oba_offers where id = ${offer} for update`;
      if (!f || f.status !== "acik") throw new RuleError("OB010");
      if (f.seller_id !== uid) {
        const me = await membership(tx, uid);
        if (!(me?.oba_id === Number(f.oba_id) && STAFF.includes(me.role))) {
          throw new RuleError("OB003");
        }
      }
      await invApply(tx, [{
        player: f.seller_id,
        kind: f.give_kind,
        id: f.give_id,
        qty: Number(f.give_qty),
      }], action);
      await tx`update public.oba_offers set status = 'iptal', closed_at = now()
               where id = ${offer}`;
      return {};
    }

    case "oba_offer_buy": {
      const offer = id(a.offer, "OB010");
      const [f] = await tx`select * from public.oba_offers where id = ${offer} for update`;
      if (!f || f.status !== "acik") throw new RuleError("OB010");
      const me = await membership(tx, uid);
      if (me?.oba_id !== Number(f.oba_id)) throw new RuleError("OB002");
      if (f.seller_id === uid) throw new RuleError("OB008");
      const wq = Number(f.want_qty);
      await invApply(tx, [
        { player: uid, kind: f.want_kind, id: f.want_id, qty: -wq },
        { player: f.seller_id, kind: f.want_kind, id: f.want_id, qty: wq },
        { player: uid, kind: f.give_kind, id: f.give_id, qty: Number(f.give_qty) },
      ], action);
      await tx`update public.oba_offers set status = 'satildi', buyer_id = ${uid},
                 closed_at = now() where id = ${offer}`;
      await mailTo(tx, f.seller_id, Number(f.oba_id), "satis", uid, {
        buyer_name: await nameOf(tx, uid),
        give_kind: f.give_kind,
        give_id: f.give_id,
        give_qty: Number(f.give_qty),
        want_kind: f.want_kind,
        want_id: f.want_id,
        want_qty: wq,
      });
      return {};
    }

    // ------------------------------------------------------------ arkadaşlık
    case "friend_request": {
      const target = uuid(a.target, "FR002");
      if (target === uid) throw new RuleError("FR001");
      const [p] = await tx`select 1 from public.profiles where id = ${target}`;
      if (!p) throw new RuleError("FR002");
      const [f] = await tx`select * from public.friendships
        where least(requester, addressee) = least(${uid}::uuid, ${target}::uuid)
          and greatest(requester, addressee) = greatest(${uid}::uuid, ${target}::uuid)
        for update`;
      if (f) {
        if (f.status === "arkadas") return { status: "zaten" };
        if (f.status === "bekliyor" && f.requester === uid) return { status: "bekliyor" };
        if (f.status === "bekliyor") {
          // Karşı taraf zaten istemiş: kabul sayılır.
          if (await friendCount(tx, uid) >= MAX_FRIENDS ||
            await friendCount(tx, target) >= MAX_FRIENDS) {
            throw new RuleError("FR003");
          }
          await tx`update public.friendships set status = 'arkadas', ended_by = null,
                     updated_at = now() where id = ${f.id}`;
          return { status: "arkadas" };
        }
        if (f.ended_by === target &&
          new Date(f.updated_at).getTime() > Date.now() - 24 * 3600 * 1000) {
          throw new RuleError("FR005");
        }
      }
      if (await friendCount(tx, uid) >= MAX_FRIENDS) throw new RuleError("FR003");
      const [{ n }] = await tx`select count(*)::int as n from public.friendships
                               where requester = ${uid} and status = 'bekliyor'`;
      if (n >= MAX_PENDING) throw new RuleError("FR004");
      if (f) {
        await tx`update public.friendships
                 set requester = ${uid}, addressee = ${target}, status = 'bekliyor',
                     ended_by = null, created_at = now(), updated_at = now()
                 where id = ${f.id}`;
      } else {
        await tx`insert into public.friendships (requester, addressee)
                 values (${uid}, ${target})`;
      }
      return { status: "gonderildi" };
    }

    case "friend_answer": {
      const rowId = id(a.id, "bad_args");
      const accept = a.accept === true;
      const [f] = await tx`select * from public.friendships where id = ${rowId} for update`;
      if (!f || f.addressee !== uid || f.status !== "bekliyor") return { ok: false };
      if (accept) {
        if (await friendCount(tx, uid) >= MAX_FRIENDS ||
          await friendCount(tx, f.requester) >= MAX_FRIENDS) {
          throw new RuleError("FR003");
        }
        await tx`update public.friendships set status = 'arkadas', updated_at = now()
                 where id = ${rowId}`;
        return { ok: true };
      }
      await tx`update public.friendships set status = 'bitti', ended_by = ${uid},
                 updated_at = now() where id = ${rowId}`;
      return { ok: false };
    }

    case "friend_remove": {
      const other = uuid(a.other, "bad_args");
      await tx`update public.friendships
               set status = 'bitti', ended_by = ${uid}, updated_at = now()
               where least(requester, addressee) = least(${uid}::uuid, ${other}::uuid)
                 and greatest(requester, addressee) = greatest(${uid}::uuid, ${other}::uuid)
                 and status in ('bekliyor', 'arkadas')`;
      return {};
    }

    // ------------------------------------------------------------- engelleme
    case "block_player": {
      const target = uuid(a.target, "bad_args");
      if (target === uid) return {};
      await tx`insert into public.player_blocks (blocker, blocked)
               values (${uid}, ${target}) on conflict do nothing`;
      await tx`update public.friendships
               set status = 'bitti', ended_by = ${uid}, updated_at = now()
               where least(requester, addressee) = least(${uid}::uuid, ${target}::uuid)
                 and greatest(requester, addressee) = greatest(${uid}::uuid, ${target}::uuid)
                 and status in ('bekliyor', 'arkadas')`;
      // Aradaki açık meydan okuma/davetler kapanır.
      await tx`update public.battles set status = 'iptal', phase = null, ended_at = now()
               where phase = 'davet'
                 and ((player_a = ${uid} and player_b = ${target})
                   or (player_a = ${target} and player_b = ${uid}))`;
      return {};
    }

    case "unblock_player": {
      const target = uuid(a.target, "bad_args");
      await tx`delete from public.player_blocks
               where blocker = ${uid} and blocked = ${target}`;
      return {};
    }

    case "dm_mark_read": {
      const other = uuid(a.other, "bad_args");
      await tx`update public.private_messages set read_at = now()
               where recipient = ${uid} and sender = ${other} and read_at is null`;
      return {};
    }
  }
  throw new RuleError("unknown_action");
}
