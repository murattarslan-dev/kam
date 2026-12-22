// Hesap silme (Google Play zorunluluğu): oyuncunun kendi hesabını ve ona
// bağlı bütün veriyi kalıcı olarak siler.
//
// POST (Authorization: Bearer <oyuncunun oturum anahtarı>) → { ok: true }
//
// Oba kuralları (liderliğin devri, pazar tekliflerinin iadesi) game
// işlevinde olduğu için önce onun oba_leave eylemi çağrılır. Sonra
// auth.users satırı silinir; profil, ilerleme, mesajlar ve arkadaşlıklar
// yabancı anahtarların `on delete cascade` kuralıyla birlikte gider.

import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

/// Oyuncuyu obasından çıkarır; obası yoksa (OB002) sorun değil.
async function leaveOba(token: string) {
  const res = await fetch(`${url}/functions/v1/game`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      apikey: Deno.env.get("SUPABASE_ANON_KEY")!,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ action: "oba_leave", args: {} }),
  });
  const body = await res.json();
  if (!res.ok && body.error !== "OB002") {
    throw new Error(`oba_leave: ${res.status} ${body.error}`);
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "method" });

  const token = (req.headers.get("Authorization") ?? "").replace(
    /^Bearer\s+/i,
    "",
  );
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data?.user) return reply(401, { error: "auth" });
  const uid = data.user.id;

  try {
    await leaveOba(token);
    // Rakibi bekleyen savaşta takılı bırakma.
    const { error: battleError } = await admin
      .from("battles")
      .update({ status: "iptal", phase: null, ended_at: new Date().toISOString() })
      .eq("player_b", uid)
      .eq("status", "suruyor");
    if (battleError) throw battleError;
    const { error: deleteError } = await admin.auth.admin.deleteUser(uid);
    if (deleteError) throw deleteError;
    return reply(200, { ok: true });
  } catch (e) {
    console.error("account-delete", e);
    return reply(500, { error: "server" });
  }
});
