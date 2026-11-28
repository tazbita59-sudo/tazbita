import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CapabilityGuard, JwtAuthGuard } from '../auth/auth.guard';
import { AdminController } from './admin.controller';

@Module({
  imports: [AuthModule],
  controllers: [AdminController],
  providers: [JwtAuthGuard, CapabilityGuard],
})
export class AdminModule {}
