// Telefon bildirimleri (Murat 24 Ara). Yalnız gerçek olaylar bildirilir:
// savaş çağrısı, turnuva maçı, arkadaşlık, boy haberi, boy ve özel sohbet.
// Oyuncu her türü Ayarlar'dan ayrı kapatır (player_state.settings.push_<tür>,
// yalnız false kapatır). Genel sohbetin bildirimi yoktur. Oyuncu şikâyeti
// yalnız denetçilere gider.
//
// Gönderim Firebase Cloud Messaging ile (proje kam-1a8ab). Hizmet hesabının
// anahtarı FCM_SERVICE_ACCOUNT gizli değerinde; yoksa bildirim gitmez, oyun
// etkilenmez. Zamanlı bildirimler push_queue'da bekler, pg_cron dakikada bir
// zamanı geleni bu işleve bildirir (cron_tick).

import { Core, Json, RuleError, sql, Tx } from "./shared.ts";

export const PUSH_ACTIONS = new Set([
  "push_register",
  "push_unregister",
  "push_chat",
]);

type Kind = "meydan" | "turnuva" | "arkadas" | "boy_haber" | "boy_sohbet" | "ozel" | "sikayet";
type Text = { tr: string; en: string };

type Note = {
  players: string[];
  kind: Kind;
  title: Text;
  body: Text;
  /// Dokununca açılacak yer (istemcide push_service.dart).
  data: Record<string, string>;
  /// Aynı etiketli yeni bildirim eskisinin yerine geçer.
  tag: string;
  /// Bu süre içinde ulaşmazsa hiç gösterilmez.
  ttl: number;
};

const same = (s: string): Text => ({ tr: s, en: s });

// ------------------------------------------------------------------ Firebase

type Account = { client_email: string; private_key: string; project_id: string };

function account(): Account | null {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    console.error("push: FCM_SERVICE_ACCOUNT okunamadı");
    return null;
  }
}

function b64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  return btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

let bearer = "";
let bearerUntil = 0;

/// Hizmet hesabıyla kısa ömürlü erişim jetonu (bir saat, bellekte tutulur).
async function accessToken(a: Account): Promise<string> {
  if (bearer && Date.now() < bearerUntil) return bearer;
  const iat = Math.floor(Date.now() / 1000);
  const claim = `${b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${
    b64url(JSON.stringify({
      iss: a.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat,
      exp: iat + 3600,
    }))
  }`;
  const der = Uint8Array.from(
    atob(a.private_key.replace(/-----[^-]+-----|\s+/g, "")),
    (c) => c.charCodeAt(0),
  );
  const alg = { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" };
  const key = await crypto.subtle.importKey("pkcs8", der, alg, false, ["sign"]);
  const sig = await crypto.subtle.sign(alg, key, new TextEncoder().encode(claim));
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${claim}.${b64url(new Uint8Array(sig))}`,
    }),
  });
  if (!res.ok) throw new Error(`fcm jetonu ${res.status} ${await res.text()}`);
  bearer = (await res.json()).access_token;
  bearerUntil = Date.now() + 50 * 60_000;
  return bearer;
}

/// Android'de savaş çağrısı ve turnuva ayrı, öne çıkan kanalda.
const urgent = (k: Kind) => k === "meydan" || k === "turnuva";

function cut(s: string, n: number): string {
  const c = [...s];
  return c.length > n ? `${c.slice(0, n - 1).join("")}…` : s;
}

export function fcmMessage(token: string, lang: string, n: Note, now: number): Json {
  const l = lang === "tr" ? "tr" : "en";
  return {
    message: {
      token,
      notification: { title: cut(n.title[l], 60), body: cut(n.body[l], 180) },
      data: n.data,
      android: {
        priority: "HIGH",
        ttl: `${n.ttl}s`,
        notification: {
          tag: n.tag,
          channel_id: urgent(n.kind) ? "kam_cagri" : "kam_haber",
        },
      },
      apns: {
        headers: {
          "apns-expiration": String(Math.floor(now / 1000) + n.ttl),
          "apns-collapse-id": n.tag.slice(0, 64),
        },
        payload: { aps: { sound: "default" } },
      },
    },
  };
}

async function deliver(n: Note) {
  const a = account();
  if (!a || !n.players.length) return;
  const rows = await sql`
    select t.token, coalesce(s.data->'settings'->>'locale', t.lang) as lang
    from public.push_tokens t
    left join public.player_state s on s.player_id = t.player_id
    where t.player_id in ${sql(n.players)}
      and coalesce(s.data->'settings'->>${`push_${n.kind}`}::text, 'true') <> 'false'`;
  if (!rows.length) return;
  const auth = await accessToken(a);
  const now = Date.now();
  await Promise.all(rows.map(async (r) => {
    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${a.project_id}/messages:send`,
      {
        method: "POST",
        headers: { Authorization: `Bearer ${auth}`, "Content-Type": "application/json" },
        body: JSON.stringify(fcmMessage(r.token, r.lang, n, now)),
      },
    );
    if (res.ok) return;
    const text = await res.text();
    // Uygulama silinmiş ya da jeton yenilenmiş.
    if (res.status === 404 || text.includes("UNREGISTERED")) {
      await sql`delete from public.push_tokens where token = ${r.token}`;
    } else {
      console.error("push", res.status, text.slice(0, 300));
    }
  }));
}

