// Arkadaş daveti (Murat 24 Ara). Her oyuncunun kalıcı bir davet kodu var;
// yeni oyuncu bu kodu bir kez girer. Davet, davet edilen önsözü bitirip
// hesabını bağlayınca sayılır: hesaplar açılışta anonim ve otomatik
// kurulduğu için yalnız kod girmek sahte hesapla ödül toplamaya açık olurdu.
//
// Sayı saklanmaz, her istekte davet edilenlerin güncel durumundan
// hesaplanır. Silinen hesap davetiyle birlikte gider: hesap silip yeniden
// açmak sayıyı artırmaz. Ödül tablosu ve "bir kez alınır" kuralı
// kam_core'da (packages/kam_core/lib/src/invites.dart, invite_claim; davet
// edilenin hediyesi invite_gift).

import { Json, PROLOGUE_CHAPTERS, RuleError, sql, Tx } from "./shared.ts";

export const INVITE_ACTIONS = new Set(["invite_info", "invite_use"]);

/// kam_core invites.dart ile aynı: inviteChaptersNeeded, inviteWindowDays.
const CHAPTERS = PROLOGUE_CHAPTERS;
const WINDOW_DAYS = 7;

/// Birbirine karışan 0/O, 1/I/L yok.
const ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";
const CODE_LENGTH = 6;
const LIST = 100;

function newCode(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(CODE_LENGTH));
  return [...bytes].map((b) => ALPHABET[b % ALPHABET.length]).join("");
}

export async function inviteAction(
  uid: string,
  action: string,
  args: Record<string, unknown>,
  now: number,
): Promise<Json> {
  return await sql.begin(async (tx) => {
    if (action === "invite_use") await use(tx, uid, args.code, now);
    return await info(tx, uid, now);
  });
}

/// Sayılan davet: önsözü bitirmiş ve hesabını bağlamış oyuncular.
export async function inviteCount(tx: Tx, uid: string): Promise<number> {
  const [{ n }] = await tx`
    select count(*)::int as n from public.invites i
    join auth.users u on u.id = i.invitee
    join public.player_state s on s.player_id = i.invitee
    where i.inviter = ${uid} and u.is_anonymous is false
      and coalesce((s.data->'story'->>'done')::int, 0) >= ${CHAPTERS}`;
  return n;
}

/// Oyuncu bir davet kodu girmiş mi.
export async function hasInviter(tx: Tx, uid: string): Promise<boolean> {
  const [r] = await tx`select 1 from public.invites where invitee = ${uid}`;
  return !!r;
}

async function codeOf(tx: Tx, uid: string): Promise<string> {
  for (let i = 0; i < 8; i++) {
    const [r] = await tx`select code from public.invite_codes
                         where player_id = ${uid}`;
    if (r) return r.code as string;
    // Kod başkasında varsa satır yazılmaz, yeni kodla denenir.
    await tx`insert into public.invite_codes (player_id, code)
             values (${uid}, ${newCode()}) on conflict do nothing`;
  }
  throw new Error("davet kodu üretilemedi");
}

async function info(tx: Tx, uid: string, now: number): Promise<Json> {
  const code = await codeOf(tx, uid);
  const [mine] = await tx`select p.display_name from public.invites i
    join public.profiles p on p.id = i.inviter where i.invitee = ${uid}`;
  const [me] = await tx`select created_at from public.profiles where id = ${uid}`;
  const invited = await tx`
    select p.id, p.display_name,
           least(coalesce((s.data->'story'->>'done')::int, 0), ${CHAPTERS}::int) as chapters,
           u.is_anonymous is false as linked
    from public.invites i
    join public.profiles p on p.id = i.invitee
    join auth.users u on u.id = i.invitee
    left join public.player_state s on s.player_id = i.invitee
    where i.inviter = ${uid}
    order by i.created_at desc limit ${LIST}`;
  return {
    code,
    count: await inviteCount(tx, uid),
    inviter: mine?.display_name ?? null,
    can_use: !mine && isNew(me?.created_at, now),
    invited: invited.map((r) => ({
      id: r.id,
      name: r.display_name,
      chapters: r.chapters,
      linked: r.linked,
    })),
  };
}

function isNew(createdAt: unknown, now: number): boolean {
  const t = new Date(createdAt as string).getTime();
  return now - t < WINDOW_DAYS * 24 * 60 * 60 * 1000;
}

async function use(tx: Tx, uid: string, raw: unknown, now: number) {
  const code = (typeof raw === "string" ? raw : "").trim().toUpperCase();
  const [me] = await tx`select created_at from public.profiles where id = ${uid}`;
  if (!me || !isNew(me.created_at, now)) throw new RuleError("not_new");
  const [owner] = await tx`select c.player_id, p.created_at
    from public.invite_codes c join public.profiles p on p.id = c.player_id
    where c.code = ${code}`;
  if (!owner) throw new RuleError("bad_code");
  if (owner.player_id === uid) throw new RuleError("own_code");
  // Davet eden daha eski olmalı: iki arkadaş birbirini davet edemez.
  if (new Date(owner.created_at) >= new Date(me.created_at)) {
    throw new RuleError("not_new");
  }
  const done = await tx`insert into public.invites (invitee, inviter)
    values (${uid}, ${owner.player_id}) on conflict do nothing returning invitee`;
  if (!done.length) throw new RuleError("used");
}
