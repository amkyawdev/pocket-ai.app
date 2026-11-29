/**
 * Password hashing + token helpers for the Pocket Studio auth worker.
 * Pure WebCrypto (PBKDF2-HMAC-SHA256), no secrets embedded.
 */

const encoder = new TextEncoder();

export function randomToken(bytes = 24): string {
  const buf = new Uint8Array(bytes);
  crypto.getRandomValues(buf);
  return btoa(String.fromCharCode(...buf))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

export function randomSalt(): string {
  return randomToken(16);
}

function bufToB64(buf: ArrayBuffer, len: number): string {
  return btoa(String.fromCharCode(...new Uint8Array(buf, 0, len)));
}

export async function hashPassword(password: string, salt: string): Promise<string> {
  const material = await crypto.subtle.importKey(
    'raw',
    encoder.encode(password),
    'PBKDF2',
    false,
    ['deriveBits'],
  );
  const bits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt: encoder.encode(salt), iterations: 60000, hash: 'SHA-256' },
    material,
    256,
  );
  return bufToB64(bits, 32);
}

export async function verifyPassword(
  password: string,
  salt: string,
  expectedHash: string,
): Promise<boolean> {
  const actual = await hashPassword(password, salt);
  return timingSafeEqual(actual, expectedHash);
}

/** Constant-time string comparison for secrets (tokens, webhook secrets). */
export function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export function safeJson(data: unknown): string {
  return JSON.stringify(data);
}
