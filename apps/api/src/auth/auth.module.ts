import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { JwtKeysModule } from './jwt-keys.module';
import { JwtKeysService } from './jwt-keys.service';
import { UsersController } from '../users/users.controller';

@Module({
  imports: [
    JwtKeysModule,
    JwtModule.registerAsync({
      imports: [JwtKeysModule],
      inject: [JwtKeysService],
      useFactory: (keys: JwtKeysService) => ({ publicKey: keys.publicKey }),
    }),
  ],
  controllers: [AuthController, UsersController],
  providers: [AuthService],
  exports: [AuthService, JwtKeysModule],
})
export class AuthModule {}
