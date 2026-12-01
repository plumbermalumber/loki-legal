// LOKI connector for Claude, ChatGPT and Gemini (Model Context Protocol, streamable HTTP).
//
// Members create a private connector link in LOKI (Profile > Connect an AI app) and paste it
// into their AI app. The AI can read the library and the member's own posts and ideas, and
// can save ideas and drafts back to LOKI. It can never publish, vote, comment or message:
// public actions always happen in the app, by the member.
//
// Setup: deploy as an Edge Function named "mcp" with "Verify JWT" turned OFF
// (AI apps don't have Supabase sign-in; the connector link is the key).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const PROTOCOL_VERSIONS = ["2025-06-18", "2025-03-26", "2024-11-05"];

const cors: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, content-type, mcp-session-id, mcp-protocol-version",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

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
  if (!r.ok) throw new Error(`database ${r.status}`);
  const text = await r.text();
  return text ? JSON.parse(text) : null;
}

// ---------------------------------------------------------------- tools

const TOOLS = [
  {
    name: "search_library",
    title: "Search the LOKI library",
    description: "Search published legal arguments and single-subject bills in LOKI by words in the title, thesis or category.",
    inputSchema: {
      type: "object",
      properties: {
        query: { type: "string", description: "Words to look for. Leave empty for the newest posts." },
        kind: { type: "string", enum: ["argument", "bill"], description: "Only arguments, or only bills." },
        limit: { type: "integer", minimum: 1, maximum: 20, description: "How many results (default 10)." },
      },
    },
  },
  {
    name: "read_post",
    title: "Read a LOKI post",
    description: "Read one published argument or bill in full, with its votes, labels, citations and the strongest counterarguments.",
    inputSchema: { type: "object", properties: { id: { type: "string", description: "The post's id from search results." } }, required: ["id"] },
  },
  {
    name: "my_posts",
    title: "My LOKI posts",
    description: "List the member's own posts with votes, views and edits waiting for them.",
    inputSchema: { type: "object", properties: {} },
  },
  {
    name: "my_ideas",
    title: "My LOKI ideas",
    description: "List the member's private Ideas (notes and saved drafts).",
    inputSchema: { type: "object", properties: { limit: { type: "integer", minimum: 1, maximum: 50 } } },
  },
  {
    name: "save_idea",
    title: "Save an idea to LOKI",
    description: "Save a short private note to the member's Ideas in LOKI. Only the member can see it.",
    inputSchema: { type: "object", properties: { text: { type: "string", description: "The idea, in plain words." } }, required: ["text"] },
  },
  {
    name: "save_draft",
    title: "Save a draft to LOKI",
    description:
      "Save a draft argument or single-subject bill to the member's Ideas in LOKI. It is NOT published: the member reviews, edits and publishes it in the app, where it is labeled AI-assisted. Never invent citations; write [citation needed] instead.",
    inputSchema: {
      type: "object",
      properties: {
        kind: { type: "string", enum: ["argument", "bill"] },
        title: { type: "string", description: "Under 140 characters." },
        thesis: { type: "string", description: "The core claim (or, for a bill, its one subject) in one or two sentences." },
        body: { type: "string", description: "The full text." },
      },
      required: ["kind", "title", "thesis", "body"],
    },
  },
];

const INSTRUCTIONS =
  "LOKI is a community library of lawful legal arguments and single-subject bills. You can search and read it, " +
  "see the member's own posts and private Ideas, and save ideas or drafts back to LOKI. You cannot publish, vote, " +
  "comment or message; the member does that in the app. Never invent cases, quotations or citations. " +
  "Nothing in LOKI is legal advice.";

type Args = Record<string, unknown>;
const str = (v: unknown, max = 2000) => (typeof v === "string" ? v.trim().slice(0, max) : "");
const tierOf = (s: number, u: number) => {
  const t = s + u;
  if (t === 0 || s < 0.7 * t) return "";
  for (const [n, name] of [[250, "Platinum"], [100, "Gold"], [50, "Silver"], [25, "Bronze"], [10, "Community"]] as const) {
    if (t >= n) return `${name} verified`;
  }
  return "";
};