/// Gönderim anahtarını sınar; yalnız sonucu söyler, değeri asla. Kimseye
/// bildirim gitmez (uydurma jeton, validate_only).
async function checkAccount(): Promise<Json> {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) {
    return {
      step: "yok",
      names: Object.keys(Deno.env.toObject()).filter((n) => /FCM|SERVICE_ACC|FIREBASE/i.test(n)),
    };
  }
  let a: Account;
  try {
    a = JSON.parse(raw);
  } catch {
    return { step: "json", length: raw.length };
  }
  const missing = ["client_email", "private_key", "project_id"]
    .filter((f) => !(a as Json)[f]);
  if (missing.length) return { step: "alan", missing };
  bearer = "";
  let auth: string;
  try {
    auth = await accessToken(a);
  } catch (e) {
    // Google'ın hata metni ya da çözümleme hatası; anahtarı içermez.
    return { step: "jeton", error: String(e).slice(0, 200) };
  }
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${a.project_id}/messages:send`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${auth}`, "Content-Type": "application/json" },
      body: JSON.stringify({ validate_only: true, message: { token: "deneme" } }),
    },
  );
  const text = await res.text();
  // Yetki tamsa Firebase yalnız uydurma jetona itiraz eder.
  return { step: res.status === 400 ? "tamam" : "gonderim", status: res.status, text: text.slice(0, 200) };
}

/// Yanıtı bekletmeden arka planda çalıştırır; hata oyunu etkilemez.
export function later(work: Promise<unknown>) {
  const safe = work.catch((e) => console.error("push", e));
  // deno-lint-ignore no-explicit-any
  (globalThis as any).EdgeRuntime?.waitUntil?.(safe);
}

/// Sıklık sınırı: bu oyuncuya bu anahtarla son [seconds] içinde bildirim
/// gittiyse false. [ref] verilirse aynı kayıt ikinci kez bildirilmez.
async function allow(
  player: string,
  key: string,
  seconds: number,
  ref = 0,
): Promise<boolean> {
  const done = await sql`insert into public.push_log (player_id, key, ref)
    values (${player}, ${key}, ${ref})
    on conflict (player_id, key) do update set at = now(), ref = excluded.ref
    where push_log.at < now() - ${`${seconds} seconds`}::interval
      and (excluded.ref = 0 or excluded.ref > push_log.ref)
    returning player_id`;
  return done.length > 0;
}

async function allowed(players: string[], key: string, seconds: number, ref = 0) {
  const ok = await Promise.all(players.map((p) => allow(p, key, seconds, ref)));
  return players.filter((_, i) => ok[i]);
}

async function nameOf(player: string): Promise<string> {
  const [p] = await sql`select display_name from public.profiles where id = ${player}`;
  return (p?.display_name as string | null) ?? "?";
}

// ---------------------------------------------------------------- eylemler

export async function pushAction(uid: string, action: string, a: Json): Promise<Json> {
  if (action === "push_chat") {
    later(chatNote(uid, a));
    return {};
  }
  const token = typeof a.token === "string" ? a.token : "";
  if (token.length < 20 || token.length > 4096) throw new RuleError("bad_args");
  if (action === "push_unregister") {
    await sql`delete from public.push_tokens
              where token = ${token} and player_id = ${uid}`;
    return {};
  }
  const platform = a.platform === "ios" ? "ios" : "android";
  const lang = a.lang === "tr" ? "tr" : "en";
  // Telefonda hesap değişince jeton yeni hesaba geçer.
  await sql`insert into public.push_tokens (token, player_id, platform, lang)
    values (${token}, ${uid}, ${platform}, ${lang})
    on conflict (token) do update set player_id = excluded.player_id,
      platform = excluded.platform, lang = excluded.lang, updated_at = now()`;
  return {};
}

