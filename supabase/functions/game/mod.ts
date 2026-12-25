// Sohbet denetimi (Murat 25 Ara): şikâyetleri inceleme ve susturma. Yalnız
// moderators tablosundaki hesaplar çağırabilir. Küfür sansürü ve susturulanın
// yazamaması veritabanında (migrations/20261225070000_chat_moderation.sql).

import { Json, RuleError, sql, Tx } from "./shared.ts";

export const MOD_ACTIONS = new Set(["mod_list", "mod_mute", "mod_unmute", "mod_close"]);

/// Susturma süreleri (saat). Süresiz susturma çok uzak bir tarihtir.
const HOURS = [1, 24, 24 * 7, 24 * 365 * 100];
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export async function modAction(uid: string, action: string, a: Json): Promise<Json> {
  const [mod] = await sql`select 1 from public.moderators where player_id = ${uid}`;
  if (!mod) throw new RuleError("forbidden");
  if (action !== "mod_list") {
    const player = typeof a.player === "string" ? a.player : "";
    if (!UUID.test(player)) throw new RuleError("bad_args");
    await sql.begin(async (tx) => {
      if (action === "mod_unmute") {
        await tx`delete from public.chat_mutes where player_id = ${player}`;
        return;
      }
      if (action === "mod_mute") {
        const hours = Number(a.hours);
        if (!HOURS.includes(hours) || player === uid) throw new RuleError("bad_args");
        const [p] = await tx`select 1 from public.profiles where id = ${player}`;
        if (!p) throw new RuleError("bad_args");
        await tx`insert into public.chat_mutes (player_id, until, muted_by)
          values (${player}, now() + make_interval(hours => ${hours}::int), ${uid})
          on conflict (player_id) do update set until = excluded.until,
            muted_by = excluded.muted_by, created_at = now()`;
      }
      await closeReports(tx, player, a.upto);
    });
  }
  return await list();
}

/// Oyuncunun açık şikâyetleri kapanır. [upto]: denetçinin ekranında gördüğü
/// son şikâyet; sonradan gelen açık kalır.
async function closeReports(tx: Tx, player: string, upto: unknown) {
  const id = Number(upto);
  if (!Number.isSafeInteger(id) || id <= 0) return;
  await tx`update public.player_reports set handled_at = now()
    where reported = ${player} and handled_at is null and id <= ${id}`;
}

async function list(): Promise<Json> {
  const reports = await sql`
    select r.id, r.reported, p.display_name as name, q.display_name as by_name,
           r.reason, r.context, r.message_body, r.note, r.created_at
    from public.player_reports r
    join public.profiles p on p.id = r.reported
    join public.profiles q on q.id = r.reporter
    where r.handled_at is null order by r.id desc limit 200`;
  const mutes = await sql`
    select m.player_id, p.display_name as name, m.until
    from public.chat_mutes m join public.profiles p on p.id = m.player_id
    where m.until > now() order by m.created_at desc limit 200`;
  return {
    reports: reports.map((r) => ({ ...r, id: Number(r.id) })),
    mutes: mutes.map((m) => ({ ...m })),
  };
}
