import { Injectable, Logger } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { randomInt, randomUUID } from 'node:crypto';
import * as bcrypt from 'bcryptjs';
import { ApiError } from '../common/api-error';
import {
  AccountStatus,
  AccountType,
  Business,
  BusinessKind,
  MemberRole,
  User,
} from '../store/store.service';
import { StoreService } from '../store/store.service';
import { JwtKeysService } from './jwt-keys.service';
import { resolveCapabilities } from './capabilities';
import { verifyGoogleIdToken } from './google';

const ACCESS_TTL = Number(process.env.ACCESS_TOKEN_TTL_SECONDS ?? 900);
const REFRESH_TTL_MS = Number(process.env.REFRESH_TOKEN_TTL_DAYS ?? 30) * 86_400_000;
const MAX_ACTIVE_SESSIONS = 5;

export interface AccessTokenPayload {
  sub: string;
  typ: 'access';
  act: AccountType;
  sid: string;
  jti: string;
  pep: number;
}

export interface SessionPayload {
  user: {
    id: string;
    accountType: AccountType;
    status: AccountStatus;
    fullName: string;
    phoneMasked: string;
    email?: string;
    locale: 'ar' | 'en';
    avatarUrl?: string;
  };
  profile?: { completenessPct: number };
  business?: {
    id: string;
    kind: BusinessKind;
    name: string;
    logoUrl?: string;
    verificationStatus: string;
    memberRole: MemberRole;
  };
  subscription?: {
    planCode: string;
    planName: string;
    status: string;
    startsAt: string;
    expiresAt: string;
    daysRemaining: number;
  };
  capabilities: string[];
  /** `max: null` means unlimited — publishing is not capped for any plan. */
  limits: Record<string, { used: number; max: number | null }>;
  flags: Record<string, string | boolean>;
  version: { minSupported: string; latest: string };
}

export interface IssuedTokens {
  accessToken: string;
  refreshToken: string;
  expiresInSeconds: number;
}

@Injectable()
export class AuthService {
  private readonly logger = new Logger('Auth');
  private readonly activationSessions = new Map<string, { userId: string; expiresAt: Date }>();

  constructor(
    private readonly store: StoreService,
    private readonly jwt: JwtService,
    private readonly keys: JwtKeysService,
  ) {}

  // ── registration (the only self-serve signup) ────────────────────────────

  async registerFreelancer(input: {
    fullName: string;
    phone: string;
    email?: string;
    password: string;
    cityId: string;
    acceptedTerms: boolean;
  }) {
    const phone = StoreService.normalizePhone(input.phone);
    if (!StoreService.isValidEgyptianMobile(phone)) {
      throw new ApiError(422, 'VALIDATION_FAILED', 'Enter a valid Egyptian mobile number.', 'أدخل رقم موبايل مصري صحيح.', {
        phone: ['Must match 01[0125]xxxxxxxx'],
      });
    }

    const email = input.email?.trim().toLowerCase();
    const existing = this.store.userByPhone(phone);
    if (existing && existing.status !== 'PENDING_OTP') {
      throw new ApiError(
        409,
        'PHONE_ALREADY_REGISTERED',
        'This phone number is already registered.',
        'رقم الموبايل مسجل بالفعل.',
      );
    }
    if (email) {
      const emailOwner = this.store.userByEmail(email);
      if (emailOwner && emailOwner.id !== existing?.id) {
        throw new ApiError(
          409,
          'EMAIL_ALREADY_REGISTERED',
          'This email is already linked to another account.',
          'هذا البريد الإلكتروني مرتبط بحساب آخر.',
        );
      }
    }

    // Self-serve signup is active immediately: the account exists in the store
    // with its email attached, and the caller receives a session straight away.
    const passwordHash = await bcrypt.hash(input.password, 12);
    const user =
      existing ??
      this.store.createUser({
        accountType: 'FREELANCER',
        status: 'ACTIVE',
        fullName: input.fullName,
        phone,
        email,
        emailVerified: false,
        passwordHash,
      });
    user.status = 'ACTIVE';
    user.fullName = input.fullName;
    user.passwordHash = passwordHash;
    if (email && !user.email) {
      user.email = email;
      this.store.usersByEmail.set(email, user.id);
    }

    this.store.audit({
      actorId: user.id,
      actorType: 'FREELANCER',
      action: 'account.registered',
      subjectType: 'user',
      subjectId: user.id,
      metadata: { accountType: 'FREELANCER', cityId: input.cityId, phoneVerified: false },
    });

    const sessionId = this.createSession(user.id);
    const tokens = await this.issueTokens(user, sessionId);
    return {
      ...tokens,
      accountType: user.accountType,
      session: this.buildSession(user),
    };
  }

