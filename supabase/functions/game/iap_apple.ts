// App Store satın alma kaydı (StoreKit 2): Apple'ın imzaladığı JWS.
//
// Başlıktaki sertifika zinciri (oyuncu sertifikası, ara, kök) Apple Root CA
// G3'e bağlanır; kök, parmak iziyle sabittir. Ara ve uç sertifikada Apple'ın
// App Store imzasına ayırdığı işaretler aranır: aynı kökten başka işler için
// de sertifika çıkar. Kaynak: Apple app-store-server-library, çevrimiçi
// iptal sorgusu olmadan.

import "npm:reflect-metadata@0.2.2";
import { X509Certificate } from "npm:@peculiar/x509@1.14.3";

const ROOT_SHA256 = "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179";
const LEAF_OID = "1.2.840.113635.100.6.11.1";
const INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";

export interface AppleTransaction {
  transactionId: string;
  bundleId: string;
  productId: string;
  quantity?: number;
  appAccountToken?: string;
  environment: string;
  type: string;
  signedDate: number;
  revocationDate?: number;
}

function bytes(b64url: string): Uint8Array<ArrayBuffer> {
  const b = atob(b64url.replace(/-/g, "+").replace(/_/g, "/"));
  return Uint8Array.from(b, (c) => c.charCodeAt(0));
}

const json = (part: string) => JSON.parse(new TextDecoder().decode(bytes(part)));

const hex = (b: ArrayBuffer) =>
  [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

/// Kayıt gerçekten Apple'dansa içeriği, değilse null. [root] yalnız testte
/// değişir.
export async function readAppleTransaction(
  jws: string,
  root = ROOT_SHA256,
): Promise<AppleTransaction | null> {
  try {
    const [head, body, sig, ...rest] = jws.split(".");
    if (!sig || rest.length) return null;
    const { alg, x5c } = json(head);
    if (alg !== "ES256" || !Array.isArray(x5c) || x5c.length !== 3) return null;
    const [leaf, mid, top] = x5c.map((c: string) => new X509Certificate(c));
    if (hex(await crypto.subtle.digest("SHA-256", top.rawData)) !== root) return null;
    if (!leaf.getExtension(LEAF_OID) || !mid.getExtension(INTERMEDIATE_OID)) return null;

    const tx = json(body) as AppleTransaction;
    const date = new Date(tx.signedDate);
    for (const [cert, issuer] of [[leaf, mid], [mid, top], [top, top]]) {
      if (cert.issuer !== issuer.subject) return null;
      // İmza ve imzalandığı günde geçerlilik.
      if (!await cert.verify({ publicKey: issuer.publicKey, date })) return null;
    }
    const key = await leaf.publicKey.export({ name: "ECDSA", namedCurve: "P-256" }, ["verify"]);
    const ok = await crypto.subtle.verify(
      { name: "ECDSA", hash: "SHA-256" },
      key,
      bytes(sig),
      new TextEncoder().encode(`${head}.${body}`),
    );
    return ok ? tx : null;
  } catch (e) {
    console.error("apple kaydı okunamadı", e);
    return null;
  }
}
