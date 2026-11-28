import { Body, Controller, Get, HttpCode, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { z } from 'zod';
import { ApiError, ZodPipe } from '../common/api-error';
import { AuthService } from '../auth/auth.service';
import { createAccountSchema, provisionAccountSchema } from '../auth/auth.schemas';
import { CurrentPrincipal, JwtAuthGuard, CapabilityGuard, Principal, RequireAccountType, RequireCaps } from '../auth/auth.guard';
import { StoreService } from '../store/store.service';

const accountStatusSchema = z.object({
  status: z.enum(['ACTIVE', 'SUSPENDED']),
});

const verificationSchema = z.object({
  verificationStatus: z.enum(['UNVERIFIED', 'PENDING', 'VERIFIED']),
});

const accountsQuerySchema = z.object({
  q: z.string().trim().max(80).optional(),
  type: z.enum(['FREELANCER', 'RESTAURANT', 'SUPPLIER']).optional(),
  status: z.enum(['PENDING_OTP', 'INVITED', 'ACTIVE', 'SUSPENDED', 'DEACTIVATED']).optional(),
});

const businessesQuerySchema = z.object({
  q: z.string().trim().max(80).optional(),
  kind: z.enum(['RESTAURANT', 'SUPPLIER']).optional(),
  verification: z.enum(['UNVERIFIED', 'PENDING', 'VERIFIED']).optional(),
});

/** Case-insensitive match across the fields the admin can search by. */
function matches(haystack: Array<string | undefined>, needle?: string): boolean {
  if (!needle) return true;
  const q = needle.trim().toLowerCase();
  if (!q) return true;
  return haystack.some((value) => (value ?? '').toLowerCase().includes(q));
}

/**
 * The ONLY way a restaurant or supplier login can be created (§2, §18 rules 5–7).
 * There is no equivalent endpoint reachable by those roles, and no mobile route
 * for account creation outside this module.
 */
@Controller('v1/admin')
@UseGuards(JwtAuthGuard, CapabilityGuard)
@RequireAccountType('ADMIN')
export class AdminController {
  constructor(
    private readonly auth: AuthService,
    private readonly store: StoreService,
  ) {}

  @Post('accounts')
  @HttpCode(201)
  @RequireCaps('admin.accounts.create')
  createAccount(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(createAccountSchema)) body: z.infer<typeof createAccountSchema>,
  ) {
    return this.auth.createBusinessAccount({
      actorId: principal.userId,
      accountType: body.accountType,
      businessId: body.businessId,
      memberRole: body.memberRole,
      fullName: body.fullName,
      phone: body.phone,
      email: body.email,
    });
  }

  /**
   * Business + owner login in one request, ACTIVE from the start so the admin can
   * hand the credentials over without an SMS activation step.
   */
  @Post('accounts/provision')
  @HttpCode(201)
  @RequireCaps('admin.accounts.create')
  provisionAccount(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(provisionAccountSchema)) body: z.infer<typeof provisionAccountSchema>,
  ) {
    return this.auth.provisionBusinessAccount({ actorId: principal.userId, ...body });
  }

  /** Headline counters for the admin overview screen. */
  @Get('stats')
  @RequireCaps('admin.accounts.manage')
  stats() {
    const users = [...this.store.users.values()].filter((u) => u.accountType !== 'ADMIN');
    const businesses = [...this.store.businesses.values()];
    const jobs = [...this.store.jobs.values()];
    const products = [...this.store.products.values()];
    const subscriptions = [...this.store.subscriptions.values()];
    const soon = Date.now() + 7 * 24 * 3600_000;

    return {
      generatedAt: new Date().toISOString(),
      data: {
        accounts: {
          total: users.length,
          freelancers: users.filter((u) => u.accountType === 'FREELANCER').length,
          restaurants: users.filter((u) => u.accountType === 'RESTAURANT').length,
          suppliers: users.filter((u) => u.accountType === 'SUPPLIER').length,
          suspended: users.filter((u) => u.status === 'SUSPENDED').length,
          invited: users.filter((u) => u.status === 'INVITED' || u.status === 'PENDING_OTP').length,
        },
        businesses: {
          restaurants: businesses.filter((b) => b.kind === 'RESTAURANT').length,
          suppliers: businesses.filter((b) => b.kind === 'SUPPLIER').length,
          verified: businesses.filter((b) => b.verificationStatus === 'VERIFIED').length,
          pending: businesses.filter((b) => b.verificationStatus === 'PENDING').length,
        },
        jobs: {
          total: jobs.length,
          published: jobs.filter((j) => j.status === 'PUBLISHED').length,
        },
        products: {
          total: products.length,
          published: products.filter((p) => p.status === 'PUBLISHED').length,
        },
        applications: { total: this.store.applications.size },
        subscriptions: {
          active: subscriptions.filter((s) => s.status === 'ACTIVE' || s.status === 'TRIAL' || s.status === 'GRACE')
            .length,
          expiringSoon: subscriptions.filter(
            (s) =>
              (s.status === 'ACTIVE' || s.status === 'TRIAL' || s.status === 'GRACE') &&
              s.expiresAt.getTime() <= soon,
          ).length,
        },
      },
      recentAudits: this.store.audits.slice(-8).reverse(),
    };
  }

  @Get('accounts')
  @RequireCaps('admin.accounts.manage')
  listAccounts(
    @Query(new ZodPipe(accountsQuerySchema)) query: z.infer<typeof accountsQuerySchema>,
  ) {
    const data = [...this.store.users.values()]
      .filter((u) => u.accountType !== 'ADMIN')
      .filter((u) => (query.type ? u.accountType === query.type : true))
      // "INVITED" covers both an issued invite and a login that never finished
      // OTP, matching how the overview counts pending activations.
      .filter((u) =>
        query.status
          ? query.status === 'INVITED'
            ? u.status === 'INVITED' || u.status === 'PENDING_OTP'
            : u.status === query.status
          : true,
      )
      .filter((u) =>
        matches([u.fullName, u.phone, u.email, u.id], query.q),
      )
      .map((u) => {
        const membership = this.store.memberships.find((m) => m.userId === u.id);
        const business = membership ? this.store.businesses.get(membership.businessId) : undefined;
        return {
          id: u.id,
          accountType: u.accountType,
          status: u.status,
          fullName: u.fullName,
          phone: u.phone,
          email: u.email ?? null,
          createdAt: u.createdAt.toISOString(),
          businessName: business?.tradeName ?? null,
          memberRole: membership?.memberRole ?? null,
        };
      });

    return { data };
  }

  /** Suspend / reactivate a login. Suspension also ends every live session. */
  @Patch('accounts/:id/status')
  @RequireCaps('admin.accounts.manage')
  updateAccountStatus(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(accountStatusSchema)) body: z.infer<typeof accountStatusSchema>,
  ) {
    const user = this.store.users.get(id);
    if (!user || user.accountType === 'ADMIN') {
      throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');
    }
    if (id === principal.userId) {
      throw new ApiError(400, 'SELF_ACTION', 'You cannot change your own status.', 'لا يمكنك تغيير حالة حسابك.');
    }

    const previous = user.status;
    user.status = body.status;
    if (body.status === 'SUSPENDED') {
      // Invalidate access tokens and refresh tokens in one step.
      user.pep += 1;
      for (const session of this.store.sessions.values()) {
        if (session.userId === id) session.revokedAt = new Date();
      }
      for (const [hash, token] of this.store.refreshTokens) {
        if (token.userId === id) this.store.refreshTokens.delete(hash);
      }
    }

    this.store.audit({
      actorId: principal.userId,
      actorType: 'ADMIN',
      action: body.status === 'SUSPENDED' ? 'account.suspended' : 'account.reactivated',
      subjectType: 'user',
      subjectId: id,
      metadata: { previous, next: body.status },
    });

    return { ok: true, id, status: user.status };
  }

  @Get('businesses')
  @RequireCaps('admin.accounts.manage')
  listBusinesses(
    @Query(new ZodPipe(businessesQuerySchema)) query: z.infer<typeof businessesQuerySchema>,
  ) {
    const data = [...this.store.businesses.values()]
      .filter((b) => (query.kind ? b.kind === query.kind : true))
      .filter((b) => (query.verification ? b.verificationStatus === query.verification : true))
      .filter((b) => matches([b.tradeName, b.legalName, b.phone, b.cityId, b.id], query.q))
      .map((b) => ({
        id: b.id,
        kind: b.kind,
        tradeName: b.tradeName,
        legalName: b.legalName,
        phone: b.phone,
        cityId: b.cityId,
        verificationStatus: b.verificationStatus,
        ownerName: this.store.users.get(b.ownerUserId)?.fullName ?? null,
        ownerId: b.ownerUserId,
      }));

    return { data };
  }

  /** Verification badge used across the directory and the public profile. */
  @Patch('businesses/:id/verification')
  @RequireCaps('admin.moderation')
  updateVerification(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(verificationSchema)) body: z.infer<typeof verificationSchema>,
  ) {
    const business = this.store.businesses.get(id);
    if (!business) {
      throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');
    }

    const previous = business.verificationStatus;
    business.verificationStatus = body.verificationStatus;

    this.store.audit({
      actorId: principal.userId,
      actorType: 'ADMIN',
      action: 'business.verification.updated',
      subjectType: 'business',
      subjectId: id,
      metadata: { previous, next: body.verificationStatus },
    });

    return { ok: true, id, verificationStatus: business.verificationStatus };
  }

  @Get('audit-logs')
  @RequireCaps('admin.audit.read')
  auditLogs(@Query('limit') limit?: string) {
    const take = Math.min(Number(limit ?? 50) || 50, 200);
    return { data: this.store.audits.slice(-take).reverse() };
  }
}
