// Beta takibi: uygulama hataları ve geri bildirimler client_reports
// tablosuna yazılır. Oyuncu başına saatte en çok 20 kayıt.

import { Json, RuleError, sql } from "./shared.ts";

const KINDS = ["hata", "geri_bildirim"];
const PER_HOUR = 20;

const text = (v: unknown, max: number) =>
  typeof v === "string" ? v.replaceAll("\u0000", "").trim().slice(0, max) : "";

export async function clientReport(uid: string, a: Json): Promise<Json> {
  const message = text(a.message, 2000);
  if (!KINDS.includes(a.kind) || !message) throw new RuleError("bad_args");
  const [{ n }] = await sql`select count(*)::int as n from public.client_reports
    where player_id = ${uid} and created_at > now() - interval '1 hour'`;
  if (n >= PER_HOUR) throw new RuleError("too_many");
  await sql`insert into public.client_reports
      (player_id, kind, message, detail, version, platform)
    values (${uid}, ${a.kind}, ${message}, ${text(a.detail, 6000)},
      ${text(a.version, 60)}, ${text(a.platform, 60)})`;
  return {};
}