async function callTool(name: string, args: Args, user: string, source: string): Promise<string> {
  switch (name) {
    case "search_library": {
      const q = str(args.query, 100).replace(/[,()*\\]/g, " ").trim();
      const limit = Math.min(Math.max(Number(args.limit) || 10, 1), 20);
      let path = `library?select=id,kind,title,thesis,category,sound_count,unsound_count,in_progress,ai_assisted&order=created_at.desc&limit=${limit}`;
      if (args.kind === "argument" || args.kind === "bill") path += `&kind=eq.${args.kind}`;
      if (q) path += `&or=(title.ilike.*${encodeURIComponent(q)}*,thesis.ilike.*${encodeURIComponent(q)}*,category.ilike.*${encodeURIComponent(q)}*)`;
      const rows = await rest(path);
      if (!rows.length) return q ? `No posts match "${q}".` : "The library is empty.";
      return rows.map((p: any) =>
        `• ${p.title} [${p.kind}, ${p.category}] id: ${p.id}\n  Thesis: ${p.thesis}\n  Votes: ${p.sound_count} sound, ${p.unsound_count} not sound` +
        `${tierOf(p.sound_count, p.unsound_count) ? ` (${tierOf(p.sound_count, p.unsound_count)})` : ""}` +
        `${p.ai_assisted ? " · AI-assisted" : ""}${p.in_progress ? " · Work in progress" : ""}`).join("\n");
    }
    case "read_post": {
      const id = str(args.id, 60);
      if (!/^[0-9a-f-]{36}$/i.test(id)) return "That isn't a valid post id.";
      const [p] = await rest(`library?id=eq.${id}&select=*`);
      if (!p) return "That post isn't available.";
      const counters = await rest(`post_comments?post_id=eq.${id}&kind=eq.counter&hidden=eq.false&select=body,author_name,by_post_author&order=created_at.asc&limit=5`);
      const where = [p.jurisdiction_level, p.jurisdiction_place].filter(Boolean).join(", ");
      return [
        `${p.title}`,
        `${p.kind === "bill" ? "Proposed bill" : "Argument"} · ${p.category}${where ? ` · ${where}` : ""}`,
        `By ${p.anonymous ? "an anonymous member" : p.author_name ?? "a member"} · version ${p.version}`,
        `Labels: ${[p.ai_assisted ? "AI-assisted" : "Written without AI", p.in_progress ? "Work in progress" : "", tierOf(p.sound_count, p.unsound_count)].filter(Boolean).join(", ")}`,
        `Votes: ${p.sound_count} sound, ${p.unsound_count} not sound`,
        p.law_name ? `${p.kind === "bill" ? "Amends" : "Challenges"}: ${p.law_name}` : null,
        ``, `${p.kind === "bill" ? "One subject" : "Thesis"}: ${p.thesis}`, ``, p.body,
        p.citations?.length ? `\nCitations (not verified by this tool):\n${p.citations.map((c: string) => `- ${c}`).join("\n")}` : null,
        counters.length ? `\nThe best case against:\n${counters.map((c: any) => `- ${c.body}`).join("\n")}` : null,
      ].filter((l) => l !== null).join("\n");
    }
    case "my_posts": {
      const mine = await rest(`posts?author_id=eq.${user}&select=id,title,kind,unpublished,hidden,in_progress,version&order=created_at.desc&limit=50`);
      if (!mine.length) return "You haven't posted anything yet.";
      const ids = mine.map((p: any) => p.id).join(",");
      const stats = await rest(`library?id=in.(${ids})&select=id,sound_count,unsound_count`);
      const views = await rest(`post_views?post_id=in.(${ids})&select=post_id`);
      const edits = await rest(`edits?post_id=in.(${ids})&status=eq.open&hidden=eq.false&select=post_id`);
      return mine.map((p: any) => {
        const s = stats.find((x: any) => x.id === p.id);
        const v = views.filter((x: any) => x.post_id === p.id).length;
        const e = edits.filter((x: any) => x.post_id === p.id).length;
        const status = p.hidden ? "hidden by moderation" : p.unpublished ? "unpublished" : p.in_progress ? "work in progress" : "published";
        return `• ${p.title} [${p.kind}, ${status}, v${p.version}] id: ${p.id}\n  ${s ? `${s.sound_count} sound, ${s.unsound_count} not sound` : "no votes shown"} · ${v} views · ${e} edits waiting`;
      }).join("\n");
    }
    case "my_ideas": {
      const limit = Math.min(Math.max(Number(args.limit) || 20, 1), 50);
      const ideas = await rest(`ideas?user_id=eq.${user}&select=kind,title,body,source,created_at&order=created_at.desc&limit=${limit}`);
      if (!ideas.length) return "No ideas saved yet.";
      return ideas.map((i: any) =>
        `• ${i.kind === "note" ? "Note" : `Draft ${i.kind}`}${i.title ? `: ${i.title}` : ""} (from ${i.source}, ${String(i.created_at).slice(0, 10)})\n  ${String(i.body).slice(0, 400)}`).join("\n");
    }
    case "save_idea": {
      const text = str(args.text, 4000);
      if (!text) return "Nothing to save.";
      await rest("ideas", { method: "POST", body: JSON.stringify({ user_id: user, body: text, source, kind: "note", ai_assisted: true }) });
      return "Saved to Ideas in LOKI. Only the member can see it.";
    }
    case "save_draft": {
      const kind = args.kind === "bill" ? "bill" : "argument";
      const title = str(args.title, 140), thesis = str(args.thesis, 1000), body = str(args.body, 60000);
      if (!title || !thesis || !body) return "A draft needs a title, a thesis and a body.";
      await rest("ideas", { method: "POST", body: JSON.stringify({ user_id: user, title, thesis, body, kind, source, ai_assisted: true }) });
      return `Saved as a draft ${kind} in LOKI's Ideas. It is not published. In the LOKI app, open My work, then Ideas, and tap Start a draft to review and publish it (it will be labeled AI-assisted).`;
    }
    default:
      throw new Error("unknown tool");
  }
}

