import assert from "node:assert/strict";
import test from "node:test";
import { readLimited } from "../src/body.ts";
import { WindowLimiter } from "../src/limit.ts";
import { summaryQuery } from "../src/summary.ts";
import { bearerToken, tokenMatches } from "../src/token.ts";
import { APPS, MAX_EVENTS, MAX_N, parseBatch, rule } from "../src/validate.ts";

const base = { version: "1.5.2", region: "TR", lang: "tr", env: "appstore", day: "2026-12-25" };

function one(event: Record<string, unknown>) {
  const parsed = parseBatch({ app: "purl", events: [{ ...base, ...event }] });
  assert.equal(parsed.ok, true);
  return parsed.ok ? parsed.events : [];
}

test("purl is the only app for now", () => {
  assert.deepEqual(APPS, ["purl"]);
});

test("an event keeps only its own dimensions", () => {
  const events = one({ name: "level_done", level: 12, deviceId: "nope", idfa: "nope", user: "nope" });
  assert.deepEqual(events, [{ app: "purl", ...base, name: "level_done", level: 12, detail: "", n: 1 }]);
  const text = JSON.stringify(events);
  assert.equal(text.includes("deviceId"), false);
  assert.equal(text.includes("idfa"), false);
  assert.equal(text.includes("user"), false);
});

test("names outside the list, and apps outside the list, are refused", () => {
  assert.deepEqual(one({ name: "level_complete_v2", detail: "regular" }), []);
  assert.deepEqual(parseBatch({ app: "kartuli", events: [{ ...base, name: "first_launch" }] }), { ok: false });
  assert.deepEqual(parseBatch({ events: [{ ...base, name: "first_launch" }] }), { ok: false });
  assert.equal(rule("purl", "constructor"), undefined);
  assert.equal(rule("purl", "__proto__"), undefined);
});

test("a level is required where the list has one, and must be 0 elsewhere", () => {
  assert.equal(one({ name: "level_done" }).length, 0);
  assert.equal(one({ name: "level_done", level: 0 }).length, 0);
  assert.equal(one({ name: "level_done", level: 2001 }).length, 0);
  assert.equal(one({ name: "level_done", level: 1.5 }).length, 0);
  assert.equal(one({ name: "first_launch", level: 3 }).length, 0);
  assert.equal(one({ name: "hint_used", level: 0 }).length, 1);
});

test("details follow their list or pattern", () => {
  assert.equal(one({ name: "app_open", detail: "d1" }).length, 1);
  assert.equal(one({ name: "app_open", detail: "upgrade" }).length, 1, "players from before 1.5.2 open as upgrade");
  assert.equal(one({ name: "app_open", detail: "d9" }).length, 0);
  assert.equal(one({ name: "app_open" }).length, 0);
  assert.equal(one({ name: "solve_time", detail: "hard:60-120" }).length, 1);
  assert.equal(one({ name: "solve_time", detail: "hard:61" }).length, 0);
  assert.equal(one({ name: "purchase", detail: "bought:needles30" }).length, 1);
  assert.equal(one({ name: "purchase", detail: "bought:needles30:extra" }).length, 0);
  assert.equal(one({ name: "badge", detail: "first-patch" }).length, 1);
  // An identifier-shaped value does not fit an id: too long, or not starting with a letter.
  assert.equal(one({ name: "badge", detail: "3f2504e0-4f89-11d3-9a0c-0305e82c3301" }).length, 0);
  assert.equal(one({ name: "first_launch", detail: "x" }).length, 0);
});

test("n is how many of the same count, within bounds", () => {
  assert.equal(one({ name: "hint_used", level: 4, n: 7 })[0]?.n, 7);
  assert.equal(one({ name: "hint_used", level: 4, n: 0 }).length, 0);
  assert.equal(one({ name: "hint_used", level: 4, n: MAX_N + 1 }).length, 0);
});

test("bad context fields drop the event", () => {
  assert.equal(one({ name: "first_launch", region: "tr" }).length, 0);
  assert.equal(one({ name: "first_launch", lang: "Turkish" }).length, 0);
  assert.equal(one({ name: "first_launch", env: "prod" }).length, 0);
  assert.equal(one({ name: "first_launch", day: "2026-02-30" }).length, 0);
});

test("a batch is at most twenty events", () => {
  const events = Array.from({ length: MAX_EVENTS + 1 }, () => ({ ...base, name: "first_launch" }));
  assert.deepEqual(parseBatch({ app: "purl", events }), { ok: false });
  assert.equal(parseBatch({ app: "purl", events: events.slice(0, MAX_EVENTS) }).ok, true);
});

