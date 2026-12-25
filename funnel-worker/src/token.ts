/**
 * Compare a bearer token to the Worker secret. Both sides are hashed first so the
 * comparison does not leak the secret's length. Workers provide timingSafeEqual;
 * the Node test runtime may not, and then the equal-length hashes are compared directly.
 */
export async function tokenMatches(provided: string, expected: string): Promise<boolean> {
  if (expected.length === 0 || provided.length === 0 || provided.length > 8192) return false;
  const encoder = new TextEncoder();
  const [providedHash, expectedHash] = await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(provided)),
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
  ]);
  const left = new Uint8Array(providedHash);
  const right = new Uint8Array(expectedHash);
  const subtle = crypto.subtle as SubtleCrypto & {
    timingSafeEqual?(a: BufferSource, b: BufferSource): boolean;
  };
  if (typeof subtle.timingSafeEqual === "function") return subtle.timingSafeEqual(left, right);
  let diff = 0;
  for (let i = 0; i < left.length; i++) diff |= left[i] ^ right[i];
  return diff === 0;
}

export function bearerToken(header: string | null): string | null {
  if (!header) return null;
  const match = /^Bearer\s+(\S{1,8192})\s*$/.exec(header);
  return match ? match[1] : null;
}
