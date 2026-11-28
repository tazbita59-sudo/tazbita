import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CapabilityGuard, JwtAuthGuard } from '../auth/auth.guard';
import { SupplierController } from './supplier.controller';

@Module({
  imports: [AuthModule],
  controllers: [SupplierController],
  providers: [JwtAuthGuard, CapabilityGuard],
})
export class SupplierModule {}
