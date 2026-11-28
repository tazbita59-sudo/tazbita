import { Module } from '@nestjs/common';
import { JwtKeysService } from './jwt-keys.service';

/**
 * A single instance of the keypair must exist: if AuthModule and JwtModule each
 * constructed their own, tokens signed by one would not verify with the other.
 */
@Module({
  providers: [JwtKeysService],
  exports: [JwtKeysService],
})
export class JwtKeysModule {}
