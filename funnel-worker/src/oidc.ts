/**
 * Reading the totals without a shared secret: a GitHub Actions run in an allowed repository
 * asks GitHub for an OIDC token with audience "purl-funnel" and sends it as the bearer.
 * The worker checks GitHub's signature, the issuer, the audience, the time and the repository.
 * Nobody has to create, copy or store a password for the summary.
 */
export const ISSUER = "https://token.actions.githubusercontent.com";
export const AUDIENCE = "purl-funnel";
/** Repositories whose workflows may read the totals. studio-hq is private. */
export const READERS = ["keremsek99-wq/studio-hq"];

export type KeySource = () => Promise<JsonWebKey[]>;

let cached: { keys: JsonWebKey[]; at: number } | null = null;

export const githubKeys: KeySource = async () => {
  const now = Date.now();
  if (cached && now - cached.at < 3_600_000) return cached.keys;
  const response = await fetch(`${ISSUER}/.well-known/jwks`, { headers: { accept: "application/json" } });
  if (!response.ok) return cached?.keys ?? [];
  const body = (await response.json()) as { keys?: JsonWebKey[] };
  cached = { keys: body.keys ?? [], at: now };
  return cached.keys;
};

export async function verifyGitHubToken(token: string, keys: KeySource = githubKeys, now = Date.now()): Promise<boolean> {
  const parts = token.split(".");
  if (parts.length !== 3 || token.length > 8192) return false;
  const header = decodeJson(parts[0]);
  const claims = decodeJson(parts[1]);
  if (!header || !claims || header.alg !== "RS256" || typeof header.kid !== "string") return false;

  const seconds = Math.floor(now / 1000);
  if (claims.iss !== ISSUER) return false;
  const audience = claims.aud;
  if (!(audience === AUDIENCE || (Array.isArray(audience) && audience.includes(AUDIENCE)))) return false;
  if (typeof claims.exp !== "number" || claims.exp < seconds) return false;
  if (typeof claims.nbf === "number" && claims.nbf > seconds + 60) return false;
  if (typeof claims.repository !== "string" || !READERS.includes(claims.repository)) return false;

  const jwk = (await keys()).find((key) => (key as JsonWebKey & { kid?: string }).kid === header.kid);
  if (!jwk) return false;
  try {
    const key = await crypto.subtle.importKey("jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
    return await crypto.subtle.verify(
      "RSASSA-PKCS1-v1_5",
      key,
      base64url(parts[2]),
      new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
    );
  } catch {
    return false;
  }
}

function decodeJson(part: string): Record<string, unknown> | null {
  try {
    const value = JSON.parse(new TextDecoder().decode(base64url(part)));
    return typeof value === "object" && value !== null && !Array.isArray(value) ? (value as Record<string, unknown>) : null;
  } catch {
    return null;
  }
}

export function base64url(text: string): Uint8Array {
  const padded = text.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(text.length / 4) * 4, "=");
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}
