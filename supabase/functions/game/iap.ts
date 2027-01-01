// Kristal satın alma (Murat 22 Ara: gerçek parayla yalnız kristal).
//
// Uygulama Google Play'in imzalı satın alma kaydını yollar; imza Play
// Console'daki lisans anahtarıyla (herkese açık RSA anahtarı) burada
// doğrulanır. Satın alma anahtarı purchases.receipt_id'de tekildir: aynı
// kayıt ikinci kez kristal vermez. Uygulama, cevap gelince satın almayı
// Play'de tüketir; cevap gelmezse sonraki açılışta yeniden yollar.
//
// iPhone'da kayıt Apple'ın imzaladığı JWS'tir (iap_apple.ts). TestFlight ve
// App Store incelemesi "Sandbox" kaydı yollar: para alınmaz.
//
// Betada satış ekranını, Android'de de iPhone'da da, yalnız iap_access
// tablosundaki oyuncular görür (Murat 1 Ocak). Ücretsiz Sandbox alımı izinsiz
// oyuncuya kristal vermez, izinlide günlük sınırı vardır. Parası alınmış kayıt
// (Play, App Store Production) izne bakılmadan kristal verir.
//
// Oyun mağazalarda herkese açılırken: iap_status herkese açılmalı, Apple'ın
// inceleme ekibinin Sandbox alımı da kristal verebilmeli.
//
// Play'de 3 gün içinde tüketilmeyen satın alma kendiliğinden iade edilir;
// bu yüzden reddedilen kayıtta oyuncunun parası yanmaz.

import { readAppleTransaction } from "./iap_apple.ts";
import { verifyPlaySignature } from "./iap_verify.ts";
import { Core, Json, lockStates, RuleError, runCore, saveState, sql, type Tx } from "./shared.ts";

/// Play Console > Para kazanma kurulumu > Lisanslama anahtarı (gizli
/// değildir). Boşken satış kapalıdır. Satış, Play'de ürünler de açılınca görünür.
const PLAY_KEY =
  "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAm9d6goFd7rjgMItfJlLVDx+2bB4nJoOAPONL37F/5jAoWGPSfv5braDfyAxmnFH3JPTfZSGWk5gHXlEyvOPSh0PUE05DlUx8amSb0iaLB8ZZ2xwzp+vBIleMjkgsCWBBkl94zx5sKyL2ybkuVyYH17mGvOoiZNvhBxV3VEbe/IOgdKwfc5DQ6RzZ5MuuFMPekmeNILDZ5x1vQ/2cqZFgOkEwcOdNqCb+bGL8Ifb3U/ue0vAMwVzZpsLu1+7EvGsaAdjY9MMnG3Q86/1MU4khEyS49lFknlrakJsn6xA7mVOz8b8HiHFJLUK2qfVyDFcaHKDxXeXVI/omzgjJqCO/VQIDAQAB";

const PACKAGE = "com.murattarslan.kam";

/// Ücretsiz App Store deneme alımı, oyuncu başına 24 saatte.
const SANDBOX_PER_DAY = 5;

interface Purchase {
  store: "google" | "apple";
  product: string;
  quantity: number;
  /// purchases.receipt_id: tekil.
  receipt: string;
  sandbox: boolean;
}

export const IAP_ACTIONS = new Set(["iap_status", "iap_claim"]);

async function readPlay(uid: string, a: Json): Promise<Purchase> {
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
  return {
    store: "google",
    product: p.productId,
    quantity: Math.max(1, Number(p.quantity ?? 1)),
    receipt: p.purchaseToken,
    sandbox: false,
  };
}

async function readApple(uid: string, a: Json): Promise<Purchase> {
  const jws = typeof a.data === "string" ? a.data : "";
  // Üç sertifika başlıkta geldiği için Play kaydından uzundur.
  if (!jws || jws.length > 20000) throw new RuleError("bad_args");
  const t = await readAppleTransaction(jws);
  if (!t) throw new RuleError("bad_signature");
  const sandbox = t.environment === "Sandbox";
  if (
    t.bundleId !== PACKAGE || !t.transactionId || t.type !== "Consumable" ||
    (!sandbox && t.environment !== "Production")
  ) throw new RuleError("bad_purchase");
  // Apple parayı geri vermiş.
  if (t.revocationDate) throw new RuleError("refunded");
  if (t.appAccountToken?.toLowerCase() !== uid) throw new RuleError("other_account");
  return {
    store: "apple",
    product: t.productId,
    quantity: Math.max(1, Number(t.quantity ?? 1)),
    receipt: (sandbox ? "sandbox:" : "") + t.transactionId,
    sandbox,
  };
}

/// Satış bu oyuncuya açık mı?
async function hasAccess(db: typeof sql | Tx, uid: string): Promise<boolean> {
  const rows = await db`select 1 from public.iap_access where player_id = ${uid}`;
  return rows.length > 0;
}

export async function iapAction(
  k: Core,
  uid: string,
  action: string,
  a: Json,
  now: number,
): Promise<Json> {
  const apple = a.store === "apple";
  if (action === "iap_status") {
    const ready = apple || PLAY_KEY !== "";
    return { result: { open: ready && await hasAccess(sql, uid) } };
  }
  const p = apple ? await readApple(uid, a) : await readPlay(uid, a);

  return await sql.begin(async (tx) => {
    // Uygulama bu kodda ücretsiz alımı kapatır, her açılışta yeniden sormaz.
    if (p.sandbox && !await hasAccess(tx, uid)) throw new RuleError("sandbox_limit");
    const st = (await lockStates(tx, [uid])).get(uid)!;
    const out = runCore(k, st.data, "iap_grant", {
      product: p.product,
      quantity: p.quantity,
    }, now);
    if (out.error) throw new RuleError(out.error);
    // Satır eklenince purchases_mail tetikleyicisi alındı postasını yazar.
    const added = await tx`insert into public.purchases
        (player_id, store, product_id, receipt_id)
      values (${uid}, ${p.store}, ${p.product}, ${p.receipt})
      on conflict (receipt_id) do nothing returning id`;
    if (!added.length) {
      // Daha önce verildi, cevap uygulamaya ulaşmamış: yalnız tüketilsin.
      return { state: st.data, rev: st.rev, result: { crystals: 0, already: true } };
    }
    if (p.sandbox) {
      const [{ n }] = await tx`select count(*)::int as n from public.purchases
        where player_id = ${uid} and receipt_id like 'sandbox:%'
          and created_at > now() - interval '1 day'`;
      // Hata satırı da geri alır; uygulama kaydı kapatır.
      if (n > SANDBOX_PER_DAY) throw new RuleError("sandbox_limit");
    }
    const rev = await saveState(tx, uid, out, st, "iap_claim");
    return { state: out.state, rev, result: out.result };
  });
}