  // ── Google sign-in ───────────────────────────────────────────────────────

  /**
   * Sign in (or sign up) with a Google ID token. The account is keyed by the
   * Google subject id and linked to the Google email; an existing account with
   * the same email is linked instead of duplicated.
   */
  async loginWithGoogle(input: { idToken: string; accountTypeHint?: AccountType }) {
    const identity = await verifyGoogleIdToken(input.idToken);

    let user = this.store.userByGoogleSub(identity.sub);
    if (!user) {
      const byEmail = this.store.userByEmail(identity.email);
      if (byEmail) {
        if (byEmail.accountType !== 'FREELANCER' && byEmail.accountType !== input.accountTypeHint) {
          throw new ApiError(
            409,
            'EMAIL_ALREADY_REGISTERED',
            'This email belongs to a different account type.',
            'هذا البريد مسجل بنوع حساب مختلف.',
          );
        }
        user = this.store.linkGoogle(byEmail, identity);
      } else {
        user = this.store.createUser({
          accountType: 'FREELANCER',
          status: 'ACTIVE',
          fullName: identity.name?.trim() || identity.email.split('@')[0],
          email: identity.email,
          emailVerified: true,
          googleSub: identity.sub,
          passwordHash: null,
        });
        this.store.audit({
          actorId: user.id,
          actorType: 'FREELANCER',
          action: 'account.registered',
          subjectType: 'user',
          subjectId: user.id,
          metadata: { via: 'google', email: identity.email },
        });
      }
    }

    if (user.status === 'SUSPENDED') {
      throw new ApiError(403, 'ACCOUNT_SUSPENDED', 'This account is suspended.', 'هذا الحساب موقوف.');
    }
    if (user.status === 'INVITED' || user.status === 'PENDING_OTP') {
      user.status = 'ACTIVE';
    }
    if (user.status !== 'ACTIVE') {
      throw new ApiError(403, 'ACCOUNT_NOT_ACTIVE', 'This account is not active.', 'هذا الحساب غير نشط.');
    }
    if (input.accountTypeHint && user.accountType !== input.accountTypeHint) {
      throw new ApiError(
        403,
        'ACCOUNT_TYPE_MISMATCH',
        'This account belongs to a different account type.',
        'هذا الحساب مسجل بنوع حساب مختلف.',
        { accountType: user.accountType },
      );
    }
    if (identity.picture && !user.avatarUrl) user.avatarUrl = identity.picture;

    const sessionId = this.createSession(user.id);
    const tokens = await this.issueTokens(user, sessionId);
    return {
      ...tokens,
      mustChangePassword: user.mustChangePassword,
      accountType: user.accountType,
      session: this.buildSession(user),
    };
  }

  resendRegistrationOtp(verificationId: string) {
    const otp = this.store.otps.get(verificationId);
    if (!otp || otp.consumedAt) {
      throw new ApiError(422, 'AUTH_OTP_INVALID', 'This verification has expired. Start again.', 'انتهت صلاحية التحقق. ابدأ من جديد.');
    }
    const code = randomInt(100000, 999999).toString();
    otp.code = code;
    otp.attempts = 0;
    otp.expiresAt = new Date(Date.now() + 5 * 60_000);
    this.sendOtp(otp.phone, code, 'REGISTER');
    return { verificationId, resendAfterSeconds: 60 };
  }

