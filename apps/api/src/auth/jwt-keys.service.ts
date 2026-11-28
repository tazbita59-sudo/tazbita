import { Injectable, Logger } from '@nestjs/common';
import { generateKeyPairSync } from 'node:crypto';
import { readFileSync } from 'node:fs';

/**
 * RS256 keys for access tokens.
 *
 * Development: an ephemeral in-process keypair is generated at boot, so tokens
 * are invalid after a restart (expected, and a useful nudge not to hardcode).
 * Staging/production: provide JWT_PRIVATE_KEY_PATH / JWT_PUBLIC_KEY_PATH.
 */
@Injectable()
export class JwtKeysService {
  private readonly logger = new Logger(JwtKeysService.name);
  readonly privateKey: string;
  readonly publicKey: string;
  readonly ephemeral: boolean;

  constructor() {
    // Hosts that only expose environment variables (Render, Cloud Run, ...) can
    // pass the PEM itself; "\n" is unescaped so it survives single-line values.
    const inlinePrivate = process.env.JWT_PRIVATE_KEY;
    const inlinePublic = process.env.JWT_PUBLIC_KEY;
    if (inlinePrivate && inlinePublic) {
      this.privateKey = inlinePrivate.replace(/\\n/g, '\n');
      this.publicKey = inlinePublic.replace(/\\n/g, '\n');
      this.ephemeral = false;
      this.logger.log('RS256 keypair loaded from environment variables — sessions survive restarts');
      return;
    }

    const privatePath = process.env.JWT_PRIVATE_KEY_PATH;
    const publicPath = process.env.JWT_PUBLIC_KEY_PATH;

    if (privatePath && publicPath) {
      this.privateKey = readFileSync(privatePath, 'utf8');
      this.publicKey = readFileSync(publicPath, 'utf8');
      this.ephemeral = false;
      this.logger.log(`RS256 keypair loaded from ${privatePath} — sessions survive restarts`);
      return;
    }

    const pair = generateKeyPairSync('rsa', {
      modulusLength: 2048,
      publicKeyEncoding: { type: 'spki', format: 'pem' },
      privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    });
    this.privateKey = pair.privateKey;
    this.publicKey = pair.publicKey;
    this.ephemeral = true;
    this.logger.warn('RS256 keypair generated in memory — tokens die with this process');

    if (process.env.NODE_ENV === 'production') {
      this.logger.error(
        'Generating an ephemeral JWT keypair in production. Set JWT_PRIVATE_KEY_PATH/JWT_PUBLIC_KEY_PATH.',
      );
    }
  }
}
