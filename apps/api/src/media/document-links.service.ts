import { Injectable } from '@nestjs/common';
import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

/** Long enough to read a profile and save the file, short enough to stay private. */
const LINK_TTL_SECONDS = 60 * 60;

/**
 * Signed, expiring links to a private document.
 *
 * A CV is fetched by the app with the session token, but the phone has no PDF
 * viewer to hand the bytes to. So the server mints a link that carries its own
 * proof: the browser can open it, the recipient can save it, and the link dies
 * on its own. It only ever names one document — there is nothing to enumerate.
 */
@Injectable()
export class DocumentLinksService {
  // Ephemeral on purpose: a restart invalidates every outstanding CV link.
  private readonly secret = randomBytes(32);

  viewUrl(documentId: string): string {
    return this.build(documentId, false);
  }

  downloadUrl(documentId: string): string {
    return this.build(documentId, true);
  }

  /** Returns the document id the token was minted for, or null if it is forged/expired. */
  resolve(token: string): { documentId: string } | null {
    let decoded: string;
    try {
      decoded = Buffer.from(token, 'base64url').toString('utf8');
    } catch {
      return null;
    }

    const parts = decoded.split('.');
    if (parts.length !== 3) return null;
    const [expiresRaw, documentId, signature] = parts;

    const expires = Number(expiresRaw);
    if (!documentId || !Number.isFinite(expires) || expires < Math.floor(Date.now() / 1000)) return null;

    const expected = this.sign(`${expiresRaw}.${documentId}`);
    if (expected.length !== signature.length) return null;
    if (!timingSafeEqual(Buffer.from(expected), Buffer.from(signature))) return null;

    return { documentId };
  }

  private build(documentId: string, download: boolean): string {
    const expires = Math.floor(Date.now() / 1000) + LINK_TTL_SECONDS;
    const signature = this.sign(`${expires}.${documentId}`);
    const token = Buffer.from(`${expires}.${documentId}.${signature}`).toString('base64url');
    return `/v1/public/documents/${token}${download ? '?download=1' : ''}`;
  }

  private sign(payload: string): string {
    return createHmac('sha256', this.secret).update(payload).digest('base64url');
  }
}