import { Body, Controller, Delete, Get, Patch, Post, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { z } from 'zod';
import { ApiError, notFound, ZodPipe } from '../common/api-error';
import { JwtAuthGuard, CurrentPrincipal, Principal } from '../auth/auth.guard';
import { StoreService } from '../store/store.service';

/** 4 MB ceiling for a cover banner — wider than a photo, still phone-friendly. */
const MAX_COVER_BYTES = 4 * 1024 * 1024;

const ALLOWED_IMAGE_MIME = ['image/jpeg', 'image/png', 'image/webp'];

/** `+20 40 333 9999` / `0020...` / `0403339999` all land on the same local form. */
function businessPhoneDigits(value: string): string {
  const digits = value.replace(/[^\d+]/g, '');
  if (digits.startsWith('+20')) return `0${digits.slice(3)}`;
  if (digits.startsWith('0020')) return `0${digits.slice(4)}`;
  return digits;
}

/** Only the business owner or a manager may rewrite what the directory shows. */
const EDIT_ROLES = ['OWNER', 'MANAGER'];

const updateBusinessSchema = z
  .object({
    name: z.string().trim().min(2).max(120).optional(),
    /** A shop's public number: mobiles (01x) and landlines (0xx) are both valid. */
    phone: z
      .string()
      .trim()
      .refine((value) => /^0\d{7,9}$/.test(businessPhoneDigits(value)), {
        message: 'Enter a valid Egyptian phone number.',
      })
      .optional(),
    description: z.string().trim().max(600).optional(),
  })
  .strict();

const uploadCoverSchema = z
  .object({
    filename: z.string().trim().min(1).max(160),
    mimeType: z.string().trim().refine((value) => ALLOWED_IMAGE_MIME.includes(value), {
      message: 'Only JPEG, PNG or WebP images are accepted.',
    }),
    contentBase64: z.string().min(1),
  })
  .strict();

/** The signed-in account's own business profile (restaurant / supplier). */
@Controller('v1/business')
@UseGuards(JwtAuthGuard)
export class BusinessController {
  constructor(private readonly store: StoreService) {}

  @Get('me')
  me(@CurrentPrincipal() principal: Principal) {
    const { business, memberRole } = this.requireBusiness(principal);
    const cover = this.store.coverFor(business.id);
    return {
      id: business.id,
      kind: business.kind,
      name: business.tradeName,
      legalName: business.legalName,
      phone: business.phone,
      description: business.description ?? '',
      cityId: business.cityId,
      verificationStatus: business.verificationStatus,
      memberRole,
      cover: cover
        ? {
            path: '/v1/business/me/cover',
            updatedAt: cover.uploadedAt.toISOString(),
          }
        : null,
    };
  }

  @Patch('me')
  update(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(updateBusinessSchema)) body: z.infer<typeof updateBusinessSchema>,
  ) {
    const { business, memberRole } = this.requireBusiness(principal);
    if (!EDIT_ROLES.includes(memberRole)) {
      throw new ApiError(
        403,
        'FORBIDDEN_ROLE',
        'Only the owner or a manager can edit the business profile.',
        'تعديل بيانات النشاط متاح للمالك أو المدير فقط.',
      );
    }

    if (body.name !== undefined && body.name !== business.tradeName) {
      const taken = [...this.store.businesses.values()].some(
        (other) => other.id !== business.id && other.tradeName.trim() === body.name,
      );
      if (taken) {
        throw new ApiError(
          409,
          'NAME_TAKEN',
          'Another business already uses this name.',
          'الاسم ده مستخدم لنشاط تاني.',
        );
      }
      business.tradeName = body.name;
    }
    if (body.phone !== undefined) business.phone = businessPhoneDigits(body.phone);
    if (body.description !== undefined) business.description = body.description;

    this.store.audit({
      actorId: principal.userId,
      actorType: 'USER',
      action: 'business.profile.updated',
      subjectType: 'business',
      subjectId: business.id,
    });

    return {
      ok: true,
      id: business.id,
      name: business.tradeName,
      phone: business.phone,
      description: business.description ?? '',
    };
  }

  // ── cover banner ─────────────────────────────────────────────────────────

  @Post('me/cover')
  uploadCover(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(uploadCoverSchema)) body: z.infer<typeof uploadCoverSchema>,
  ) {
    const { business } = this.requireBusiness(principal);
    const raw = body.contentBase64.includes(',')
      ? body.contentBase64.slice(body.contentBase64.indexOf(',') + 1)
      : body.contentBase64;
    const content = Buffer.from(raw, 'base64');

    if (content.length === 0) {
      throw new ApiError(422, 'EMPTY_FILE', 'The file is empty.', 'الملف فارغ.');
    }
    if (content.length > MAX_COVER_BYTES) {
      throw new ApiError(413, 'FILE_TOO_LARGE', 'The image exceeds 4 MB.', 'حجم الصورة أكبر من 4 ميجابايت.');
    }

    // One cover per business: re-uploading replaces the banner everywhere.
    for (const [id, document] of this.store.documents) {
      if (document.ownerUserId === business.id && document.kind === 'COVER') {
        this.store.documents.delete(id);
      }
    }

    const cover = {
      id: this.store.newId('doc'),
      ownerUserId: business.id,
      kind: 'COVER' as const,
      filename: body.filename,
      mimeType: body.mimeType,
      sizeBytes: content.length,
      content,
      uploadedAt: new Date(),
    };
    this.store.documents.set(cover.id, cover);

    return {
      ok: true,
      path: '/v1/business/me/cover',
      updatedAt: cover.uploadedAt.toISOString(),
    };
  }

  @Delete('me/cover')
  deleteCover(@CurrentPrincipal() principal: Principal) {
    const { business } = this.requireBusiness(principal);
    for (const [id, document] of this.store.documents) {
      if (document.ownerUserId === business.id && document.kind === 'COVER') {
        this.store.documents.delete(id);
      }
    }
    return { ok: true };
  }

  @Get('me/cover')
  readCover(@CurrentPrincipal() principal: Principal, @Res() res: Response): void {
    const { business } = this.requireBusiness(principal);
    const cover = this.store.coverFor(business.id);
    if (!cover) throw notFound('Cover');
    res.setHeader('content-type', cover.mimeType);
    res.setHeader('content-length', String(cover.content.length));
    res.setHeader('cache-control', 'private, max-age=300');
    res.end(cover.content);
  }

  private requireBusiness(principal: Principal) {
    const membership = this.store.businessFor(principal.userId);
    if (!membership) {
      throw new ApiError(404, 'NO_BUSINESS', 'This account has no business profile.', 'الحساب ده مش مرتبط بنشاط.');
    }
    return membership;
  }
}
