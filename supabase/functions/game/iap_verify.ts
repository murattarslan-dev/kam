// Google Play satın alma imzası: RSA PKCS#1 v1.5, SHA-1, taban64.

const bytes = (b64: string) =>
  Uint8Array.from(atob(b64.replace(/\s+/g, "")), (c) => c.charCodeAt(0));

export async function verifyPlaySignature(
  publicKey: string,
  data: string,
  signature: string,
): Promise<boolean> {
  let sig: Uint8Array;
  try {
    sig = bytes(signature);
  } catch {
    return false;
  }
  const alg = { name: "RSASSA-PKCS1-v1_5", hash: "SHA-1" };
  const key = await crypto.subtle.importKey("spki", bytes(publicKey), alg, false, ["verify"]);
  return await crypto.subtle.verify(alg, key, sig, new TextEncoder().encode(data));
}
