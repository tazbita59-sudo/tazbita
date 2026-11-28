import { Controller, Get, Param, Query, Res } from '@nestjs/common';
import { Response } from 'express';
import { ApiError, notFound } from '../common/api-error';
import { StoreService } from '../store/store.service';
import { DocumentLinksService } from './document-links.service';

/**
 * Serves a document through a signed link (see DocumentLinksService).
 *
 * `?download=1` forces a save; otherwise the browser renders it in place, which
 * is how a CV opens on a phone that has no file manager wired to the app.
 */
@Controller('v1/public')
export class PublicDocumentsController {
  constructor(
    private readonly store: StoreService,
    private readonly links: DocumentLinksService,
  ) {}

  @Get('documents/:token')
  serve(@Param('token') token: string, @Query('download') download: string | undefined, @Res() res: Response): void {
    const resolved = this.links.resolve(token);
    if (!resolved) {
      throw new ApiError(
        410,
        'LINK_EXPIRED',
        'This document link has expired.',
        'انتهت صلاحية الرابط، افتح السيرة الذاتية مرة أخرى من التطبيق.',
      );
    }

    const document = this.store.documents.get(resolved.documentId);
    if (!document) throw notFound('Document');

    const inline = download !== '1';
    res.setHeader('content-type', document.mimeType || 'application/octet-stream');
    res.setHeader('content-length', String(document.content.length));
    res.setHeader('cache-control', 'private, no-store');
    res.setHeader(
      'content-disposition',
      `${inline ? 'inline' : 'attachment'}; filename*=UTF-8''${encodeURIComponent(document.filename)}`,
    );
    res.end(document.content);
  }
}