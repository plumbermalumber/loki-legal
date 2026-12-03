// email: sends LOKI's notification emails, and handles the unsubscribe link in each one.
//
// The database queues emails (only for people who turned email on, for the kinds they chose)
// and wakes this function every 10 minutes. Calling it extra times is harmless: it only sends
// emails that are queued and due.
//
// Setup (Supabase dashboard > Edge Functions > Secrets):
//   RESEND_API_KEY  an API key from resend.com
//   EMAIL_FROM      who emails come from, e.g. "LOKI <onboarding@resend.dev>"
// Deploy as a function named "email" with Verify JWT OFF (the unsubscribe link is opened
// from a mail app, with no sign-in).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const SELF_URL = `${SUPABASE_URL}/functions/v1/email`;

const KINDS: Record<string, string> = {
  markups: "markup emails",
  suggestions: "emails when your suggestion is used",
  votes: "thumbs-up emails",
  milestones: "milestone emails",
  daily: "Argument of the day emails",
  all: "all LOKI emails",
};

function adminHeaders(): Record<string, string> {
  const h: Record<string, string> = { apikey: SERVICE_KEY, "Content-Type": "application/json" };
  if (SERVICE_KEY.startsWith("eyJ")) h.Authorization = `Bearer ${SERVICE_KEY}`;
  return h;
}

async function rpc(name: string, args: unknown) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${name}`, {
    method: "POST", headers: adminHeaders(), body: JSON.stringify(args),
  });
  if (!r.ok) throw new Error(`database ${r.status}: ${await r.text()}`);
  const text = await r.text();
  return text ? JSON.parse(text) : null;
}

export const escapeHTML = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");

const page = (title: string, text: string) => new Response(
  `<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><title>${escapeHTML(title)}</title>` +
  `<body style="font-family:Georgia,serif;background:#F2EBDC;color:#1F1B16;padding:40px 20px;max-width:520px;margin:auto">` +
  `<h1 style="letter-spacing:4px">LOKI</h1><h2>${escapeHTML(title)}</h2><p style="font-size:18px;line-height:1.5">${escapeHTML(text)}</p></body>`,
  { headers: { "Content-Type": "text/html; charset=utf-8" } });

type Mail = { id: string; email: string; token: string; kind: string; subject: string; body: string; post_id: string | null };

export function compose(m: Mail) {
  const one = `${SELF_URL}?t=${m.token}&k=${encodeURIComponent(m.kind)}`;
  const all = `${SELF_URL}?t=${m.token}&k=all`;
  const open = m.post_id ? `loki-legal://post/${m.post_id}` : "loki-legal://";
  const label = KINDS[m.kind] ?? "these emails";
  const html =
    `<div style="font-family:Georgia,serif;background:#F2EBDC;padding:28px 18px">` +
    `<div style="max-width:520px;margin:auto;background:#FBF7EE;border:1px solid #DCD0B8;border-radius:14px;padding:24px">` +
    `<div style="letter-spacing:5px;font-weight:bold;color:#1F1B16">LOKI</div>` +
    `<h2 style="color:#1F1B16;margin:18px 0 8px">${escapeHTML(m.subject)}</h2>` +
    `<p style="font-size:17px;line-height:1.5;color:#1F1B16">${escapeHTML(m.body)}</p>` +
    `<p><a href="${open}" style="display:inline-block;background:#2B4C7E;color:#fff;padding:10px 18px;border-radius:20px;text-decoration:none;font-family:-apple-system,Helvetica,sans-serif">Open in LOKI</a></p>` +
    `<p style="font-size:13px;color:#6B6255;font-family:-apple-system,Helvetica,sans-serif;margin-top:24px">` +
    `You're getting this because you turned on ${escapeHTML(label)} in LOKI. ` +
    `<a href="${one}" style="color:#6B6255">Turn off ${escapeHTML(label)}</a> · ` +
    `<a href="${all}" style="color:#6B6255">Turn off all LOKI emails</a></p></div></div>`;
  const text = `${m.subject}\n\n${m.body}\n\nOpen in LOKI: ${open}\n\nTurn off ${label}: ${one}\nTurn off all LOKI emails: ${all}\n`;
  return { html, text, unsubscribe: one };
}

Deno.serve(async (req) => {
  const url = new URL(req.url);

  // Unsubscribe: a link click (GET) or a mail app's one-click unsubscribe (POST).
  const token = url.searchParams.get("t");
  if (token) {
    const kind = url.searchParams.get("k") ?? "all";
    if (!/^[0-9a-f-]{36}$/i.test(token)) return page("That link didn't work", "Open LOKI, then Settings, Notifications, to change your emails.");
    try {
      const ok = await rpc("email_unsubscribe", { p_token: token, p_type: kind });
      const label = KINDS[kind] ?? KINDS.all;
      return ok
        ? page("Done", `You've turned off ${label}. You can turn them back on anytime in LOKI: Settings, Notifications.`)
        : page("That link didn't work", "Open LOKI, then Settings, Notifications, to change your emails.");
    } catch {
      return page("Something went wrong", "Please try again, or change your emails in LOKI: Settings, Notifications.");
    }
  }

  // Sending.
  const key = Deno.env.get("RESEND_API_KEY");
  const from = Deno.env.get("EMAIL_FROM") ?? "LOKI <onboarding@resend.dev>";
  if (!key) return Response.json({ sent: 0, note: "Email isn't set up yet." });

  const batch: Mail[] = await rpc("email_batch", { p_limit: 40 });
  const sent: string[] = [];
  for (const m of batch ?? []) {
    const { html, text, unsubscribe } = compose(m);
    try {
      const r = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          from, to: [m.email], subject: m.subject, html, text,
          headers: { "List-Unsubscribe": `<${unsubscribe}>`, "List-Unsubscribe-Post": "List-Unsubscribe=One-Click" },
        }),
      });
      if (r.ok) sent.push(m.id);
    } catch {
      // Left queued; tried again on a later run (up to 3 times).
    }
  }
  if (sent.length) await rpc("email_sent", { p_ids: sent });
  return Response.json({ sent: sent.length });
});
