import { readLimited } from "./body.ts";
import { WindowLimiter } from "./limit.ts";
import { bearerToken, tokenMatches } from "./token.ts";
import { summaryQuery } from "./summary.ts";
import { verifyGitHubToken } from "./oidc.ts";
import { MAX_BODY_BYTES, parseBatch, type IngestEvent } from "./validate.ts";

/**
 * Anonymous aggregate counts for the studio's apps (Purl first). Each row is a bucket:
 * app, event, version, region, language, distribution, UTC day, level, detail, and how many.
 * No person, device or IP address is stored.
 *
 * The summary is read by a GitHub Actions run in studio-hq with a GitHub OIDC token (oidc.ts),
 * so no password exists for it. SUMMARY_TOKEN, an optional Worker secret, is accepted too;
 * wrangler's generated types only see bindings in wrangler.toml, so it is added here.
 */
type FunnelEnv = Env & { SUMMARY_TOKEN?: string };

const limiter = new WindowLimiter(120, 60_000);

const INSERT = `INSERT INTO counts (app, name, version, region, lang, env, day, level, detail, n)
VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
ON CONFLICT (app, name, version, region, lang, env, day, level, detail)
DO UPDATE SET n = n + excluded.n`;

export default {
  async fetch(request, env): Promise<Response> {
    const url = new URL(request.url);
    try {
      if (request.method === "POST" && url.pathname === "/e") return await ingest(request, env);
      if (request.method === "GET" && url.pathname === "/summary") return await summary(request, env, url);
      if (request.method === "GET" && url.pathname === "/health") return json({ ok: true });
      return new Response(null, { status: 404, headers: { "cache-control": "no-store" } });
    } catch (error) {
      console.log(JSON.stringify({ msg: "failed", name: error instanceof Error ? error.name : "Error" }));
      return json({ error: "unavailable" }, 500);
    }
  },
} satisfies ExportedHandler<FunnelEnv>;

async function ingest(request: Request, env: FunnelEnv): Promise<Response> {
  const key = await clientKey(request);
  if (!limiter.allow(key, Date.now())) {
    return json({ error: "rate_limited" }, 429, { "retry-after": "60" });
  }
  const type = request.headers.get("content-type") ?? "";
  if (!type.toLowerCase().startsWith("application/json")) return json({ error: "invalid" }, 400);

  const bytes = await readLimited(request.body, MAX_BODY_BYTES);
  if (!bytes) return json({ error: "invalid" }, 413);

  let payload: unknown;
  try {
    payload = JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return json({ error: "invalid" }, 400);
  }
  const parsed = parseBatch(payload);
  if (!parsed.ok) return json({ error: "invalid" }, 400);
  if (parsed.events.length === 0) return json({ accepted: 0 });

  const statement = env.DB.prepare(INSERT);
  await env.DB.batch(parsed.events.map((event) => bind(statement, event)));
  console.log(JSON.stringify({ msg: "ingest", accepted: parsed.events.length }));
  return json({ accepted: parsed.events.length });
}

function bind(statement: D1PreparedStatement, event: IngestEvent): D1PreparedStatement {
  return statement.bind(
    event.app,
    event.name,
    event.version,
    event.region,
    event.lang,
    event.env,
    event.day,
    event.level,
    event.detail,
    event.n,
  );
}

async function summary(request: Request, env: FunnelEnv, url: URL): Promise<Response> {
  const provided = bearerToken(request.headers.get("Authorization"));
  if (!provided) return json({ error: "unauthorized" }, 401);
  const secret = env.SUMMARY_TOKEN ?? "";
  const allowed =
    (secret.length > 0 && (await tokenMatches(provided, secret))) || (await verifyGitHubToken(provided));
  if (!allowed) return json({ error: "unauthorized" }, 401);

  const query = summaryQuery(url.searchParams);
  if (!query.ok) return json({ error: "invalid" }, 400);
  const { results } = await env.DB.prepare(query.sql).bind(...query.params).all<Record<string, string | number>>();
  return json({ group: query.group, rows: results });
}

async function clientKey(request: Request): Promise<string> {
  const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(ip));
  return [...new Uint8Array(digest)].slice(0, 8).map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function json(body: unknown, status = 200, extra: Record<string, string> = {}): Response {
  return Response.json(body, { status, headers: { "cache-control": "no-store", ...extra } });
}
