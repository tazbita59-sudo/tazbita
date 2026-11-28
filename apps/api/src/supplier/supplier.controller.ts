import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { z } from 'zod';
import { CapabilityGuard, CurrentPrincipal, JwtAuthGuard, Principal, RequireAccountType, RequireCaps } from '../auth/auth.guard';
import { ApiError, notFound, ZodPipe } from '../common/api-error';
import { PRODUCT_CATEGORIES, PRODUCT_UNITS, categoryName } from '../catalog/product-categories';
import { Product, StoreService } from '../store/store.service';
import { SheetFormatError, parseProductSheet } from './product-import';

const priceUnit = z.enum(['KG', 'GRAM', 'LITER', 'ML', 'PIECE', 'PACK', 'BOX', 'CARTON', 'SACK', 'DOZEN']);
const availability = z.enum(['AVAILABLE', 'OUT_OF_STOCK']);

const productBody = {
  name: z.string().trim().min(2).max(120),
  description: z.string().trim().max(1_000).optional(),
  categoryId: z.string().trim().min(1).max(40).optional(),
  unit: priceUnit,
  /** Minor units: 12.50 EGP = 1250. Positive by definition (spec: أسعار موجبة). */
  priceMinor: z.number().int().min(1).max(100_000_000),
  availability: availability.default('AVAILABLE'),
  minOrderQuantity: z.number().int().min(1).max(100_000).optional(),
};

const createProductSchema = z.object(productBody).refine(() => true);
const updateProductSchema = z
  .object({
    name: productBody.name.optional(),
    description: productBody.description,
    categoryId: productBody.categoryId,
    unit: priceUnit.optional(),
    priceMinor: productBody.priceMinor.optional(),
    availability: availability.optional(),
    minOrderQuantity: productBody.minOrderQuantity,
  })
  .strict()
  .refine((value) => Object.keys(value).length > 0, 'لا يوجد بيانات للتعديل.');

const availabilitySchema = z.object({ availability });

const importSchema = z.object({
  filename: z.string().trim().min(1).max(200),
  contentBase64: z.string().min(16),
});

const MAX_SHEET_BYTES = 4 * 1024 * 1024;
const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
const IMAGE_MIME = ['image/jpeg', 'image/png', 'image/webp'];

const imageSchema = z.object({
  filename: z.string().trim().min(1).max(200),
  mimeType: z.string().trim().min(3).max(60),
  contentBase64: z.string().min(16),
});

const listQuerySchema = z.object({
  status: z.enum(['DRAFT', 'PENDING_REVIEW', 'PUBLISHED', 'HIDDEN', 'OUT_OF_STOCK', 'REJECTED', 'ALL']).optional(),
  q: z.string().trim().max(80).optional(),
  limit: z.coerce.number().int().min(1).max(200).default(100),
  offset: z.coerce.number().int().min(0).default(0),
});

@Controller('v1/supplier')
@UseGuards(JwtAuthGuard, CapabilityGuard)
@RequireAccountType('SUPPLIER')
export class SupplierController {
  constructor(private readonly store: StoreService) {}

  @Get('products')
  @RequireCaps('products.manage')
  list(
    @CurrentPrincipal() principal: Principal,
    @Query(new ZodPipe(listQuerySchema)) query: z.infer<typeof listQuerySchema>,
  ) {
    const tenantId = this.requireBusiness(principal);
    const needle = query.q?.toLowerCase();
    const all = this.productsFor(tenantId);
    const visible = all
      .filter((product) => (query.status && query.status !== 'ALL' ? product.status === query.status : product.status !== 'HIDDEN'))
      .filter((product) => !needle || product.name.toLowerCase().includes(needle))
      .sort((a, b) => (b.updatedAt?.getTime() ?? 0) - (a.updatedAt?.getTime() ?? 0));

    return {
      data: visible.slice(query.offset, query.offset + query.limit).map((product) => this.payload(product)),
      counts: {
        total: all.length,
        published: all.filter((product) => product.status === 'PUBLISHED').length,
        pending: all.filter((product) => product.status === 'PENDING_REVIEW').length,
        outOfStock: all.filter((product) => product.availability === 'OUT_OF_STOCK').length,
      },
      categories: PRODUCT_CATEGORIES,
      units: PRODUCT_UNITS,
      page: { total: visible.length, limit: query.limit, offset: query.offset },
    };
  }

