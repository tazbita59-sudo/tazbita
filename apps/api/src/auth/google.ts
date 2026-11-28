import { createPublicKey, verify as verifySignature } from 'node:crypto';
import { ApiError } from '../common/api-error';

/**
 * Google Identity verification (docs/07 §2).
 *
 * The app obtains an ID token from Google Identity (native Google Sign-In or
 * the web one-tap prompt) and posts it here. We never trust the client: the
 * token signature, issuer, audience and expiry are all checked locally against
 * Google's published JWKS. No client secret is involved — an ID token is issued
 * for a public client id, so only `GOOGLE_CLIENT_ID` is required.
 */

export interface GoogleIdentity {
  sub: string;
  email: string;
  emailVerified: boolean;
  name?: string;
  picture?: string;
}

interface Jwk {
  kid?: string;
  kty?: string;
  alg?: string;
  n?: string;
  e?: string;
}

const JWKS_URL = 'https://www.googleapis.com/oauth2/v3/certs';
const VALID_ISSUERS = new Set(['accounts.google.com', 'https://accounts.google.com']);
const CLOCK_SKEW_SECONDS = 60;

let cache: { keys: Jwk[]; expiresAt: number } = { keys: [], expiresAt: 0 };

/** Comma-separated so web + android + ios client ids can all be accepted. */
export function googleClientIds(): string[] {
  return (process.env.GOOGLE_CLIENT_ID ?? '')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
}

export function isGoogleConfigured(): boolean {
  return googleClientIds().length > 0;
}

async function googleKeys(forceRefresh = false): Promise<Jwk[]> {
  if (!forceRefresh && cache.expiresAt > Date.now() && cache.keys.length > 0) return cache.keys;

  let response: Response;
  try {
    response = await fetch(JWKS_URL, { signal: AbortSignal.timeout(8000) });
  } catch {
    throw new ApiError(
      503,
      'GOOGLE_UNAVAILABLE',
      'Could not reach Google to verify the sign-in.',
      'تعذر الوصول إلى جوجل للتحقق من تسجيل الدخول.',
    );
  }
  if (!response.ok) {
    throw new ApiError(
      503,
      'GOOGLE_UNAVAILABLE',
      'Could not reach Google to verify the sign-in.',
      'تعذر الوصول إلى جوجل للتحقق من تسجيل الدخول.',
    );
  }

  const body = (await response.json()) as { keys?: Jwk[] };
  const keys = Array.isArray(body.keys) ? body.keys : [];
  // Google rotates these keys; honour the cache header when it is present.
  const maxAge = Number((response.headers.get('cache-control') ?? '').match(/max-age=(\d+)/)?.[1] ?? 3600);
  cache = { keys, expiresAt: Date.now() + maxAge * 1000 };
  return keys;
}

function invalid(reason: string): ApiError {
  return new ApiError(401, 'GOOGLE_TOKEN_INVALID', reason, 'انتهت صلاحية تسجيل الدخول بجوجل. حاول مرة أخرى.');
}

/**
 * Verifies a Google ID token and returns the identity it proves.
 * Throws [ApiError] 503 when the API has no client id configured.
 */
export async function verifyGoogleIdToken(idToken: string): Promise<GoogleIdentity> {
  const clientIds = googleClientIds();
  if (clientIds.length === 0) {
    throw new ApiError(
      503,
      'GOOGLE_NOT_CONFIGURED',
      'Google sign-in is not configured on this server.',
      'تسجيل الدخول بجوجل غير مُهيأ على السيرفر.',
    );
  }

  const parts = idToken.split('.');
  if (parts.length !== 3) throw invalid('Malformed Google token.');

  let header: { alg?: string; kid?: string };
  let payload: Record<string, unknown>;
  try {
    header = JSON.parse(Buffer.from(parts[0], 'base64url').toString('utf8'));
    payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
  } catch {
    throw invalid('Malformed Google token.');
  }
  if (header.alg !== 'RS256' || !header.kid) throw invalid('Unsupported Google token.');

  let key = (await googleKeys()).find((candidate) => candidate.kid === header.kid);
  // Unknown kid usually means Google rotated the keys after our cache was filled.
  if (!key) key = (await googleKeys(true)).find((candidate) => candidate.kid === header.kid);
  if (!key) throw invalid('Unknown Google signing key.');

  const signatureOk = verifySignature(
    'RSA-SHA256',
    Buffer.from(`${parts[0]}.${parts[1]}`),
    createPublicKey({ key: key as unknown as { kty: string; n: string; e: string }, format: 'jwk' }),
    Buffer.from(parts[2], 'base64url'),
  );
  if (!signatureOk) throw invalid('Bad Google token signature.');

  const issuer = String(payload.iss ?? '');
  if (!VALID_ISSUERS.has(issuer)) throw invalid('Unexpected token issuer.');

  const audience = Array.isArray(payload.aud) ? payload.aud.map(String) : [String(payload.aud ?? '')];
  if (!audience.some((value) => clientIds.includes(value))) throw invalid('Token was issued for another app.');

  const expiresAt = Number(payload.exp ?? 0);
  if (!Number.isFinite(expiresAt) || expiresAt * 1000 + CLOCK_SKEW_SECONDS * 1000 < Date.now()) {
    throw invalid('The Google token has expired.');
  }

  const sub = typeof payload.sub === 'string' ? payload.sub : '';
  const email = typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : '';
  const emailVerified = payload.email_verified === true || payload.email_verified === 'true';
  if (!sub || !email) throw invalid('The Google token has no email address.');
  if (!emailVerified) {
    throw new ApiError(
      403,
      'GOOGLE_EMAIL_UNVERIFIED',
      'This Google account has no verified email address.',
      'حساب جوجل هذا لا يحتوي على بريد إلكتروني مُتحقق منه.',
    );
  }

  return {
    sub,
    email,
    emailVerified,
    name: typeof payload.name === 'string' ? payload.name : undefined,
    picture: typeof payload.picture === 'string' ? payload.picture : undefined,
  };
}
