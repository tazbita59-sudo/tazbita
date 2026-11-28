import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CapabilityGuard, JwtAuthGuard } from '../auth/auth.guard';
import { MediaModule } from '../media/media.module';
import { RestaurantController } from './restaurant.controller';

@Module({
  imports: [AuthModule, MediaModule],
  controllers: [RestaurantController],
  providers: [JwtAuthGuard, CapabilityGuard],
})
export class RestaurantModule {}
