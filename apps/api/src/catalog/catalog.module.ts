import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CapabilityGuard, JwtAuthGuard } from '../auth/auth.guard';
import { CatalogController } from './catalog.controller';

@Module({
  imports: [AuthModule],
  controllers: [CatalogController],
  providers: [JwtAuthGuard, CapabilityGuard],
})
export class CatalogModule {}
