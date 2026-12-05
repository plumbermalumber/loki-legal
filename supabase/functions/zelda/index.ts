// Zelda: checks citations against CourtListener's public database of court opinions,
// and fetches an opinion's text when a member asks Theodore to brief it.
// Runs on Supabase, so the CourtListener key never reaches the app.
//
// Setup (Supabase dashboard):
//   1. Edge Functions > Secrets: add COURTLISTENER_TOKEN with your CourtListener API token.
//   2. Edge Functions > Deploy a new function > Via Editor: name it "zelda", paste this file, Deploy.
//      Keep "Verify JWT" on, so only signed-in LOKI members can use it.

const LOOKUP = "https://www.courtlistener.com/api/rest/v4/citation-lookup/";
const MAX_CITATIONS = 50;

type Match = { caseName: string; dateFiled: string; url: string };
type Result = { input: string; status: string; citation: string; matches: Match[] };

const headers = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function reply(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers });
}

// CourtListener's per-citation status codes, in plain words, best first.
function label(code: number): string {
  switch (code) {
    case 200: return "found";
    case 300: return "ambiguous";
    case 404: return "not_found";
    case 429: return "busy";
    default: return "invalid";
  }
}
const rank: Record<string, number> = { found: 5, ambiguous: 4, not_found: 3, invalid: 2, busy: 1, unrecognized: 0 };

// ---- Statutes and regulations (free government sources, no key needed)
// Recognizes "18 U.S.C. § 2703" and "40 C.F.R. § 1500.1" (or "Part 1500").
const USC = /(\d+)\s*U\.?\s*S\.?\s*C\.?\s*(?:A\.?\s*)?(?:§+|sec(?:tion)?\.?)?\s*([0-9][0-9A-Za-z\-]*)/i;
const CFR = /(\d+)\s*C\.?\s*F\.?\s*R\.?\s*(?:§+|part|pt\.?)?\s*(\d+)(?:\.(\d+[a-z0-9\-]*))?/i;

async function checkStatute(line: string): Promise<Result | null> {
  let url = "", label = "";
  const u = line.match(USC);
  const c = u ? null : line.match(CFR);
  if (u) {
    url = `https://www.govinfo.gov/link/uscode/${u[1]}/${u[2]}?link-type=html`;
    label = `${u[1]} U.S.C. § ${u[2]}`;
  } else if (c) {
    url = c[3]
      ? `https://www.ecfr.gov/current/title-${c[1]}/section-${c[2]}.${c[3]}`
      : `https://www.ecfr.gov/current/title-${c[1]}/part-${c[2]}`;
    label = c[3] ? `${c[1]} C.F.R. § ${c[2]}.${c[3]}` : `${c[1]} C.F.R. Part ${c[2]}`;
  } else {
    return null;
  }
  // "Found" only when the government site clearly returns the page; "not found" only on a clear 404.
  let status = "statute_check";
  try {
    const r = await fetch(url, { method: "GET", redirect: "follow", headers: { "User-Agent": "LOKI citation check" } });
    if (r.status === 404) status = "statute_not_found";
    else if (r.ok) {
      const text = (await r.text()).slice(0, 200000).toLowerCase();
      const missing = text.includes("page not found") || text.includes("no results") || text.includes("does not exist");
      status = missing ? "statute_check" : "statute_found";
    }
  } catch {
    // Unreachable: leave it as "check it yourself", with the link.
  }
  return { input: line, status, citation: label, matches: [{ caseName: label, dateFiled: "", url }] };
}

// ---- One opinion's text, so Theodore can brief the real thing instead of guessing.
// Takes a CourtListener case link (as Zelda returned it) and fetches the opinion from CourtListener.
const MAX_TEXT = 120000;

function stripHTML(html: string): string {
  return html
    .replace(/<(script|style)[^>]*>[\s\S]*?<\/\1>/gi, " ")
    .replace(/<br\s*\/?>|<\/p>|<\/div>|<\/h\d>/gi, "\n")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"').replace(/&#39;|&#x27;/g, "'").replace(/&sect;/g, "§").replace(/&para;/g, "¶")
    .replace(/[ \t]+/g, " ").replace(/\n\s*\n\s*\n+/g, "\n\n").trim();
}

