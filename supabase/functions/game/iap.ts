// Kristal satın alma (Murat 22 Ara: gerçek parayla yalnız kristal).
//
// Uygulama Google Play'in imzalı satın alma kaydını yollar; imza Play
// Console'daki lisans anahtarıyla (herkese açık RSA anahtarı) burada
// doğrulanır. Satın alma anahtarı purchases tablosunda tekildir: aynı
// kayıt ikinci kez kristal vermez. Uygulama, cevap gelince satın almayı
// Play'de tüketir; cevap gelmezse sonraki açılışta yeniden yollar.
//
// Play'de 3 gün içinde tüketilmeyen satın alma kendiliğinden iade edilir;
// bu yüzden reddedilen kayıtta oyuncunun parası yanmaz.

import { verifyPlaySignature } from "./iap_verify.ts";
import { Core, Json, lockStates, RuleError, runCore, saveState, sql } from "./shared.ts";

/// Play Console > Para kazanma kurulumu > Lisanslama anahtarı (gizli
/// değildir). Boşken satış kapalıdır: uygulama Kristal sekmesini göstermez.
const PLAY_KEY = "";

const PACKAGE = "com.murattarslan.kam";

export const IAP_ACTIONS = new Set(["iap_status", "iap_claim"]);

export async function iapAction(
  k: Core,
  uid: string,
  action: string,
  a: Json,
  now: number,
): Promise<Json> {
  if (action === "iap_status") return { result: { open: PLAY_KEY !== "" } };
  if (!PLAY_KEY) throw new RuleError("iap_closed");

  const data = typeof a.data === "string" ? a.data : "";
  const signature = typeof a.signature === "string" ? a.signature : "";
  if (!data || data.length > 4000 || !signature) throw new RuleError("bad_args");
  if (!await verifyPlaySignature(PLAY_KEY, data, signature)) {
    throw new RuleError("bad_signature");
  }
  const p = JSON.parse(data);
  if (p.packageName !== PACKAGE || !p.purchaseToken) throw new RuleError("bad_purchase");
  // 0: ödendi. Bekleyen (nakit vb.) satın alma ödenince yeniden gelir.
  if (p.purchaseState !== 0) throw new RuleError("pending");
  if (p.obfuscatedAccountId !== uid) throw new RuleError("other_account");
  const quantity = Math.max(1, Number(p.quantity ?? 1));

  return await sql.begin(async (tx) => {
    const st = (await lockStates(tx, [uid])).get(uid)!;
    const out = runCore(k, st.data, "iap_grant", {
      product: p.productId,
      quantity,
    }, now);
    if (out.error) throw new RuleError(out.error);
    const added = await tx`insert into public.purchases
        (token, player_id, product, quantity, crystals, order_id, purchased_at)
      values (${p.purchaseToken}, ${uid}, ${p.productId}, ${quantity},
        ${out.result.crystals}, ${p.orderId ?? ""},
        ${new Date(Number(p.purchaseTime ?? now))})
      on conflict (token) do nothing returning token`;
    if (!added.length) {
      // Daha önce verildi, cevap uygulamaya ulaşmamış: yalnız tüketilsin.
      return { state: st.data, rev: st.rev, result: { crystals: 0, already: true } };
    }
    const rev = await saveState(tx, uid, out, st.rev);
    return { state: out.state, rev, result: out.result };
  });
}