/// Oyuncuya bildirim ulaşabilir mi (çevrimdışı rakibi savaşa çağırmak için).
export async function reachable(tx: Tx, player: string): Promise<boolean> {
  const [r] = await tx`select 1 from public.push_tokens t
    left join public.player_state s on s.player_id = t.player_id
    where t.player_id = ${player}
      and coalesce(s.data->'settings'->>'push_meydan', 'true') <> 'false' limit 1`;
  return !!r;
}

const STICKER = /^:stk:[a-z]+_\d+:$/;

function chatText(body: string): Text {
  return STICKER.test(body.trim())
    ? { tr: "Çıkartma gönderdi", en: "Sent a sticker" }
    : same(body);
}

/// Sohbet mesajını istemci doğrudan tabloya yazar, sonra bildirimini burada
/// ister. Metin ve alıcı mesajın kendisinden okunur.
async function chatNote(uid: string, a: Json) {
  const id = Number(a.id);
  if (!Number.isSafeInteger(id) || id <= 0) return;
  if (a.kind === "ozel") {
    const [m] = await sql`select recipient, body from public.private_messages
      where id = ${id} and sender = ${uid} and read_at is null
        and created_at > now() - interval '2 minutes'`;
    if (!m) return;
    const players = await allowed([m.recipient], `ozel:${uid}`, 25, id);
    if (!players.length) return;
    const name = await nameOf(uid);
    await deliver({
      players,
      kind: "ozel",
      title: same(name),
      body: chatText(m.body),
      data: { open: "ozel", peer: uid, name },
      tag: `ozel-${uid}`,
      ttl: 24 * 3600,
    });
  } else if (a.kind === "boy") {
    const [m] = await sql`select m.oba_id, m.sender_name, m.body, o.name
      from public.oba_messages m join public.obalar o on o.id = m.oba_id
      where m.id = ${id} and m.player_id = ${uid} and m.kind = 'mesaj'
        and m.created_at > now() - interval '2 minutes'`;
    if (!m) return;
    const rows = await sql`select x.player_id from public.oba_members x
      where x.oba_id = ${m.oba_id} and x.player_id <> ${uid}
        and exists (select 1 from public.push_tokens t where t.player_id = x.player_id)
        and not exists (select 1 from public.player_blocks b
                        where b.blocker = x.player_id and b.blocked = ${uid})`;
    // Kalabalık sohbet telefonu susturmasın: oyuncu başına 10 dakikada bir.
    const players = await allowed(rows.map((r) => r.player_id), "boy_sohbet", 600, id);
    const t = chatText(m.body);
    await deliver({
      players,
      kind: "boy_sohbet",
      title: same(m.name),
      body: { tr: `${m.sender_name}: ${t.tr}`, en: `${m.sender_name}: ${t.en}` },
      data: { open: "boy_sohbet" },
      tag: "boy-sohbet",
      ttl: 6 * 3600,
    });
  }
}