async function opinion(link: string, token: string): Promise<Response> {
  // Only CourtListener case links, by number: nothing else is fetched.
  const m = link.match(/^https:\/\/www\.courtlistener\.com\/opinion\/(\d{1,12})\//);
  if (!m) return reply({ error: "Zelda can only open CourtListener case links." }, 400);
  const auth = { headers: { Authorization: `Token ${token}` } };
  try {
    const cr = await fetch(`https://www.courtlistener.com/api/rest/v4/clusters/${m[1]}/`, auth);
    if (cr.status === 429) return reply({ error: "CourtListener is busy. Try again in a minute." }, 429);
    if (!cr.ok) return reply({ error: "Couldn't open that case on CourtListener." }, 502);
    const cluster = await cr.json();
    const subs: string[] = Array.isArray(cluster?.sub_opinions) ? cluster.sub_opinions : [];
    let text = "";
    // The lead opinion first; concurrences and dissents after, while there's room.
    for (const url of subs.slice(0, 4)) {
      const id = String(url).match(/\/opinions\/(\d{1,12})\//)?.[1];
      if (!id) continue;
      const or = await fetch(`https://www.courtlistener.com/api/rest/v4/opinions/${id}/`, auth);
      if (!or.ok) continue;
      const o = await or.json();
      const body = String(o?.plain_text || "").trim() ||
        stripHTML(String(o?.html_with_citations || o?.html || o?.html_lawbox || o?.html_columbia || o?.xml_harvard || ""));
      if (!body) continue;
      const kind = String(o?.type || "");
      const heading = kind.includes("dissent") ? "DISSENT" : kind.includes("concur") ? "CONCURRENCE" : "OPINION";
      text += (text ? "\n\n" : "") + `[${heading}]\n` + body;
      if (text.length > MAX_TEXT) break;
    }
    const syllabus = stripHTML(String(cluster?.syllabus || cluster?.summary || ""));
    if (!text && !syllabus) return reply({ error: "CourtListener doesn't have the text of this one." }, 404);
    return reply({
      caseName: String(cluster?.case_name || cluster?.case_name_full || "This case"),
      dateFiled: String(cluster?.date_filed || ""),
      syllabus: syllabus.slice(0, 8000),
      text: text.slice(0, MAX_TEXT),
      truncated: text.length > MAX_TEXT,
      url: link,
    });
  } catch {
    return reply({ error: "Couldn't reach CourtListener. Try again later." }, 502);
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return reply({ error: "Use POST." }, 405);

  const token = Deno.env.get("COURTLISTENER_TOKEN");
  if (!token) return reply({ error: "Zelda isn't set up yet: the CourtListener key is missing." }, 500);

  let citations: string[] = [];
  try {
    const body = await req.json();
    if (typeof body?.opinion === "string") return await opinion(body.opinion, token);
    if (Array.isArray(body?.citations)) {
      citations = body.citations.map((c: unknown) => String(c).trim()).filter((c: string) => c.length > 0);
    }
  } catch {
    return reply({ error: "Zelda couldn't read the request." }, 400);
  }
  citations = citations.slice(0, MAX_CITATIONS);
  if (citations.length === 0) return reply({ results: [] });

  // Statutes and regulations go to GovInfo / eCFR; everything else to CourtListener.
  const statuteResults = new Map<number, Result>();
  await Promise.all(citations.map(async (c, i) => {
    const r = await checkStatute(c);
    if (r) statuteResults.set(i, r);
  }));
  const allCitations = citations;
  citations = citations.filter((_, i) => !statuteResults.has(i));
  if (citations.length === 0) {
    return reply({ results: allCitations.map((c, i) => statuteResults.get(i) ?? { input: c, status: "unrecognized", citation: "", matches: [] }) });
  }

  // One citation per line; remember where each line starts.
  const text = citations.join("\n");
  const starts: number[] = [];
  let offset = 0;
  for (const c of citations) { starts.push(offset); offset += c.length + 1; }
  const lineAt = (index: number) => {
    let line = 0;
    for (let i = 0; i < starts.length; i++) if (index >= starts[i]) line = i;
    return line;
  };

  let found: any[];
  try {
    const r = await fetch(LOOKUP, {
      method: "POST",
      headers: { Authorization: `Token ${token}`, "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ text }),
    });
    if (r.status === 429) return reply({ error: "CourtListener is busy. Try again in a minute." }, 429);
    if (r.status === 401 || r.status === 403) return reply({ error: "Zelda's CourtListener key isn't working. Check it in Supabase." }, 502);
    if (!r.ok) return reply({ error: "CourtListener didn't answer. Try again later." }, 502);
    found = await r.json();
    if (!Array.isArray(found)) found = [];
  } catch {
    return reply({ error: "Couldn't reach CourtListener. Try again later." }, 502);
  }

  // Anything CourtListener didn't recognize as a case citation stays "unrecognized"
  // (statutes, regulations and typos land here).
  const results: Result[] = citations.map((c) => ({ input: c, status: "unrecognized", citation: "", matches: [] }));
  for (const f of found) {
    const cited = String(f?.citation ?? "");
    let line = typeof f?.start_index === "number" ? lineAt(f.start_index) : citations.findIndex((c) => cited && c.includes(cited));
    if (line < 0) continue;
    const status = label(Number(f?.status));
    if (rank[status] <= rank[results[line].status]) continue;
    const matches: Match[] = (Array.isArray(f?.clusters) ? f.clusters : []).slice(0, 3).map((cl: any) => ({
      caseName: String(cl?.case_name || cl?.case_name_full || "Untitled case"),
      dateFiled: String(cl?.date_filed || ""),
      url: cl?.absolute_url ? `https://www.courtlistener.com${cl.absolute_url}` : "",
    }));
    results[line] = { input: citations[line], status, citation: cited, matches };
  }
  // Put everything back in the original order.
  let k = 0;
  const merged = allCitations.map((c, i) => statuteResults.get(i) ?? results[k++] ?? { input: c, status: "unrecognized", citation: "", matches: [] });
  return reply({ results: merged });
});