// ---------------------------------------------------------------- protocol

function sourceFrom(req: Request): string {
  const ua = (req.headers.get("user-agent") ?? "").toLowerCase();
  if (ua.includes("claude") || ua.includes("anthropic")) return "claude";
  if (ua.includes("openai") || ua.includes("chatgpt")) return "chatgpt";
  if (ua.includes("google") || ua.includes("gemini")) return "gemini";
  return "connector";
}

async function handle(msg: any, user: string, source: string): Promise<unknown | null> {
  const { id, method, params } = msg ?? {};
  const ok = (result: unknown) => ({ jsonrpc: "2.0", id, result });
  const fail = (code: number, message: string) => ({ jsonrpc: "2.0", id, error: { code, message } });
  if (id === undefined || id === null) return null; // notifications get no reply

  switch (method) {
    case "initialize": {
      const asked = params?.protocolVersion;
      return ok({
        protocolVersion: PROTOCOL_VERSIONS.includes(asked) ? asked : PROTOCOL_VERSIONS[0],
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: "loki", title: "LOKI", version: "0.1.0" },
        instructions: INSTRUCTIONS,
      });
    }
    case "ping":
      return ok({});
    case "tools/list":
      return ok({ tools: TOOLS });
    case "tools/call": {
      const name = params?.name;
      if (!TOOLS.some((t) => t.name === name)) return fail(-32602, `Unknown tool: ${name}`);
      try {
        const text = await callTool(name, params?.arguments ?? {}, user, source);
        return ok({ content: [{ type: "text", text }] });
      } catch {
        return ok({ content: [{ type: "text", text: "LOKI couldn't do that right now. Try again shortly." }], isError: true });
      }
    }
    default:
      return fail(-32601, `Method not found: ${method}`);
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405, headers: { ...cors, Allow: "POST" } });

  // The connector link carries the member's secret, as ?key=... or a Bearer token.
  const url = new URL(req.url);
  const secret = url.searchParams.get("key") ?? (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!secret.startsWith("loki_")) return new Response("Missing connector key", { status: 401, headers: cors });
  let user: string | null = null;
  try {
    user = await rest("rpc/connector_user", { method: "POST", body: JSON.stringify({ p_secret: secret }) });
  } catch { /* falls through */ }
  if (!user) return new Response("This connector link isn't valid. Create a new one in LOKI.", { status: 401, headers: cors });

  let body: any;
  try { body = await req.json(); } catch {
    return Response.json({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } }, { status: 400, headers: cors });
  }
  const source = sourceFrom(req);
  const messages = Array.isArray(body) ? body : [body];
  const replies = (await Promise.all(messages.map((m) => handle(m, user!, source)))).filter((r) => r !== null);
  if (replies.length === 0) return new Response(null, { status: 202, headers: cors });
  return Response.json(Array.isArray(body) ? replies : replies[0], { headers: cors });
});