  async verifyRegistrationOtp(input: { verificationId: string; code: string }) {
    const otp = this.store.otps.get(input.verificationId);
    if (!otp || otp.consumedAt) {
      throw new ApiError(422, 'AUTH_OTP_INVALID', 'This code is no longer valid.', 'هذا الكود غير صالح.');
    }
    if (otp.expiresAt.getTime() < Date.now()) {
      throw new ApiError(422, 'AUTH_OTP_INVALID', 'The code has expired.', 'انتهت صلاحية الكود.');
    }
    if (otp.attempts >= 5) {
      throw new ApiError(429, 'AUTH_OTP_LOCKED', 'Too many attempts. Request a new code.', 'محاولات كثيرة. اطلب كوداً جديداً.');
    }
    otp.attempts += 1;
    if (otp.code !== input.code) {
      throw new ApiError(422, 'AUTH_OTP_INVALID', 'Incorrect code.', 'الكود غير صحيح.');
    }

    otp.consumedAt = new Date();
    const user = this.store.users.get(otp.userId);
    if (!user) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');
    user.status = 'ACTIVE';

    this.store.audit({
      actorId: user.id,
      actorType: 'FREELANCER',
      action: 'account.activated',
      subjectType: 'user',
      subjectId: user.id,
    });

    const sessionId = this.createSession(user.id);
    const tokens = await this.issueTokens(user, sessionId);
    return { ...tokens, session: this.buildSession(user) };
  }

  // ── login ────────────────────────────────────────────────────────────────

  async login(input: {
    identifier: string;
    password: string;
    accountTypeHint?: AccountType;
  }) {
    const user = this.findByIdentifier(input.identifier);
    const passwordOk = user?.passwordHash ? await bcrypt.compare(input.password, user.passwordHash) : false;

    // Uniform failure: no account enumeration.
    if (!user || !passwordOk) {
      throw new ApiError(401, 'AUTH_INVALID_CREDENTIALS', 'Phone or password is incorrect.', 'الرقم أو كلمة المرور غير صحيحة.');
    }

    if (input.accountTypeHint && input.accountTypeHint !== user.accountType) {
      throw new ApiError(
        403,
        'ACCOUNT_TYPE_MISMATCH',
        'This account belongs to a different account type.',
        'هذا الحساب مسجل بنوع حساب مختلف.',
        { accountType: user.accountType },
      );
    }

    if (user.status === 'SUSPENDED') {
      throw new ApiError(403, 'ACCOUNT_SUSPENDED', 'This account is suspended.', 'هذا الحساب موقوف.');
    }
    if (user.status === 'PENDING_OTP') {
      throw new ApiError(403, 'ACCOUNT_NOT_ACTIVE', 'Verify your phone number first.', 'يرجى تأكيد رقم الموبايل أولاً.');
    }
    if (user.status === 'INVITED') {
      throw new ApiError(403, 'ACCOUNT_NOT_ACTIVE', 'Activate your account first.', 'يرجى تفعيل الحساب أولاً.');
    }
    if (user.status !== 'ACTIVE') {
      throw new ApiError(403, 'ACCOUNT_NOT_ACTIVE', 'This account is not active.', 'هذا الحساب غير نشط.');
    }

    const sessionId = this.createSession(user.id);
    const tokens = await this.issueTokens(user, sessionId);
    return {
      ...tokens,
      mustChangePassword: user.mustChangePassword,
      accountType: user.accountType,
      session: this.buildSession(user),
    };
  }

  // ── tokens & sessions ────────────────────────────────────────────────────

