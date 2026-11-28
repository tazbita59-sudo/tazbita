import { Module } from '@nestjs/common';
import { DocumentLinksService } from './document-links.service';
import { PublicDocumentsController } from './public-documents.controller';

@Module({
  controllers: [PublicDocumentsController],
  providers: [DocumentLinksService],
  exports: [DocumentLinksService],
})
export class MediaModule {}