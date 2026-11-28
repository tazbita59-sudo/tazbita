import { Global, Module } from '@nestjs/common';
import { PersistenceService } from './persistence.service';
import { StoreService } from './store.service';

@Global()
@Module({
  providers: [StoreService, PersistenceService],
  exports: [StoreService, PersistenceService],
})
export class StoreModule {}
