import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { JwtAuthGuard } from '../auth/auth.guard';
import { BusinessController } from './business.controller';

@Module({
  imports: [AuthModule],
  controllers: [BusinessController],
  providers: [JwtAuthGuard],
})
export class BusinessModule {}
