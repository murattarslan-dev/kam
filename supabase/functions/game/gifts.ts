// Hediye kodları (Murat 24 Ara: videolarda verilecek kodlar, ör. TEPEGOZ111).
//
// Kodlar gift_codes tablosunda durur; yeni kod için uygulama ya da işlev
// güncellenmez, tabloya satır eklenir. Ödül biçimi TourPrize'dır, ör.
// {"heroes": {"tepegoz": 10}, "crystals": 50}. Her oyuncu bir kodu bir kez
// kullanır (gift_code_uses birincil anahtarı).

import { Core, Json, lockStates, RuleError, runCore, saveState, sql } from "./shared.ts";

// Kod tahmin etmeyi yavaşlatır: oyuncu başına 10 dakikada en çok 10 yanlış
// deneme. İşlev örneğinin belleğinde durur, kesin sınır değildir.
const WINDOW_MS = 10 * 60_000;
const MAX_WRONG = 10;
const wrong = new Map<string, number[]>();

const recentWrong = (uid: string, now: number) =>
  (wrong.get(uid) ?? []).filter((t) => now - t < WINDOW_MS);

function noteWrong(uid: string, now: number) {
  if (wrong.size > 5000) wrong.clear();
  wrong.set(uid, [...recentWrong(uid, now), now]);
}

/// "tepegöz 111" → "TEPEGOZ111": boşluk, tire, küçük harf ve Türkçe harf
/// farkı kodu bozmaz.
export function normalizeCode(v: unknown): string {
  if (typeof v !== "string") return "";
  return v.slice(0, 60)
    .replace(/[ıİ]/g, "i")
    .normalize("NFD")
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}

export async function redeemCode(
  k: Core,
  uid: string,
  a: Json,
  now: number,
): Promise<Json> {
  const code = normalizeCode(a.code);
  if (!code) throw new RuleError("bad_code");
  if (recentWrong(uid, now).length >= MAX_WRONG) throw new RuleError("too_many");

  return await sql.begin(async (tx) => {
    const st = (await lockStates(tx, [uid])).get(uid)!;
    const [g] = await tx`select prize,
        starts_at > now() as early,
        coalesce(ends_at <= now(), false) as late
      from public.gift_codes where code = ${code}`;
    // Başlamamış kod, varlığı sızmasın diye bilinmeyen kod gibi cevaplanır.
    if (!g || g.early) {
      noteWrong(uid, now);
      throw new RuleError("bad_code");
    }
    const used = await tx`insert into public.gift_code_uses (code, player_id)
      values (${code}, ${uid}) on conflict do nothing returning code`;
    if (!used.length) throw new RuleError("used");
    if (g.late) throw new RuleError("expired");
    const left = await tx`update public.gift_codes set uses = uses + 1
      where code = ${code} and (max_uses is null or uses < max_uses)
      returning code`;
    if (!left.length) throw new RuleError("finished");

    const out = runCore(k, st.data, "prize_grant", { prize: g.prize }, now);
    if (out.error) throw new RuleError(out.error);
    const rev = await saveState(tx, uid, out, st, "code_redeem");
    return { state: out.state, rev, result: out.result };
  });
}
