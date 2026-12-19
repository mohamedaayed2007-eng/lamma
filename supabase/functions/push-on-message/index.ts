// Supabase Edge Function: push-on-message
// بتبعت إشعار FCM للمستلمين لما حد يبعت رسالة.
// السيكرت المطلوب: FIREBASE_SERVICE_ACCOUNT (محتوى ملف service account بتاع Firebase كامل)

import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const auth = req.headers.get("Authorization") ?? "";
    if (!auth.startsWith("Bearer ")) return json({ error: "unauthorized" }, 401);

    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    const userClient = createClient(url, anonKey, {
      global: { headers: { Authorization: auth } },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData.user) return json({ error: "unauthorized" }, 401);

    const { to, title, body } = await req.json();
    if (!Array.isArray(to) || to.length === 0) return json({ ok: true });

    const admin = createClient(url, serviceKey);
    const ids = to.filter((x) => typeof x === "string").slice(0, 100);
    const { data: rows } = await admin
      .from("profiles")
      .select("fcm_token")
      .in("id", ids)
      .not("fcm_token", "is", null);

    const tokens = (rows ?? [])
      .map((r: { fcm_token: string | null }) => r.fcm_token)
      .filter((t): t is string => !!t);
    if (tokens.length === 0) return json({ ok: true, sent: 0 });

    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
    if (!saRaw) return json({ error: "FIREBASE_SERVICE_ACCOUNT not set" }, 500);
    const sa = JSON.parse(saRaw);

    const now = Math.floor(Date.now() / 1000);
    const assertion = await new SignJWT({
      scope: "https://www.googleapis.com/auth/firebase.messaging",
    })
      .setProtectedHeader({ alg: "RS256", typ: "JWT" })
      .setIssuer(sa.client_email)
      .setAudience("https://oauth2.googleapis.com/token")
      .setIssuedAt(now)
      .setExpirationTime(now + 3600)
      .sign(await importPKCS8(sa.private_key, "RS256"));

    const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
    });
    const tokenJson = await tokenRes.json();
    const accessToken = tokenJson.access_token;
    if (!accessToken) return json({ error: "google token failed", tokenJson }, 500);

    let sent = 0;
    for (const token of tokens) {
      const res = await fetch(
        `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token,
              notification: {
                title: String(title ?? "رسالة جديدة"),
                body: String(body ?? ""),
              },
              android: {
                priority: "high",
                notification: { sound: "default" },
              },
              apns: { payload: { aps: { sound: "default" } } },
            },
          }),
        },
      );
      if (res.ok) sent++;
    }
    return json({ ok: true, sent });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