/// Başarılı eylemden sonra karşı tarafa giden bildirim (varsa).
export async function pushAfter(
  uid: string,
  action: string,
  a: Json,
  result: Json,
) {
  const HOUR = 3600;
  const friend = async (player: string, tr: string, en: string) => {
    const players = await allowed([player], `arkadas:${uid}`, HOUR);
    if (!players.length) return;
    const n = await nameOf(uid);
    await deliver({
      players,
      kind: "arkadas",
      title: same(n),
      body: { tr, en },
      data: { open: "arkadas" },
      tag: `arkadas-${uid}`,
      ttl: 72 * HOUR,
    });
  };
  const clan = async (
    players: string[],
    title: string,
    body: Text,
    open: string,
    tag: string,
  ) =>
    await deliver({
      players,
      kind: "boy_haber",
      title: same(title),
      body,
      data: { open },
      tag,
      ttl: 72 * HOUR,
    });

  switch (action) {
    case "pvp_challenge":
    case "pvp_invite": {
      const players = await allowed([a.target], `meydan:${uid}`, 25);
      if (!players.length) return;
      const n = await nameOf(uid);
      const pvp = action === "pvp_challenge";
      return await deliver({
        players,
        kind: "meydan",
        title: pvp
          ? { tr: "Meydan okuma!", en: "Challenge!" }
          : { tr: "Dostluk maçı daveti", en: "Friendly match invite" },
        body: pvp
          ? { tr: `${n} sana meydan okuyor, seni bekliyor.`, en: `${n} challenges you and is waiting.` }
          : { tr: `${n} seni dostluk maçına çağırıyor.`, en: `${n} invites you to a friendly match.` },
        data: { open: "meydan" },
        tag: "meydan",
        ttl: Number(result?.ttl) || 30,
      });
    }
    case "friend_request":
      if (result?.status === "gonderildi") {
        return await friend(a.target, "Seninle arkadaş olmak istiyor.", "Wants to be your friend.");
      }
      if (result?.status === "arkadas") {
        return await friend(a.target, "Arkadaşlık isteğini kabul etti.", "Accepted your friend request.");
      }
      return;
    case "friend_answer": {
      if (!result?.ok) return;
      const [f] = await sql`select requester from public.friendships
                            where id = ${Number(a.id)} and addressee = ${uid}`;
      if (!f) return;
      return await friend(
        f.requester,
        "Arkadaşlık isteğini kabul etti.",
        "Accepted your friend request.",
      );
    }
    case "oba_invite": {
      const [q] = await sql`select o.name from public.oba_requests r
        join public.obalar o on o.id = r.oba_id
        where r.player_id = ${a.player} and r.by_id = ${uid}
          and r.kind = 'davet' and r.status = 'bekliyor'
        order by r.id desc limit 1`;
      if (!q) return;
      const players = await allowed([a.player], `boy_davet:${uid}`, HOUR);
      return await clan(players, q.name, {
        tr: `${await nameOf(uid)} seni boyuna çağırıyor.`,
        en: `${await nameOf(uid)} invites you to the clan.`,
      }, "boy", "boy-davet");
    }
    case "oba_join": {
      if (result?.status !== "basvurdu") return;
      const staff = await sql`select m.player_id, o.name from public.oba_members m
        join public.obalar o on o.id = m.oba_id
        where m.oba_id = ${Number(a.oba)} and m.role in ('lider', 'yardimci')`;
      if (!staff.length) return;
      const players = await allowed(staff.map((s) => s.player_id), `boy_basvuru:${uid}`, HOUR);
      const n = await nameOf(uid);
      return await clan(players, staff[0].name, {
        tr: `${n} boya katılmak istiyor.`,
        en: `${n} wants to join the clan.`,
      }, "boy", "boy-basvuru");
    }
    case "oba_answer": {
      if (!result?.ok) return;
      const [q] = await sql`select r.player_id, o.name from public.oba_requests r
        join public.obalar o on o.id = r.oba_id
        where r.id = ${Number(a.request)} and r.kind = 'basvuru' and r.status = 'kabul'`;
      if (!q) return;
      return await clan([q.player_id], q.name, {
        tr: "Başvurun kabul edildi, boya katıldın.",
        en: "Your request was accepted. You joined the clan.",
      }, "boy", "boy-basvuru");
    }
    case "oba_send_mail": {
      const rows = await sql`select m.player_id, o.name from public.oba_members m
        join public.obalar o on o.id = m.oba_id
        where m.oba_id = (select oba_id from public.oba_members where player_id = ${uid})
          and m.player_id <> ${uid}`;
      if (!rows.length) return;
      const title = String(a.title ?? "").trim();
      return await clan(
        rows.map((r) => r.player_id),
        rows[0].name,
        same(title || String(a.body ?? "").trim()),
        "posta",
        "boy-posta",
      );
    }
    case "oba_offer_buy": {
      const [f] = await sql`select f.seller_id, o.name from public.oba_offers f
        join public.obalar o on o.id = f.oba_id
        where f.id = ${Number(a.offer)} and f.buyer_id = ${uid}`;
      if (!f) return;
      const n = await nameOf(uid);
      return await clan([f.seller_id], f.name, {
        tr: `${n} boy pazarındaki teklifini aldı.`,
        en: `${n} took your clan market offer.`,
      }, "posta", "boy-pazar");
    }
  }
}

// --------------------------------------------------------- turnuva hatırlatma

/// Final maçı hatırlatmaları: açılıştan 1 saat önce ve açılışta. Yazılamazsa
/// turnuva etkilenmez.
export async function remindLeg(
  tx: Tx,
  e: Json,
  round: number,
  leg: number,
  opens: number | null,
  players: (string | null)[],
  now: number,
) {
  // Rakipsiz (bay) maç oynanmaz.
  if (opens == null || players.length !== 2 || !players[0] || !players[1]) return;
  try {
    await tx.savepoint(async (sp) => {
      for (const [stage, due] of [["once", opens - 3600_000], ["acildi", opens]] as const) {
        if (due < now) continue;
        for (const p of players as string[]) {
          await sp`insert into public.push_queue (player_id, key, due_at, data)
            values (${p}, ${`turnuva:${e.id}:${round}-${leg}:${stage}`},
                    ${new Date(due).toISOString()},
                    ${sp.json({
                      event: e.id,
                      name: e.config?.name ?? null,
                      round,
                      leg,
                      stage,
                      wait: Number(e.config?.copy_after_min ?? 10),
                    })})
            on conflict (player_id, key) do nothing`;
        }
      }
    });
  } catch (err) {
    console.error("turnuva hatırlatma", err);
  }
}

