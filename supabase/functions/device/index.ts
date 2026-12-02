// device: one voting account per iPhone, using Apple's DeviceCheck.
//
// Apple keeps two private bits per device for LOKI. Bit 0 means "a LOKI account on this
// device already counts for voting". The bits survive deleting and reinstalling the app,
// and they say nothing about who owns the phone. LOKI never sees a device identifier.
//
// Setup (Supabase > Edge Functions > Secrets):
//   DEVICECHECK_KEY     full text of the .p8 key with DeviceCheck enabled
//   DEVICECHECK_KEY_ID  its 10-character Key ID
//   APNS_TEAM_ID        your Team ID (already set for push)
// Deploy as a function named "device" (keep Verify JWT on; it also checks the caller itself).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const headers = { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type" };
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers });

function adminHeaders(extra: Record<string, string> = {}): Record<string, string> {
  const h: Record<string, string> = { apikey: SERVICE_KEY, "Content-Type": "application/json", ...extra };
  if (SERVICE_KEY.startsWith("eyJ")) h.Authorization = `Bearer ${SERVICE_KEY}`;
  return h;
}

const b64url = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64urlText = (s: string) => b64url(new TextEncoder().encode(s));

async function appleToken(pem: string, keyId: string, teamId: string): Promise<string> {
  const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "")), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const unsigned = `${b64urlText(JSON.stringify({ alg: "ES256", kid: keyId }))}.${b64urlText(JSON.stringify({ iss: teamId, iat: Math.floor(Date.now() / 1000) }))}`;
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned)));
  return `${unsigned}.${b64url(sig)}`;
}

async function setStatus(user: string, verified: boolean) {
  const now = new Date().toISOString();
  await fetch(`${SUPABASE_URL}/rest/v1/voter_status?on_conflict=user_id`, {
    method: "POST",
    headers: adminHeaders({ Prefer: "resolution=merge-duplicates" }),
    body: JSON.stringify(verified ? { user_id: user, device_verified_at: now, device_refused_at: null }
                                  : { user_id: user, device_refused_at: now }),
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  const pem = Deno.env.get("DEVICECHECK_KEY"), keyId = Deno.env.get("DEVICECHECK_KEY_ID"), teamId = Deno.env.get("APNS_TEAM_ID");
  if (!pem || !keyId || !teamId) return reply({ verified: false, note: "Device check isn't set up yet." });

  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  const who = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${jwt}` } });
  if (!who.ok) return reply({ error: "not signed in" }, 401);
  const user = (await who.json())?.id as string | undefined;
  if (!user) return reply({ error: "not signed in" }, 401);

  // Already counted? Then this phone is theirs; nothing to do.
  const existing = await fetch(`${SUPABASE_URL}/rest/v1/voter_status?user_id=eq.${user}&select=device_verified_at`, { headers: adminHeaders() });
  const rows = existing.ok ? await existing.json() : [];
  if (rows[0]?.device_verified_at) return reply({ verified: true });

  let token = "", env = "production";
  try { const b = await req.json(); token = String(b.token ?? ""); env = b.env === "development" ? "development" : "production"; } catch { /* empty */ }
  if (!token) return reply({ error: "missing device token" }, 400);

  const host = env === "development" ? "https://api.development.devicecheck.apple.com" : "https://api.devicecheck.apple.com";
  const auth = { Authorization: `Bearer ${await appleToken(pem, keyId, teamId)}`, "Content-Type": "application/json" };
  const base = () => ({ device_token: token, transaction_id: crypto.randomUUID(), timestamp: Date.now() });

  const q = await fetch(`${host}/v1/query_two_bits`, { method: "POST", headers: auth, body: JSON.stringify(base()) });
  const text = await q.text();
  if (!q.ok) return reply({ verified: false, note: "Apple couldn't check this device right now." }, 502);
  let taken = false;
  try { taken = JSON.parse(text)?.bit0 === true; } catch { taken = false; } // "Failed to find bit state" = never set

  if (taken) {
    await setStatus(user, false);
    return reply({ verified: false, note: "Another LOKI account on this iPhone already votes." });
  }
  const u = await fetch(`${host}/v1/update_two_bits`, { method: "POST", headers: auth, body: JSON.stringify({ ...base(), bit0: true, bit1: false }) });
  if (!u.ok) return reply({ verified: false, note: "Apple couldn't check this device right now." }, 502);
  await setStatus(user, true);
  return reply({ verified: true });
});
