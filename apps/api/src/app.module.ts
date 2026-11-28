import { Controller, Get, Module } from '@nestjs/common';
import { AdminModule } from './admin/admin.module';
import { AuthModule } from './auth/auth.module';
import { BusinessModule } from './business/business.module';
import { CatalogModule } from './catalog/catalog.module';
import { MediaModule } from './media/media.module';
import { RecruitmentModule } from './recruitment/recruitment.module';
import { RestaurantModule } from './restaurant/restaurant.module';
import { SupplierModule } from './supplier/supplier.module';
import { StoreModule } from './store/store.module';

@Controller()
export class HealthController {
  @Get('health')
  health() {
    return { status: 'ok', service: 'marketplace-api', persistence: process.env.PERSISTENCE ?? 'memory' };
  }
}

@Module({
  imports: [
    StoreModule,
    AuthModule,
    BusinessModule,
    CatalogModule,
    MediaModule,
    AdminModule,
    RecruitmentModule,
    RestaurantModule,
    SupplierModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