  @Post('products')
  @HttpCode(201)
  @RequireCaps('products.manage')
  create(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(createProductSchema)) body: z.infer<typeof createProductSchema>,
  ) {
    const tenantId = this.requireBusiness(principal);
    const now = new Date();
    const product: Product = {
      id: this.store.newId('prd'),
      supplierId: tenantId,
      name: body.name,
      description: body.description ?? '',
      categoryId: body.categoryId ?? 'pcat_other',
      priceMinor: body.priceMinor,
      contactForPrice: false,
      priceUnit: body.unit,
      minOrderQuantity: body.minOrderQuantity ?? 1,
      availability: body.availability,
      status: 'PUBLISHED',
      updatedAt: now,
    };
    this.store.products.set(product.id, product);
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'SUPPLIER',
      action: 'product.created',
      subjectType: 'PRODUCT',
      subjectId: product.id,
      metadata: { name: product.name, priceMinor: product.priceMinor },
      occurredAt: now,
    });
    return this.payload(product);
  }

  /**
   * Bulk create from an Excel/CSV sheet. Rows are validated individually so one
   * bad line never blocks the rest; the response is the report the app shows.
   */
  @Post('products/import')
  @HttpCode(200)
  @RequireCaps('products.manage')
  importProducts(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(importSchema)) body: z.infer<typeof importSchema>,
  ) {
    const tenantId = this.requireBusiness(principal);
    const raw = body.contentBase64.includes(',')
      ? body.contentBase64.slice(body.contentBase64.indexOf(',') + 1)
      : body.contentBase64;
    const buffer = Buffer.from(raw, 'base64');
    if (buffer.length === 0) throw new ApiError(422, 'EMPTY_FILE', 'The file is empty.', 'الملف فارغ.');
    if (buffer.length > MAX_SHEET_BYTES) {
      throw new ApiError(413, 'FILE_TOO_LARGE', 'The sheet exceeds 4 MB.', 'حجم الشيت أكبر من 4 ميجابايت.');
    }

    let rows;
    try {
      rows = parseProductSheet(buffer);
    } catch (error) {
      if (error instanceof SheetFormatError) {
        throw new ApiError(422, 'INVALID_SHEET', error.message, error.message);
      }
      throw error;
    }

    const existing = this.productsFor(tenantId);
    const takenNames = new Set(existing.map((product) => product.name.trim().toLowerCase()));
    const limit = principal.session.limits?.products;
    const max = limit?.max ?? -1;
    let used = existing.length;
    const now = new Date();
    const created: Product[] = [];
    const errors: Array<{ row: number; message: string }> = [];

    for (const row of rows) {
      if (row.errors.length > 0) {
        errors.push({ row: row.rowNumber, message: row.errors.join(' ') });
        continue;
      }
      const key = (row.name ?? '').trim().toLowerCase();
      if (takenNames.has(key)) {
        errors.push({ row: row.rowNumber, message: `«${row.name}» موجود عندك بالفعل — اتراح.` });
        continue;
      }
      if (max >= 0 && used >= max) {
        errors.push({ row: row.rowNumber, message: `تجاوزت حد باقة الاشتراك (${max} منتج).` });
        continue;
      }
      const product: Product = {
        id: this.store.newId('prd'),
        supplierId: tenantId,
        name: row.name!,
        description: row.description ?? '',
        categoryId: row.categoryId!,
        priceMinor: row.priceMinor ?? null,
        contactForPrice: row.contactForPrice ?? false,
        priceUnit: row.unit!,
        minOrderQuantity: row.minOrderQuantity ?? 1,
        availability: row.availability ?? 'AVAILABLE',
        status: 'PUBLISHED',
        updatedAt: now,
      };
      this.store.products.set(product.id, product);
      takenNames.add(key);
      used += 1;
      created.push(product);
    }

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'SUPPLIER',
      action: 'product.imported',
      subjectType: 'BUSINESS',
      subjectId: tenantId,
      metadata: { filename: body.filename, created: created.length, failed: errors.length },
      occurredAt: now,
    });

    return {
      imported: created.length,
      failed: errors.length,
      errors: errors.slice(0, 50),
      products: created.map((product) => this.payload(product)),
    };
  }

  /** Optional catalogue photo; bytes are stored once and served from a public path. */
  @Post('products/:id/image')
  @HttpCode(200)
  @RequireCaps('products.manage')
  uploadImage(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(imageSchema)) body: z.infer<typeof imageSchema>,
  ) {
    const product = this.requireProduct(principal, id);
    if (!IMAGE_MIME.includes(body.mimeType)) {
      throw new ApiError(415, 'UNSUPPORTED_TYPE', 'Use a JPG, PNG or WebP image.', 'الصورة لازم تكون JPG أو PNG أو WebP.');
    }
    const raw = body.contentBase64.includes(',')
      ? body.contentBase64.slice(body.contentBase64.indexOf(',') + 1)
      : body.contentBase64;
    const content = Buffer.from(raw, 'base64');
    if (content.length === 0) throw new ApiError(422, 'EMPTY_FILE', 'The image is empty.', 'الصورة فارغة.');
    if (content.length > MAX_IMAGE_BYTES) {
      throw new ApiError(413, 'FILE_TOO_LARGE', 'The image exceeds 2 MB.', 'حجم الصورة أكبر من 2 ميجابايت.');
    }

    if (product.imageDocumentId) this.store.documents.delete(product.imageDocumentId);
    const document = {
      id: this.store.newId('doc'),
      ownerUserId: principal.userId,
      kind: 'PRODUCT_IMAGE' as const,
      filename: body.filename,
      mimeType: body.mimeType,
      sizeBytes: content.length,
      content,
      uploadedAt: new Date(),
    };
    this.store.documents.set(document.id, document);
    product.imageDocumentId = document.id;
    product.imageUrl = `/api/v1/media/product/${product.id}`;
    product.updatedAt = new Date();
    return this.payload(product);
  }

  @Delete('products/:id/image')
  @RequireCaps('products.manage')
  removeImage(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const product = this.requireProduct(principal, id);
    if (product.imageDocumentId) this.store.documents.delete(product.imageDocumentId);
    product.imageDocumentId = undefined;
    product.imageUrl = undefined;
    product.updatedAt = new Date();
    return this.payload(product);
  }

  @Patch('products/:id')
  @RequireCaps('products.manage')
  update(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(updateProductSchema)) body: z.infer<typeof updateProductSchema>,
  ) {
    const product = this.requireProduct(principal, id);
    const before = { ...product };
    if (body.name !== undefined) product.name = body.name;
    if (body.description !== undefined) product.description = body.description;
    if (body.categoryId !== undefined) product.categoryId = body.categoryId;
    if (body.unit !== undefined) product.priceUnit = body.unit;
    if (body.priceMinor !== undefined) product.priceMinor = body.priceMinor;
    if (body.availability !== undefined) product.availability = body.availability;
    if (body.minOrderQuantity !== undefined) product.minOrderQuantity = body.minOrderQuantity;
    product.updatedAt = new Date();

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'SUPPLIER',
      action: before.priceMinor !== product.priceMinor ? 'product.price_change' : 'product.updated',
      subjectType: 'PRODUCT',
      subjectId: product.id,
      metadata: { before: { priceMinor: before.priceMinor }, after: { priceMinor: product.priceMinor } },
      occurredAt: product.updatedAt,
    });
    return this.payload(product);
  }

  @Patch('products/:id/availability')
  @RequireCaps('products.manage')
  toggleAvailability(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(availabilitySchema)) body: z.infer<typeof availabilitySchema>,
  ) {
    const product = this.requireProduct(principal, id);
    product.availability = body.availability;
    product.updatedAt = new Date();
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'SUPPLIER',
      action: 'product.availability_change',
      subjectType: 'PRODUCT',
      subjectId: product.id,
      metadata: { availability: body.availability },
      occurredAt: product.updatedAt,
    });
    return this.payload(product);
  }

  /** "Delete" hides the product from the directory; the record stays for history. */
  @Delete('products/:id')
  @RequireCaps('products.manage')
  hide(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const product = this.requireProduct(principal, id);
    product.status = 'HIDDEN';
    product.updatedAt = new Date();
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'SUPPLIER',
      action: 'product.hidden',
      subjectType: 'PRODUCT',
      subjectId: product.id,
      occurredAt: product.updatedAt,
    });
    return { ok: true, id: product.id, status: product.status };
  }

  @Post('products/:id/restore')
  @HttpCode(200)
  @RequireCaps('products.manage')
  restore(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const product = this.requireProduct(principal, id);
    product.status = 'PUBLISHED';
    product.updatedAt = new Date();
    return this.payload(product);
  }

  private requireBusiness(principal: Principal): string {
    const business = principal.session.business;
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');
    return business.id;
  }

  private productsFor(tenantId: string): Product[] {
    return [...this.store.products.values()].filter((product) => product.supplierId === tenantId);
  }

  private requireProduct(principal: Principal, id: string): Product {
    const product = this.store.products.get(id);
    // Another supplier's product is a 404, never a 403.
    if (!product || product.supplierId !== this.requireBusiness(principal)) throw notFound('Product');
    return product;
  }

  private payload(product: Product) {
    return {
      id: product.id,
      name: product.name,
      description: product.description ?? '',
      categoryId: product.categoryId,
      categoryNameAr: categoryName(product.categoryId, 'ar'),
      unit: product.priceUnit,
      priceMinor: product.priceMinor,
      currency: 'EGP',
      availability: product.availability ?? 'AVAILABLE',
      minOrderQuantity: product.minOrderQuantity,
      status: product.status,
      updatedAt: (product.updatedAt ?? new Date()).toISOString(),
      imageUrl: product.imageUrl ?? null,
      canEdit: product.status !== 'HIDDEN',
    };
  }
}