  async refresh(refreshToken: string): Promise<IssuedTokens & { session: SessionPayload }> {
    const hash = StoreService.hashToken(refreshToken);
    const record = this.store.refreshTokens.get(hash);
    if (!record) {
      throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    }
    if (record.usedAt) {
      // Reuse detection: revoke the whole family (docs/03 §3).
      for (const [key, value] of this.store.refreshTokens) {
        if (value.familyId === record.familyId) this.store.refreshTokens.delete(key);
      }
      const session = this.store.sessions.get(record.sessionId);
      if (session) session.revokedAt = new Date();
      const user = this.store.users.get(record.userId);
      if (user) user.pep += 1;
      this.logger.warn(`refresh token reuse detected for user ${record.userId}; family revoked`);
      throw new ApiError(401, 'AUTH_REFRESH_REUSED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    }
    if (record.expiresAt.getTime() < Date.now()) {
      throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    }

    record.usedAt = new Date();
    const user = this.store.users.get(record.userId);
    if (!user) throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    const session = this.store.sessions.get(record.sessionId);
    if (!session || session.revokedAt) {
      throw new ApiError(401, 'AUTH_SESSION_REVOKED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    }
    session.lastSeenAt = new Date();

    const tokens = await this.issueTokens(user, session.id);
    return { ...tokens, session: this.buildSession(user) };
  }

  logout(userId: string, sessionId: string): void {
    const session = this.store.sessions.get(sessionId);
    if (session) session.revokedAt = new Date();
    for (const [key, value] of this.store.refreshTokens) {
      if (value.sessionId === sessionId) this.store.refreshTokens.delete(key);
    }
    this.store.audit({
      actorId: userId,
      actorType: this.store.users.get(userId)?.accountType ?? 'UNKNOWN',
      action: 'auth.logout',
      subjectType: 'session',
      subjectId: sessionId,
    });
  }

  logoutAll(userId: string): void {
    const user = this.store.users.get(userId);
    if (!user) return;
    user.pep += 1;
    for (const session of this.store.sessions.values()) {
      if (session.userId === userId) session.revokedAt = new Date();
    }
    for (const [key, value] of this.store.refreshTokens) {
      if (value.userId === userId) this.store.refreshTokens.delete(key);
    }
  }

  async verifyAccessToken(token: string): Promise<AccessTokenPayload & { session: SessionPayload }> {
    let payload: AccessTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<AccessTokenPayload>(token, {
        publicKey: this.keys.publicKey,
        algorithms: ['RS256'],
      });
    } catch {
      throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    }

    const user = this.store.users.get(payload.sub);
    if (!user) throw new ApiError(401, 'AUTH_TOKEN_EXPIRED', 'Please log in again.', 'يرجى تسجيل الدخول مرة أخرى.');
    if (payload.pep !== user.pep) {
      throw new ApiError(401, 'AUTH_SESSION_REVOKED', 'Session ended. Log in again.', 'انتهت الجلسة. سجل الدخول مرة أخرى.');
    }
    const session = this.store.sessions.get(payload.sid);
    if (!session || session.revokedAt) {
      throw new ApiError(401, 'AUTH_SESSION_REVOKED', 'Session ended. Log in again.', 'انتهت الجلسة. سجل الدخول مرة أخرى.');
    }
    if (user.status === 'SUSPENDED') {
      throw new ApiError(403, 'ACCOUNT_SUSPENDED', 'This account is suspended.', 'هذا الحساب موقوف.');
    }
    if (user.status !== 'ACTIVE') {
      throw new ApiError(403, 'ACCOUNT_NOT_ACTIVE', 'This account is not active.', 'هذا الحساب غير نشط.');
    }
    session.lastSeenAt = new Date();
    return { ...payload, session: this.buildSession(user) };
  }

  // ── session payload (the client's only source of entitlements) ────────────

  buildSession(user: User): SessionPayload {
    const membership = this.store.businessFor(user.id);
    const subscription = membership ? this.store.activeSubscription(membership.business.id) : undefined;
    const plan = subscription ? this.store.planById(subscription.planId) : undefined;

    const payload: SessionPayload = {
      user: {
        id: user.id,
        accountType: user.accountType,
        status: user.status,
        fullName: user.fullName,
        phoneMasked: maskPhone(user.phone),
        email: user.email,
        locale: user.locale,
        avatarUrl: user.avatarUrl,
      },
      capabilities: resolveCapabilities({
        accountType: user.accountType,
        memberRole: membership?.memberRole,
        plan,
        subscriptionStatus: subscription?.status,
      }),
      limits: {},
      flags: { jobPostModeration: false, supplierContactReveal: 'ON_SHORTLIST' },
      version: { minSupported: '1.0.0', latest: '1.0.0' },
    };

    if (user.accountType === 'FREELANCER') {
      payload.profile = { completenessPct: this.store.profileCompleteness(user.id) };
    }

    if (membership) {
      payload.business = {
        id: membership.business.id,
        kind: membership.business.kind,
        name: membership.business.tradeName,
        logoUrl: membership.business.logoUrl,
        verificationStatus: membership.business.verificationStatus,
        memberRole: membership.memberRole,
      };

      if (subscription) {
        payload.subscription = {
          planCode: plan?.code ?? 'UNKNOWN',
          planName: plan?.nameAr ?? '',
          status: subscription.status,
          startsAt: subscription.startsAt.toISOString(),
          expiresAt: subscription.expiresAt.toISOString(),
          daysRemaining: Math.max(
            0,
            Math.ceil((subscription.expiresAt.getTime() - Date.now()) / 86_400_000),
          ),
        };
      }

      if (membership.business.kind === 'RESTAURANT') {
        const used = [...this.store.jobs.values()].filter(
          (job) =>
            job.restaurantId === membership.business.id &&
            job.status === 'PUBLISHED',
        ).length;
        // Publishing is unlimited: `max` is null so clients never show a cap.
        payload.limits.jobPosts = { used, max: null };
      } else {
        const used = [...this.store.products.values()].filter(
          (product) =>
            product.supplierId === membership.business.id &&
            ['PUBLISHED', 'PENDING_REVIEW', 'OUT_OF_STOCK'].includes(product.status),
        ).length;
        payload.limits.products = { used, max: null };
      }
    }

    return payload;
  }

  // ── activation (admin-created restaurant / supplier accounts) ─────────────

  verifyActivation(token: string) {
    const hash = StoreService.hashToken(token);
    const record = this.store.activationTokens.get(hash);
    if (!record || record.consumedAt) {
      throw new ApiError(422, 'AUTH_ACTIVATION_EXPIRED', 'This activation link is no longer valid.', 'رابط التفعيل غير صالح.');
    }
    if (record.expiresAt.getTime() < Date.now()) {
      throw new ApiError(422, 'AUTH_ACTIVATION_EXPIRED', 'This activation link has expired.', 'انتهت صلاحية رابط التفعيل.');
    }
    const user = this.store.users.get(record.userId);
    if (!user) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');

    const activationSessionId = StoreService.randomToken();
    this.activationSessions.set(activationSessionId, {
      userId: user.id,
      expiresAt: new Date(Date.now() + 15 * 60_000),
    });

    return {
      activationSessionId,
      accountType: user.accountType,
      fullName: user.fullName,
      businessName: this.store.businessFor(user.id)?.business.tradeName,
      expiresInSeconds: 900,
    };
  }

  async setPassword(input: { activationSessionId: string; password: string }) {
    const activation = this.activationSessions.get(input.activationSessionId);
    if (!activation || activation.expiresAt.getTime() < Date.now()) {
      throw new ApiError(422, 'AUTH_ACTIVATION_EXPIRED', 'Activation timed out. Start again.', 'انتهت مهلة التفعيل. ابدأ من جديد.');
    }
    const user = this.store.users.get(activation.userId);
    if (!user) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');

    user.passwordHash = await bcrypt.hash(input.password, 12);
    user.status = 'ACTIVE';
    user.mustChangePassword = false;
    this.activationSessions.delete(input.activationSessionId);

    for (const [key, value] of this.store.activationTokens) {
      if (value.userId === user.id) this.store.activationTokens.delete(key);
    }

    this.store.audit({
      actorId: user.id,
      actorType: user.accountType,
      action: 'account.activated',
      subjectType: 'user',
      subjectId: user.id,
      metadata: { via: 'activation_link' },
    });

    const sessionId = this.createSession(user.id);
    const tokens = await this.issueTokens(user, sessionId);
    return { ...tokens, session: this.buildSession(user) };
  }

  // ── passwords ────────────────────────────────────────────────────────────

  requestPasswordReset(identifier: string): { accepted: true } {
    const user = this.findByIdentifier(identifier);
    if (user && user.status === 'ACTIVE') {
      const code = randomInt(100000, 999999).toString();
      const id = this.store.newId('pwr');
      this.store.otps.set(id, {
        id,
        userId: user.id,
        phone: user.phone,
        purpose: 'PASSWORD_RESET',
        code,
        expiresAt: new Date(Date.now() + 30 * 60_000),
        attempts: 0,
      });
      this.sendOtp(user.phone, code, 'PASSWORD_RESET');
    }
    // Same response whether or not the account exists.
    return { accepted: true };
  }

  async changePassword(input: { userId: string; sessionId: string; currentPassword: string; newPassword: string }) {
    const user = this.store.users.get(input.userId);
    if (!user || !user.passwordHash) throw new ApiError(404, 'NOT_FOUND', 'Account not found.', 'الحساب غير موجود.');
    const ok = await bcrypt.compare(input.currentPassword, user.passwordHash);
    if (!ok) {
      throw new ApiError(422, 'AUTH_INVALID_CREDENTIALS', 'Current password is incorrect.', 'كلمة المرور الحالية غير صحيحة.');
    }

    user.passwordHash = await bcrypt.hash(input.newPassword, 12);
    user.mustChangePassword = false;
    user.pep += 1;

    // Every other device is signed out; this session is re-issued below.
    for (const session of this.store.sessions.values()) {
      if (session.userId === user.id && session.id !== input.sessionId) session.revokedAt = new Date();
    }
    for (const [key, value] of this.store.refreshTokens) {
      if (value.userId === user.id && value.sessionId !== input.sessionId) this.store.refreshTokens.delete(key);
    }

    this.store.audit({
      actorId: user.id,
      actorType: user.accountType,
      action: 'auth.password_changed',
      subjectType: 'user',
      subjectId: user.id,
    });

    const tokens = await this.issueTokens(user, input.sessionId);
    return { ...tokens, session: this.buildSession(user) };
  }

  // ── admin-led account creation ───────────────────────────────────────────

  createBusinessAccount(input: {
    actorId: string;
    accountType: 'RESTAURANT' | 'SUPPLIER';
    businessId: string;
    memberRole: MemberRole;
    fullName: string;
    phone: string;
    email?: string;
  }) {
    const business = this.store.businesses.get(input.businessId);
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');
    if (business.kind !== input.accountType) {
      throw new ApiError(
        422,
        'VALIDATION_FAILED',
        'The business type does not match the account type.',
        'نوع النشاط لا يطابق نوع الحساب.',
      );
    }
    const phone = StoreService.normalizePhone(input.phone);
    if (!StoreService.isValidEgyptianMobile(phone)) {
      throw new ApiError(422, 'VALIDATION_FAILED', 'Enter a valid Egyptian mobile number.', 'أدخل رقم موبايل مصري صحيح.');
    }
    if (this.store.userByPhone(phone)) {
      throw new ApiError(409, 'PHONE_ALREADY_REGISTERED', 'This phone number already has an account.', 'هذا الرقم لديه حساب بالفعل.');
    }

    const user = this.store.createUser({
      accountType: input.accountType,
      status: 'INVITED',
      fullName: input.fullName,
      phone,
      email: input.email,
      passwordHash: null,
    });
    this.store.memberships.push({
      userId: user.id,
      businessId: business.id,
      memberRole: input.memberRole,
    });
    const activationToken = this.store.issueActivationToken(user);

    this.store.audit({
      actorId: input.actorId,
      actorType: 'ADMIN',
      action: 'admin.account_created',
      subjectType: 'user',
      subjectId: user.id,
      metadata: { accountType: input.accountType, businessId: business.id, memberRole: input.memberRole },
    });

    // With SMS_PROVIDER=console the token is echoed so the closed-signup flow can
    // be exercised without an SMS vendor. In production it is delivered by SMS.
    const exposeToken = (process.env.SMS_PROVIDER ?? 'console') === 'console';

    return {
      userId: user.id,
      status: user.status,
      accountType: user.accountType,
      business: { id: business.id, name: business.tradeName },
      activationExpiresAt: new Date(Date.now() + 72 * 3600_000).toISOString(),
      ...(exposeToken ? { devActivationToken: activationToken } : {}),
    };
  }

  /**
   * Creates a business and its owner login in one step, ACTIVE with the password
   * the admin chose. No SMS activation: the credentials are handed over directly.
   */
  async provisionBusinessAccount(input: {
    actorId: string;
    accountType: 'RESTAURANT' | 'SUPPLIER';
    businessCategory: 'RESTAURANT' | 'CAFE' | 'SUPPLIER';
    tradeName: string;
    legalName?: string;
    cityId: string;
    address?: string;
    businessPhone?: string;
    owner: { fullName: string; phone: string; email: string; password: string };
  }) {
    if (input.businessCategory !== 'CAFE' && input.businessCategory !== input.accountType) {
      throw new ApiError(
        422,
        'VALIDATION_FAILED',
        'The business type does not match the account type.',
        'نوع النشاط لا يطابق نوع الحساب.',
      );
    }

    const phone = StoreService.normalizePhone(input.owner.phone);
    if (!StoreService.isValidEgyptianMobile(phone)) {
      throw new ApiError(422, 'VALIDATION_FAILED', 'Enter a valid Egyptian mobile number.', 'أدخل رقم موبايل مصري صحيح.');
    }
    const email = input.owner.email.trim().toLowerCase();
    if (this.store.userByPhone(phone)) {
      throw new ApiError(409, 'PHONE_ALREADY_REGISTERED', 'This phone number already has an account.', 'هذا الرقم لديه حساب بالفعل.');
    }
    if (this.store.userByEmail(email)) {
      throw new ApiError(409, 'EMAIL_ALREADY_REGISTERED', 'This email already has an account.', 'هذا البريد لديه حساب بالفعل.');
    }

    const passwordHash = await bcrypt.hash(input.owner.password, 12);
    const user = this.store.createUser({
      accountType: input.accountType,
      status: 'ACTIVE',
      fullName: input.owner.fullName,
      phone,
      email,
      passwordHash,
    });

    const business: Business = {
      id: this.store.newId(input.accountType === 'SUPPLIER' ? 'sup' : 'res'),
      kind: input.accountType as BusinessKind,
      tradeName: input.tradeName,
      legalName: input.legalName?.trim() || input.tradeName,
      cityId: input.cityId,
      verificationStatus: 'UNVERIFIED',
      ownerUserId: user.id,
      phone: input.businessPhone?.trim() || phone,
      address: input.address?.trim() || undefined,
      categories: input.businessCategory === 'CAFE' ? ['كافيه'] : undefined,
    };
    this.store.businesses.set(business.id, business);
    this.store.memberships.push({ userId: user.id, businessId: business.id, memberRole: 'OWNER' });

    this.store.audit({
      actorId: input.actorId,
      actorType: 'ADMIN',
      action: 'admin.account_provisioned',
      subjectType: 'user',
      subjectId: user.id,
      metadata: {
        accountType: input.accountType,
        businessCategory: input.businessCategory,
        businessId: business.id,
      },
    });

    return {
      userId: user.id,
      businessId: business.id,
      accountType: user.accountType,
      businessCategory: input.businessCategory,
      tradeName: business.tradeName,
      fullName: user.fullName,
      phone: user.phone,
      email,
      cityId: business.cityId,
      status: user.status,
      createdAt: user.createdAt.toISOString(),
    };
  }

  // ── internals ────────────────────────────────────────────────────────────

  private findByIdentifier(identifier: string): User | undefined {
    const asPhone = this.store.userByPhone(identifier);
    if (asPhone) return asPhone;
    const needle = identifier.trim().toLowerCase();
    return [...this.store.users.values()].find((u) => u.email?.toLowerCase() === needle);
  }

  private createSession(userId: string): string {
    const active = [...this.store.sessions.values()].filter(
      (s) => s.userId === userId && !s.revokedAt,
    );
    if (active.length >= MAX_ACTIVE_SESSIONS) {
      active.sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
      const oldest = active[0];
      oldest.revokedAt = new Date();
      for (const [key, value] of this.store.refreshTokens) {
        if (value.sessionId === oldest.id) this.store.refreshTokens.delete(key);
      }
    }
    const session = {
      id: this.store.newId('ses'),
      userId,
      createdAt: new Date(),
      lastSeenAt: new Date(),
    };
    this.store.sessions.set(session.id, session);
    return session.id;
  }

  private async issueTokens(user: User, sessionId: string): Promise<IssuedTokens> {
    const jti = randomUUID();
    const accessToken = await this.jwt.signAsync(
      { sub: user.id, typ: 'access', act: user.accountType, sid: sessionId, jti, pep: user.pep },
      { privateKey: this.keys.privateKey, algorithm: 'RS256', expiresIn: ACCESS_TTL },
    );

    const refreshToken = StoreService.randomToken();
    this.store.refreshTokens.set(StoreService.hashToken(refreshToken), {
      hash: StoreService.hashToken(refreshToken),
      userId: user.id,
      sessionId,
      familyId: randomUUID(),
      expiresAt: new Date(Date.now() + REFRESH_TTL_MS),
    });

    return { accessToken, refreshToken, expiresInSeconds: ACCESS_TTL };
  }

  private sendOtp(phone: string, code: string, purpose: string): void {
    const provider = process.env.SMS_PROVIDER ?? 'console';
    if (provider === 'console') {
      this.logger.log(`[SMS:console] ${purpose} code for ${maskPhone(phone)} is ${code}`);
      return;
    }
    // TODO(phase 3): dispatch through the chosen SmsProvider adapter.
    throw new ApiError(501, 'SMS_NOT_CONFIGURED', 'SMS delivery is not configured.', 'خدمة الرسائل غير مُهيأة.');
  }
}

export function maskPhone(phone: string): string {
  if (phone.length < 7) return '•••••';
  return `${phone.slice(0, 4)}•••${phone.slice(-3)}`;
}