const ROUNDS: Text[] = [
  { tr: "Çeyrek final", en: "Quarterfinal" },
  { tr: "Yarı final", en: "Semifinal" },
  { tr: "Büyük final", en: "Grand final" },
];

const REASONS: Record<string, Text> = {
  kufur: { tr: "Küfür / hakaret", en: "Swearing / insults" },
  taciz: { tr: "Taciz", en: "Harassment" },
  hile: { tr: "Hile", en: "Cheating" },
  uygunsuz_ad: { tr: "Uygunsuz ad ya da resim", en: "Inappropriate name or picture" },
  diger: { tr: "Diğer", en: "Other" },
};

/// Yeni şikâyet (kuyruğa veritabanı yazar: report_notify).
async function reportNote(player: string, id: number) {
  const [r] = await sql`select r.reason, r.message_body, p.display_name as name
    from public.player_reports r join public.profiles p on p.id = r.reported
    where r.id = ${id} and r.handled_at is null`;
  if (!r) return;
  const reason = REASONS[r.reason] ?? REASONS.diger;
  const said = r.message_body ? chatText(r.message_body) : null;
  const line = (l: "tr" | "en") => `${r.name}: ${reason[l]}${said ? ` · "${said[l]}"` : ""}`;
  await deliver({
    players: [player],
    kind: "sikayet",
    title: { tr: "Yeni şikâyet", en: "New report" },
    body: { tr: line("tr"), en: line("en") },
    data: { open: "denetim" },
    tag: "sikayet",
    ttl: 72 * 3600,
  });
}

async function sendDue() {
  const due = await sql`delete from public.push_queue where due_at <= now()
                        returning player_id, due_at, data`;
  for (const r of due) {
    const d = r.data;
    if (d.kind === "sikayet") {
      await reportNote(r.player_id, Number(d.report))
        .catch((e) => console.error("push", e));
      continue;
    }
    // Geç kalan hatırlatma yanıltır.
    if (Date.now() - new Date(r.due_at).getTime() > 20 * 60_000) continue;
    const [open] = await sql`select 1 from public.tournament_bracket
      where event_id = ${d.event} and round = ${d.round} and leg = ${d.leg}
        and decided_by is null
        and (player_a = ${r.player_id} or player_b = ${r.player_id})`;
    if (!open) continue;
    const round = ROUNDS[d.round - 1];
    const now = d.stage === "acildi";
    await deliver({
      players: [r.player_id],
      kind: "turnuva",
      title: { tr: d.name?.tr ?? "Turnuva", en: d.name?.en ?? "Tournament" },
      body: now
        ? {
          tr: `${round.tr} maçın başladı. ${d.wait} dakika içinde gelmezsen yerine bot oynar.`,
          en: `Your ${round.en.toLowerCase()} match is open. If you are not there in ${d.wait} minutes, a bot plays for you.`,
        }
        : {
          tr: `${round.tr} maçın 1 saat sonra.`,
          en: `Your ${round.en.toLowerCase()} match is in 1 hour.`,
        },
      data: { open: "turnuva" },
      tag: "turnuva",
      ttl: now ? d.wait * 60 : 3000,
    });
  }
}

async function isCron(key: string): Promise<boolean> {
  const [s] = await sql`select 1 from public.app_secrets
                        where name = 'cron' and value = ${key}`;
  return !!s;
}

/// Gönderim anahtarı sınaması; cronTick ile aynı anahtarı ister.
export async function pushCheck(key: string): Promise<Json | null> {
  return await isCron(key) ? await checkAccount() : null;
}

/// pg_cron'un çağrısı: anahtar app_secrets'ta. Lig bitince final ağacı da
/// oyunu kimse açmasa bile ilerler.
export async function cronTick(
  key: string,
  k: () => Promise<Core>,
  tick: (k: Core, now: number) => Promise<void>,
): Promise<boolean> {
  if (!await isCron(key)) return false;
  await tick(await k(), Date.now());
  await sendDue();
  await sql`delete from public.push_log where at < now() - interval '7 days'`;
  return true;
}
