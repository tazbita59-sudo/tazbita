import { Body, Controller, Delete, Get, Patch, Post, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { z } from 'zod';
import { ApiError, notFound, ZodPipe } from '../common/api-error';
import { updateMeSchema } from '../auth/auth.schemas';
import { CurrentPrincipal, JwtAuthGuard, Principal } from '../auth/auth.guard';
import { StoreService } from '../store/store.service';

/** 2 MB ceiling for a profile photo — big enough for a phone camera crop. */
const MAX_AVATAR_BYTES = 2 * 1024 * 1024;

const ALLOWED_IMAGE_MIME = ['image/jpeg', 'image/png', 'image/webp'];

export const uploadAvatarSchema = z
  .object({
    filename: z.string().trim().min(1).max(160),
    mimeType: z.string().trim().refine((value) => ALLOWED_IMAGE_MIME.includes(value), {
      message: 'Only JPEG, PNG or WebP images are accepted.',
    }),
    contentBase64: z.string().min(1),
  })
  .strict();

@Controller('v1/users')
@UseGuards(JwtAuthGuard)
export class UsersController {
  constructor(private readonly store: StoreService) {}

  @Get('me')
  me(@CurrentPrincipal() principal: Principal) {
    const user = this.store.users.get(principal.userId);
    if (!user) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');
    const avatar = this.store.avatarFor(user.id);
    return {
      id: user.id,
      accountType: user.accountType,
      status: user.status,
      fullName: user.fullName,
      phone: user.phone,
      email: user.email,
      locale: user.locale,
      createdAt: user.createdAt.toISOString(),
      avatar: avatar
        ? { id: avatar.id, updatedAt: avatar.uploadedAt.toISOString(), path: '/v1/users/me/avatar' }
        : null,
    };
  }

  /**
   * Only the fields in the whitelist are accepted. `accountType` (or anything
   * else) is a 422, never a silent ignore — docs/08 §1.
   */
  @Patch('me')
  update(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(updateMeSchema)) body: z.infer<typeof updateMeSchema>,
  ) {
    const user = this.store.users.get(principal.userId);
    if (!user) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');
    if (body.fullName !== undefined) user.fullName = body.fullName;
    if (body.locale !== undefined) user.locale = body.locale;
    if (body.phone !== undefined) {
      const phone = StoreService.normalizePhone(body.phone);
      const owner = this.store.usersByPhone.get(phone);
      if (owner && owner !== user.id) {
        throw new ApiError(
          409,
          'PHONE_TAKEN',
          'This mobile number is already used by another account.',
          'رقم الموبايل مستخدم في حساب تاني.',
        );
      }
      if (user.phone !== phone) {
        this.store.usersByPhone.delete(user.phone);
        user.phone = phone;
        this.store.usersByPhone.set(phone, user.id);
      }
    }
    return { ok: true, locale: user.locale, fullName: user.fullName, phone: user.phone };
  }

  // ── profile photo (required before applying) ─────────────────────────────

  @Post('me/avatar')
  uploadAvatar(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(uploadAvatarSchema)) body: z.infer<typeof uploadAvatarSchema>,
  ) {
    const raw = body.contentBase64.includes(',')
      ? body.contentBase64.slice(body.contentBase64.indexOf(',') + 1)
      : body.contentBase64;
    const content = Buffer.from(raw, 'base64');

    if (content.length === 0) {
      throw new ApiError(422, 'EMPTY_FILE', 'The file is empty.', 'الملف فارغ.');
    }
    if (content.length > MAX_AVATAR_BYTES) {
      throw new ApiError(413, 'FILE_TOO_LARGE', 'The photo exceeds 2 MB.', 'حجم الصورة أكبر من 2 ميجابايت.');
    }

    // One photo per account: re-uploading replaces it, so every surface that
    // shows the avatar always reads the same document.
    for (const [id, document] of this.store.documents) {
      if (document.ownerUserId === principal.userId && document.kind === 'AVATAR') {
        this.store.documents.delete(id);
      }
    }

    const avatar = {
      id: this.store.newId('doc'),
      ownerUserId: principal.userId,
      kind: 'AVATAR' as const,
      filename: body.filename,
      mimeType: body.mimeType,
      sizeBytes: content.length,
      content,
      uploadedAt: new Date(),
    };
    this.store.documents.set(avatar.id, avatar);

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'USER',
      action: 'user.avatar.updated',
      subjectType: 'user',
      subjectId: principal.userId,
      occurredAt: new Date(),
    });

    return {
      id: avatar.id,
      mimeType: avatar.mimeType,
      sizeBytes: avatar.sizeBytes,
      updatedAt: avatar.uploadedAt.toISOString(),
      completenessPct: this.store.profileCompleteness(principal.userId),
    };
  }

  @Delete('me/avatar')
  deleteAvatar(@CurrentPrincipal() principal: Principal) {
    const avatar = this.store.avatarFor(principal.userId);
    if (avatar) this.store.documents.delete(avatar.id);
    return { ok: true, completenessPct: this.store.profileCompleteness(principal.userId) };
  }

  @Get('me/avatar')
  ownAvatar(@CurrentPrincipal() principal: Principal, @Res() res: Response): void {
    const avatar = this.store.avatarFor(principal.userId);
    if (!avatar) throw notFound('Avatar');
    this.sendAvatar(res, avatar);
  }

  private sendAvatar(res: Response, avatar: { mimeType: string; content: Buffer }): void {
    res.setHeader('content-type', avatar.mimeType);
    res.setHeader('content-length', String(avatar.content.length));
    // A profile photo is shown to businesses the user applied to, so it may be
    // cached briefly on the device but never by shared proxies.
    res.setHeader('cache-control', 'private, max-age=300');
    res.end(avatar.content);
  }
}
