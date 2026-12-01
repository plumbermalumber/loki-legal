// push: sends Apple push notifications for notifications the caller just caused
// (a comment, a proposed edit, a chat message...). The app calls this right after
// each action. It only ever sends notifications that really exist in the database
// and haven't been sent yet, so calling it extra times is harmless.
//
// Setup (Supabase dashboard > Edge Functions > Secrets):
//   APNS_KEY      the full text of your AuthKey_XXXXXXXXXX.p8 file
//   APNS_KEY_ID   the 10-character Key ID
//   APNS_TEAM_ID  your 10-character Apple Team ID
//   APNS_TOPIC    the app's bundle identifier, e.g. com.plumbermalumber.loki
// Then deploy this file as a function named "push" (keep Verify JWT on).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

const headers = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers });

function adminHeaders(extra: Record<string, string> = {}): Record<string, string> {
  const h: Record<string, string> = { apikey: SERVICE_KEY, "Content-Type": "application/json", ...extra };
  if (SERVICE_KEY.startsWith("eyJ")) h.Authorization = `Bearer ${SERVICE_KEY}`;
  return h;
}

async function rest(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: adminHeaders((init.headers as Record<string, string>) ?? {}),
  });
  if (!r.ok) throw new Error(`database ${r.status}: ${await r.text()}`);
  const text = await r.text();
  return text ? JSON.parse(text) : null;
}

// ---- Apple's signed token (ES256), reused for up to 50 minutes
let cached: { token: string; at: number } | null = null;

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64urlText = (s: string) => b64url(new TextEncoder().encode(s));

export async function apnsToken(pem: string, keyId: string, teamId: string, now = Date.now()): Promise<string> {
  if (cached && now - cached.at < 50 * 60 * 1000) return cached.token;
  const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "")), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const unsigned = `${b64urlText(JSON.stringify({ alg: "ES256", kid: keyId }))}.${b64urlText(JSON.stringify({ iss: teamId, iat: Math.floor(now / 1000) }))}`;
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned)));
  const token = `${unsigned}.${b64url(sig)}`;
  cached = { token, at: now };
  return token;
}

type Note = { id: string; user_id: string; kind: string; title: string; body: string; post_id: string | null; thread_id: string | null };
type Device = { token: string; user_id: string; env: string };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  const pem = Deno.env.get("APNS_KEY"), keyId = Deno.env.get("APNS_KEY_ID"),
        teamId = Deno.env.get("APNS_TEAM_ID"), topic = Deno.env.get("APNS_TOPIC");
  if (!pem || !keyId || !teamId || !topic) return reply({ sent: 0, note: "Push isn't set up yet." });

  // Who is calling? Only their own just-created notifications get sent.
  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  const who = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${jwt}` } });
  if (!who.ok) return reply({ error: "not signed in" }, 401);
  const actor = (await who.json())?.id as string | undefined;
  if (!actor) return reply({ error: "not signed in" }, 401);

  const since = new Date(Date.now() - 60 * 60 * 1000).toISOString();
  const notes: Note[] = await rest(
    `notifications?actor_id=eq.${actor}&pushed_at=is.null&created_at=gt.${encodeURIComponent(since)}` +
    `&select=id,user_id,kind,title,body,post_id,thread_id&order=created_at.asc&limit=50`);
  if (!notes.length) return reply({ sent: 0 });

  // Mark them first, so two calls at once can't both send.
  const ids = notes.map((n) => n.id).join(",");
  await rest(`notifications?id=in.(${ids})&pushed_at=is.null`, {
    method: "PATCH", body: JSON.stringify({ pushed_at: new Date().toISOString() }),
  });

  const users = [...new Set(notes.map((n) => n.user_id))].join(",");
  const devices: Device[] = await rest(`device_tokens?user_id=in.(${users})&select=token,user_id,env`);
  const token = await apnsToken(pem, keyId, teamId);

  let sent = 0;
  for (const n of notes) {
    for (const d of devices.filter((d) => d.user_id === n.user_id)) {
      const host = d.env === "sandbox" ? "api.sandbox.push.apple.com" : "api.push.apple.com";
      try {
        const r = await fetch(`https://${host}/3/device/${d.token}`, {
          method: "POST",
          headers: {
            authorization: `bearer ${token}`,
            "apns-topic": topic,
            "apns-push-type": "alert",
            "apns-priority": "10",
          },
          body: JSON.stringify({
            aps: { alert: { title: n.title, body: n.body }, sound: "default", "thread-id": n.kind },
            kind: n.kind, post_id: n.post_id, thread_id: n.thread_id, notification_id: n.id,
          }),
        });
        if (r.ok) sent++;
        else if (r.status === 410 || (r.status === 400 && (await r.text()).includes("BadDeviceToken"))) {
          await rest(`device_tokens?token=eq.${encodeURIComponent(d.token)}`, { method: "DELETE" });
        }
      } catch {
        // One failed device shouldn't stop the others.
      }
    }
  }
  return reply({ sent });
});
