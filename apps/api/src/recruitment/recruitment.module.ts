import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CapabilityGuard, JwtAuthGuard } from '../auth/auth.guard';
import { MediaModule } from '../media/media.module';
import { RecruitmentController } from './recruitment.controller';

@Module({
  imports: [AuthModule, MediaModule],
  controllers: [RecruitmentController],
  providers: [JwtAuthGuard, CapabilityGuard],
})
export class RecruitmentModule {}