test("summary groups only by known columns", () => {
  const query = summaryQuery(new URLSearchParams("app=purl&env=appstore&by=day,level"));
  assert.equal(query.ok, true);
  if (!query.ok) return;
  assert.deepEqual(query.group, ["name", "day", "level"]);
  assert.match(query.sql, /SELECT name, day, level, SUM\(n\)/);
  assert.equal(summaryQuery(new URLSearchParams("app=purl&by=level;DROP TABLE counts")).ok, false);
  assert.equal(summaryQuery(new URLSearchParams("app=purl&by=n")).ok, false);
  assert.equal(summaryQuery(new URLSearchParams("app=other")).ok, false);
  assert.equal(summaryQuery(new URLSearchParams("app=purl&from=2026-13-01")).ok, false);
});

test("the body reader stops at the limit", async () => {
  const stream = new Blob([new Uint8Array(10)]).stream();
  assert.equal(await readLimited(stream, 5), null);
  const small = await readLimited(new Blob([new Uint8Array(4)]).stream(), 5);
  assert.equal(small?.byteLength, 4);
});

test("the rate limit holds a window per key", () => {
  const limiter = new WindowLimiter(2, 1000);
  assert.equal(limiter.allow("a", 0), true);
  assert.equal(limiter.allow("a", 1), true);
  assert.equal(limiter.allow("a", 2), false);
  assert.equal(limiter.allow("b", 2), true);
  assert.equal(limiter.allow("a", 1001), true);
});

test("the summary token compares safely", async () => {
  assert.equal(bearerToken("Bearer abc"), "abc");
  assert.equal(bearerToken("Basic abc"), null);
  assert.equal(await tokenMatches("abc", "abc"), true);
  assert.equal(await tokenMatches("abd", "abc"), false);
  assert.equal(await tokenMatches("", "abc"), false);
});

// GitHub OIDC tokens for the summary.
import { AUDIENCE, ISSUER, verifyGitHubToken } from "../src/oidc.ts";

function b64url(bytes: Uint8Array | string): string {
  const raw = typeof bytes === "string" ? new TextEncoder().encode(bytes) : bytes;
  return Buffer.from(raw).toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function signer() {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const jwk = { ...(await crypto.subtle.exportKey("jwk", pair.publicKey)), kid: "k1" };
  const sign = async (claims: Record<string, unknown>, kid = "k1") => {
    const head = b64url(JSON.stringify({ alg: "RS256", kid, typ: "JWT" }));
    const body = b64url(JSON.stringify(claims));
    const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", pair.privateKey, new TextEncoder().encode(`${head}.${body}`)));
    return `${head}.${body}.${b64url(sig)}`;
  };
  return { keys: async () => [jwk as JsonWebKey], sign };
}

test("a GitHub OIDC token from studio-hq reads the summary; others do not", async () => {
  const { keys, sign } = await signer();
  const now = Date.UTC(2026, 11, 28, 4, 13);
  const base = { iss: ISSUER, aud: AUDIENCE, exp: now / 1000 + 300, nbf: now / 1000 - 5, repository: "keremsek99-wq/studio-hq" };
  assert.equal(await verifyGitHubToken(await sign(base), keys, now), true);
  assert.equal(await verifyGitHubToken(await sign({ ...base, repository: "someone/else" }), keys, now), false);
  assert.equal(await verifyGitHubToken(await sign({ ...base, repository: "keremsek99-wq/snakedoku-ios" }), keys, now), false);
  assert.equal(await verifyGitHubToken(await sign({ ...base, aud: "other" }), keys, now), false);
  assert.equal(await verifyGitHubToken(await sign({ ...base, iss: "https://evil.example" }), keys, now), false);
  assert.equal(await verifyGitHubToken(await sign({ ...base, exp: now / 1000 - 1 }), keys, now), false);
  assert.equal(await verifyGitHubToken(await sign(base, "unknown-kid"), keys, now), false);
  const token = await sign(base);
  const [head, body] = token.split(".");
  const other = await signer();
  const forged = (await other.sign(base)).split(".")[2];
  assert.equal(await verifyGitHubToken(`${head}.${body}.${forged}`, keys, now), false);
  assert.equal(await verifyGitHubToken("not.a.jwt", keys, now), false);
});
