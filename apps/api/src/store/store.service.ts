import { Injectable } from '@nestjs/common';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import * as bcrypt from 'bcryptjs';

/**
 * PHASE 0 DEV ADAPTER.
 *
 * Every method here mirrors the repository methods the Prisma adapter will
 * expose (docs/01-system-architecture.md §4). Data is seeded fixtures held in
 * process memory and lost on restart. Nothing here may be used in staging or
 * production: `PERSISTENCE=prisma` is the production path.
 */

export type AccountType = 'FREELANCER' | 'RESTAURANT' | 'SUPPLIER' | 'ADMIN';
export type AccountStatus = 'PENDING_OTP' | 'INVITED' | 'ACTIVE' | 'SUSPENDED' | 'DEACTIVATED';
export type MemberRole = 'OWNER' | 'MANAGER' | 'RECRUITER' | 'EDITOR' | 'VIEWER';
export type BusinessKind = 'RESTAURANT' | 'SUPPLIER';

export interface User {
  id: string;
  accountType: AccountType;
  status: AccountStatus;
  fullName: string;
  phone: string;
  email?: string;
  /** Set when the account is linked to a Google identity (Sign in with Google). */
  googleSub?: string;
  emailVerified?: boolean;
  passwordHash: string | null;
  mustChangePassword: boolean;
  locale: 'ar' | 'en';
  pep: number;
  avatarUrl?: string;
  createdAt: Date;
}

export interface Business {
  id: string;
  kind: BusinessKind;
  tradeName: string;
  legalName: string;
  logoUrl?: string;
  description?: string;
  cityId: string;
  verificationStatus: 'UNVERIFIED' | 'PENDING' | 'VERIFIED';
  ownerUserId: string;
  phone: string;
  /** Public directory fields (spec §4 / §6.6) — optional until the admin fills them. */
  whatsapp?: string;
  address?: string;
  businessHours?: string;
  categories?: string[];
  /** Directory analytics; incremented when a restaurant opens the public profile. */
  profileViews?: number;
}

export interface Membership {
  userId: string;
  businessId: string;
  memberRole: MemberRole;
}

export interface Plan {
  id: string;
  code: 'BASIC' | 'PRO' | 'PREMIUM';
  audience: BusinessKind;
  nameAr: string;
  nameEn: string;
  priceMinor: number;
  currency: 'EGP';
  durationDays: number;
  features: Record<string, number | boolean>;
}

export interface Subscription {
  id: string;
  businessId: string;
  planId: string;
  status: 'TRIAL' | 'ACTIVE' | 'GRACE' | 'EXPIRED' | 'CANCELLED' | 'SUSPENDED';
  startsAt: Date;
  expiresAt: Date;
}

export type WorkType = 'FULL_TIME' | 'PART_TIME' | 'SHIFT_BASED';
export type SalaryType = 'FIXED' | 'NEGOTIABLE' | 'BASED_ON_EXPERIENCE';
export type JobStatus = 'DRAFT' | 'PUBLISHED' | 'CLOSED' | 'EXPIRED' | 'ARCHIVED';

/** Mirrors `job_posts` in docs/07-data-model.md. */
export interface JobPost {
  id: string;
  restaurantId: string;
  title: string;
  categoryId: string | null;
  description: string;
  /** Requirements are mandatory before publishing (spec 2-C). */
  requirements: string;
  responsibilities?: string;
  workType: WorkType;
  shiftDetails?: string;
  workingHours?: string;
  minExperienceYears?: number | null;
  minAge?: number | null;
  maxAge?: number | null;
  salaryType: SalaryType;
  salaryMinMinor: number | null;
  salaryMaxMinor: number | null;
  salaryPeriod: 'MONTHLY' | 'DAILY' | 'HOURLY';
  vacancies: number;
  contactNumber?: string | null;
  skills: string[];
  workLocation: string;
  governorateId: string;
  cityId: string;
  requiredDocuments: string[];
  status: JobStatus;
  viewsCount: number;
  createdAt: Date;
  updatedAt: Date;
  publishedAt: Date | null;
  closedAt: Date | null;
  archivedAt: Date | null;
  applicationDeadline: Date | null;
}

export interface Product {
  id: string;
  supplierId: string;
  name: string;
  description?: string;
  categoryId: string;
  priceMinor: number | null;
  contactForPrice: boolean;
  priceUnit: string;
  minOrderQuantity: number;
  /** Availability is a separate axis from publishing status (spec §9). */
  availability?: 'AVAILABLE' | 'OUT_OF_STOCK';
  status: 'DRAFT' | 'PENDING_REVIEW' | 'PUBLISHED' | 'HIDDEN' | 'OUT_OF_STOCK' | 'REJECTED';
  updatedAt?: Date;
  // ── directory / equipment fields (spec §4 & Supplier §4) ──
  imageUrl?: string;
  /** Points at the stored bytes; `imageUrl` is the public path the app renders. */
  imageDocumentId?: string;
  viewsCount?: number;
  transactionType?: 'SALE' | 'RENT' | 'SALE_AND_RENT' | 'NEGOTIABLE';
  condition?: 'NEW' | 'USED' | 'REFURBISHED';
  brand?: string;
  model?: string;
}

export interface Session {
  id: string;
  userId: string;
  createdAt: Date;
  lastSeenAt: Date;
  revokedAt?: Date;
}

interface RefreshToken {
  hash: string;
  userId: string;
  sessionId: string;
  familyId: string;
  expiresAt: Date;
  usedAt?: Date;
}

interface Otp {
  id: string;
  userId: string;
  phone: string;
  purpose: 'REGISTER' | 'PHONE_CHANGE' | 'PASSWORD_RESET';
  code: string; // dev adapter only; hashed in the real adapter
  expiresAt: Date;
  attempts: number;
  consumedAt?: Date;
}

interface ActivationToken {
  hash: string;
  userId: string;
  expiresAt: Date;
  consumedAt?: Date;
}

export interface FreelancerProfile {
  userId: string;
  /** Desired role, e.g. "باريستا". */
  headline: string;
  /** ISO date; age is derived on read, never stored. */
  dateOfBirth?: string | null;
  governorateId?: string | null;
  addressLine?: string | null;
  educationLevel?: string | null;
  bio: string;
  cityId: string;
  skills: string[];
  experienceYears: number;
  expectedSalaryMinor: number | null;
  availability: 'IMMEDIATE' | 'TWO_WEEKS' | 'ONE_MONTH';
  employmentTypes: Array<'FULL_TIME' | 'PART_TIME' | 'SHIFT'>;
  updatedAt: Date;
}

/** File bytes live in memory with the rest of the store; the schema is what matters. */
export interface StoredDocument {
  id: string;
  ownerUserId: string;
  /** `COVER` belongs to a business: `ownerUserId` holds the business id. */
  kind: 'CV' | 'CERTIFICATE' | 'TRAINING' | 'AVATAR' | 'COVER' | 'PRODUCT_IMAGE';
  filename: string;
  mimeType: string;
  sizeBytes: number;
  content: Buffer;
  uploadedAt: Date;
}

export type ApplicationStatus =
  | 'NEW'
  | 'UNDER_REVIEW'
  | 'CONTACTED'
  | 'ACCEPTED'
  | 'REJECTED'
  | 'WITHDRAWN';

export interface StatusChange {
  status: ApplicationStatus;
  at: Date;
  byUserId: string;
}

/** Frozen at apply time so later profile edits never rewrite history. */
export interface ApplicantSnapshot {
  fullName: string;
  phone: string;
  email: string | null;
  age: number | null;
  cityId: string | null;
  governorateId: string | null;
  addressLine: string | null;
  educationLevel: string | null;
  experienceYears: number;
  skills: string[];
  headline: string;
  cvDocumentId: string;
  capturedAt: Date;
}

export interface JobApplication {
  id: string;
  jobId: string;
  /** Denormalised so tenant scoping never depends on a join. */
  restaurantId: string;
  freelancerId: string;
  status: ApplicationStatus;
  coverNote: string;
  cvDocumentId: string;
  snapshot: ApplicantSnapshot;
  decisionReason?: string;
  decidedAt?: Date;
  createdAt: Date;
  updatedAt: Date;
  history: StatusChange[];
}

export interface AuditEntry {
  actorId?: string;
  actorType: string;
  action: string;
  subjectType: string;
  subjectId: string;
  metadata?: Record<string, unknown>;
  occurredAt: Date;
}

@Injectable()
export class StoreService {
  readonly users = new Map<string, User>();
  readonly usersByPhone = new Map<string, string>();
  readonly usersByEmail = new Map<string, string>();
  readonly businesses = new Map<string, Business>();
  readonly memberships: Membership[] = [];
  readonly plans = new Map<string, Plan>();
  readonly subscriptions = new Map<string, Subscription>();
  readonly jobs = new Map<string, JobPost>();
  readonly products = new Map<string, Product>();
  readonly freelancerProfiles = new Map<string, FreelancerProfile>();
  readonly documents = new Map<string, StoredDocument>();
  readonly applications = new Map<string, JobApplication>();
  readonly sessions = new Map<string, Session>();
  readonly refreshTokens = new Map<string, RefreshToken>();
  readonly otps = new Map<string, Otp>();
  readonly activationTokens = new Map<string, ActivationToken>();
  readonly audits: AuditEntry[] = [];
  readonly notifications = new Map<string, { userId: string; titleAr: string; routeKey: string; readAt?: Date }>();

  /** Printed once at boot so the invited-account flow can be exercised by hand. */
  devActivationToken?: string;
  devActivationForPhone?: string;

  constructor() {
    this.seedPlans();
    this.seedPeople();
    this.seedJobsAndProducts();
    this.seedSupplierDirectory();
    this.seedFreelancerProfile();
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  newId(prefix: string): string {
    return `${prefix}_${randomUUID().replace(/-/g, '').slice(0, 20)}`;
  }

  static hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }

  static randomToken(): string {
    return randomBytes(32).toString('hex');
  }

  static normalizePhone(input: string): string {
    const digits = input.replace(/[^\d+]/g, '');
    if (digits.startsWith('+20')) return `0${digits.slice(3)}`;
    if (digits.startsWith('0020')) return `0${digits.slice(4)}`;
    if (digits.startsWith('20') && digits.length === 12) return `0${digits.slice(2)}`;
    return digits;
  }

  static isValidEgyptianMobile(phone: string): boolean {
    return /^01[0125]\d{8}$/.test(phone);
  }

  createUser(input: {
    accountType: AccountType;
    status: AccountStatus;
    fullName: string;
    phone?: string;
    email?: string;
    googleSub?: string;
    emailVerified?: boolean;
    passwordHash?: string | null;
    mustChangePassword?: boolean;
  }): User {
    const phone = StoreService.normalizePhone(input.phone ?? '');
    const email = input.email?.trim().toLowerCase();
    const user: User = {
      id: this.newId('usr'),
      accountType: input.accountType,
      status: input.status,
      fullName: input.fullName,
      phone,
      email,
      googleSub: input.googleSub,
      emailVerified: input.emailVerified ?? false,
      passwordHash: input.passwordHash ?? null,
      mustChangePassword: input.mustChangePassword ?? false,
      locale: 'ar',
      pep: 0,
      createdAt: new Date(),
    };
    this.users.set(user.id, user);
    // Google-only accounts have no phone number yet: never map an empty key.
    if (phone) this.usersByPhone.set(phone, user.id);
    if (email) this.usersByEmail.set(email, user.id);
    return user;
  }

  userByEmail(email: string): User | undefined {
    const id = this.usersByEmail.get(email.trim().toLowerCase());
    return id ? this.users.get(id) : undefined;
  }

  userByGoogleSub(sub: string): User | undefined {
    for (const user of this.users.values()) if (user.googleSub === sub) return user;
    return undefined;
  }

  /** Attaches a Google identity to an existing account (idempotent). */
  linkGoogle(user: User, input: { sub: string; email: string; emailVerified: boolean }): User {
    const email = input.email.trim().toLowerCase();
    user.googleSub = input.sub;
    user.emailVerified = user.emailVerified || input.emailVerified;
    if (!user.email) {
      user.email = email;
      this.usersByEmail.set(email, user.id);
    }
    return user;
  }

  userByPhone(phone: string): User | undefined {
    const id = this.usersByPhone.get(StoreService.normalizePhone(phone));
    return id ? this.users.get(id) : undefined;
  }

  businessFor(userId: string): { business: Business; memberRole: MemberRole } | undefined {
    const membership = this.memberships.find((m) => m.userId === userId);
    if (!membership) return undefined;
    const business = this.businesses.get(membership.businessId);
    return business ? { business, memberRole: membership.memberRole } : undefined;
  }

  activeSubscription(businessId: string): Subscription | undefined {
    for (const sub of this.subscriptions.values()) {
      if (sub.businessId !== businessId) continue;
      if (['TRIAL', 'ACTIVE', 'GRACE'].includes(sub.status)) return sub;
    }
    return undefined;
  }

  planById(planId: string): Plan | undefined {
    return this.plans.get(planId);
  }

  audit(entry: Omit<AuditEntry, 'occurredAt'>): void {
    this.audits.push({ ...entry, occurredAt: new Date() });
  }

  issueActivationToken(user: User): string {
    const token = StoreService.randomToken();
    this.activationTokens.set(StoreService.hashToken(token), {
      hash: StoreService.hashToken(token),
      userId: user.id,
      expiresAt: new Date(Date.now() + 72 * 3600_000),
    });
    return token;
  }

  // ── seed fixtures ────────────────────────────────────────────────────────

  private seedPlans(): void {
    const mk = (
      code: Plan['code'],
      audience: Plan['audience'],
      nameAr: string,
      nameEn: string,
      priceMinor: number,
      features: Record<string, number | boolean>,
    ): Plan => {
      const plan: Plan = {
        id: `plan_${audience.toLowerCase()}_${code.toLowerCase()}`,
        code,
        audience,
        nameAr,
        nameEn,
        priceMinor,
        currency: 'EGP',
        durationDays: 30,
        features,
      };
      this.plans.set(plan.id, plan);
      return plan;
    };

    mk('BASIC', 'RESTAURANT', 'الأساسية', 'Basic', 30_000, {
      'jobPosts.max': 2,
      'applicants.filters.advanced': false,
      'analytics.advanced': false,
      'featured.jobs': 0,
    });
    mk('PRO', 'RESTAURANT', 'الاحترافية', 'Pro', 70_000, {
      'jobPosts.max': 8,
      'applicants.filters.advanced': true,
      'analytics.advanced': true,
      'featured.jobs': 0,
    });
    mk('PREMIUM', 'RESTAURANT', 'المميزة', 'Premium', 150_000, {
      'jobPosts.max': 25,
      'applicants.filters.advanced': true,
      'analytics.advanced': true,
      'featured.jobs': 3,
    });
    mk('BASIC', 'SUPPLIER', 'الأساسية', 'Basic', 25_000, {
      'products.max': 10,
      'products.images.extra': 0,
      'analytics.advanced': false,
      'supplier.promotion': false,
    });
    mk('PRO', 'SUPPLIER', 'الاحترافية', 'Pro', 60_000, {
      'products.max': 50,
      'products.images.extra': 3,
      'analytics.advanced': true,
      'supplier.promotion': false,
    });
    mk('PREMIUM', 'SUPPLIER', 'المميزة', 'Premium', 120_000, {
      'products.max': -1,
      'products.images.extra': 6,
      'analytics.advanced': true,
      'supplier.promotion': true,
    });
  }

  private seedPeople(): void {
    const hash = (plain: string) => bcrypt.hashSync(plain, 10);

    // Platform administrator — exists only in the Next.js dashboard in production.
    this.createUser({
      accountType: 'ADMIN',
      status: 'ACTIVE',
      fullName: 'Platform Admin',
      phone: process.env.SEED_ADMIN_PHONE ?? '01000000000',
      email: 'admin@example.com',
      passwordHash: hash(process.env.SEED_ADMIN_PASSWORD ?? 'Admin#12345'),
    });

    // Freelancer (self-registered, already verified)
    this.createUser({
      accountType: 'FREELANCER',
      status: 'ACTIVE',
      fullName: 'أحمد محمود',
      phone: '01000000001',
      email: 'ahmed@example.com',
      passwordHash: hash('Passw0rd1'),
    });

    // Restaurant owner + business + PRO subscription
    const restaurantOwner = this.createUser({
      accountType: 'RESTAURANT',
      status: 'ACTIVE',
      fullName: 'منى عبد الرحمن',
      phone: '01000000002',
      email: 'mona@example.com',
      passwordHash: hash('Passw0rd2'),
    });
    const restaurant: Business = {
      id: this.newId('res'),
      kind: 'RESTAURANT',
      tradeName: 'كافيه الأصيل',
      legalName: 'الأصيل للوجبات الخفيفة',
      description: 'كافيه في قلب طنطا يقدم القهوة المختصة والحلويات.',
      cityId: 'cty_tanta',
      verificationStatus: 'VERIFIED',
      ownerUserId: restaurantOwner.id,
      phone: '0403333333',
      logoUrl: undefined,
    };
    this.businesses.set(restaurant.id, restaurant);
    this.memberships.push({ userId: restaurantOwner.id, businessId: restaurant.id, memberRole: 'OWNER' });
    const restaurantSub: Subscription = {
      id: this.newId('sub'),
      businessId: restaurant.id,
      planId: 'plan_restaurant_pro',
      status: 'ACTIVE',
      startsAt: new Date(Date.now() - 10 * 86400_000),
      expiresAt: new Date(Date.now() + 20 * 86400_000),
    };
    this.subscriptions.set(restaurantSub.id, restaurantSub);

    // Supplier owner + business + BASIC subscription
    const supplierOwner = this.createUser({
      accountType: 'SUPPLIER',
      status: 'ACTIVE',
      fullName: 'كريم فتحي',
      phone: '01000000003',
      email: 'karim@example.com',
      passwordHash: hash('Passw0rd3'),
    });
    const supplier: Business = {
      id: this.newId('sup'),
      kind: 'SUPPLIER',
      tradeName: 'مزارع الدلتا',
      legalName: 'الدلتا للخضروات والفاكهة',
      description: 'توريد خضروات وفاكهة طازجة للمطاعم يومياً.',
      cityId: 'cty_tanta',
      verificationStatus: 'VERIFIED',
      ownerUserId: supplierOwner.id,
      phone: '01099999999',
      whatsapp: '01099999999',
      address: 'طنطا – سوق الجملة',
      businessHours: '6 ص – 4 م',
      categories: ['pcat_vegetables'],
      profileViews: 0,
    };
    this.businesses.set(supplier.id, supplier);
    this.memberships.push({ userId: supplierOwner.id, businessId: supplier.id, memberRole: 'OWNER' });
    const supplierSub: Subscription = {
      id: this.newId('sub'),
      businessId: supplier.id,
      planId: 'plan_supplier_basic',
      status: 'ACTIVE',
      startsAt: new Date(Date.now() - 5 * 86400_000),
      expiresAt: new Date(Date.now() + 25 * 86400_000),
    };
    this.subscriptions.set(supplierSub.id, supplierSub);

    // Restaurant created by the admin but not yet activated — demonstrates the
    // closed-signup flow: this login exists only because the admin made it.
    const invited = this.createUser({
      accountType: 'RESTAURANT',
      status: 'INVITED',
      fullName: 'سامي إبراهيم',
      phone: '01000000009',
      passwordHash: null,
    });
    const invitedBusiness: Business = {
      id: this.newId('res'),
      kind: 'RESTAURANT',
      tradeName: 'مطعم الشرق',
      legalName: 'الشرق للمشويات',
      cityId: 'cty_tanta',
      verificationStatus: 'PENDING',
      ownerUserId: invited.id,
      phone: '0403333334',
    };
    this.businesses.set(invitedBusiness.id, invitedBusiness);
    this.memberships.push({ userId: invited.id, businessId: invitedBusiness.id, memberRole: 'OWNER' });
    this.devActivationToken = this.issueActivationToken(invited);
    this.devActivationForPhone = invited.phone;
  }

  private seedJobsAndProducts(): void {
    const restaurant = [...this.businesses.values()].find((b) => b.kind === 'RESTAURANT');
    const supplier = [...this.businesses.values()].find((b) => b.kind === 'SUPPLIER');
    if (restaurant) {
      const make = (
        title: string,
        min: number,
        max: number,
        daysAgo: number,
        vacancies = 1,
        categoryId = 'jcat_fnb',
        workType: WorkType = 'FULL_TIME',
      ) => {
        const publishedAt = new Date(Date.now() - daysAgo * 86400_000);
        const job: JobPost = {
          id: this.newId('job'),
          restaurantId: restaurant.id,
          title,
          categoryId,
          description: 'نبحث عن شخص متحمس للانضمام إلى فريقنا في طنطا.',
          requirements: 'خبرة في نفس المجال، الالتزام بالمواعيد، وحسن التعامل مع العملاء.',
          workType,
          shiftDetails: workType === 'SHIFT_BASED' ? 'وردية مسائية' : undefined,
          workingHours: '9 ص – 5 م',
          minExperienceYears: 1,
          minAge: 18,
          maxAge: 40,
          salaryType: 'FIXED',
          salaryMinMinor: min,
          salaryMaxMinor: max,
          salaryPeriod: 'MONTHLY',
          vacancies,
          skills: ['التعامل مع العملاء'],
          workLocation: 'طنطا – شارع البحر',
          governorateId: 'gov_gharbia',
          cityId: 'cty_tanta',
          requiredDocuments: ['CV'],
          status: 'PUBLISHED',
          viewsCount: 0,
          createdAt: publishedAt,
          updatedAt: publishedAt,
          publishedAt,
          closedAt: null,
          archivedAt: null,
          applicationDeadline: new Date(Date.now() + 21 * 86400_000),
        };
        this.jobs.set(job.id, job);
      };
      make('كاشير', 500_000, 700_000, 2, 2, 'jcat_fnb', 'FULL_TIME');
      make('باريستا', 600_000, 800_000, 5, 1, 'jcat_fnb', 'PART_TIME');
      make('مشرف صالة', 900_000, 1_200_000, 12, 1, 'jcat_service', 'FULL_TIME');
      make('مساعد مطبخ', 450_000, 600_000, 7, 3, 'jcat_kitchen', 'SHIFT_BASED');
      make('شيف حلويات', 800_000, 1_100_000, 9, 1, 'jcat_kitchen', 'FULL_TIME');
      make('ويتر', 400_000, 550_000, 1, 4, 'jcat_service', 'SHIFT_BASED');
    }
    if (supplier) {
      const products: Array<Omit<Product, 'id' | 'supplierId'>> = [
        {
          name: 'طماطم طازجة',
          categoryId: 'pcat_vegetables',
          priceMinor: 1_200,
          contactForPrice: false,
          priceUnit: 'KG',
          minOrderQuantity: 20,
          status: 'PUBLISHED',
        },
        {
          name: 'بطاطس',
          categoryId: 'pcat_vegetables',
          priceMinor: null,
          contactForPrice: true,
          priceUnit: 'CARTON',
          minOrderQuantity: 10,
          status: 'PUBLISHED',
        },
        {
          name: 'بصل أحمر',
          categoryId: 'pcat_vegetables',
          priceMinor: 900,
          contactForPrice: false,
          priceUnit: 'KG',
          minOrderQuantity: 25,
          status: 'PENDING_REVIEW',
        },
      ];
      for (const p of products) {
        const product: Product = { id: this.newId('prd'), supplierId: supplier.id, ...p };
        this.products.set(product.id, product);
      }
    }
  }

  /**
   * Restaurants can only reach the directory if it actually has suppliers, so the
   * demo data covers several of the spec's main categories (spec §4). These
   * accounts are admin-created (no self signup), so they have no password.
   */
  private seedSupplierDirectory(): void {
    const rows: Array<{
      tradeName: string;
      legalName: string;
      description: string;
      phone: string;
      whatsapp: string;
      address: string;
      businessHours: string;
      categories: string[];
      verified: 'VERIFIED' | 'PENDING';
      products: Array<Omit<Product, 'id' | 'supplierId'>>;
    }> = [
      {
        tradeName: 'كلين برو',
        legalName: 'برو كلين للمنظفات',
        description: 'منظفات ومطهرات ومستلزمات تشغيل للمطابخ والكافيهات بالجملة.',
        phone: '0403330101',
        whatsapp: '01111110101',
        address: 'طنطا – شارع الجيش',
        businessHours: '9 ص – 7 م (السبت للخميس)',
        categories: ['pcat_cleaning'],
        verified: 'VERIFIED',
        products: [
          {
            name: 'منظف أرضيات 20 لتر',
            categoryId: 'pcat_cleaning',
            priceMinor: 42_000,
            contactForPrice: false,
            priceUnit: 'CARTON',
            minOrderQuantity: 1,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
            description: 'منظف مركز للأرضيات والمطابخ، عبوة 20 لتر.',
          },
          {
            name: 'مناديل ورقية 200 علبة',
            categoryId: 'pcat_cleaning',
            priceMinor: 18_500,
            contactForPrice: false,
            priceUnit: 'CARTON',
            minOrderQuantity: 2,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
          },
        ],
      },
      {
        tradeName: 'باك ماستر',
        legalName: 'ماستر للتغليف',
        description: 'علب وأكواب وأكياس تغليف ومستلزمات دليفري بكميات كبيرة.',
        phone: '0403330102',
        whatsapp: '01111110102',
        address: 'طنطا – المنطقة الصناعية',
        businessHours: '10 ص – 8 م',
        categories: ['pcat_packaging'],
        verified: 'VERIFIED',
        products: [
          {
            name: 'علب كرتون 750 مل (500 قطعة)',
            categoryId: 'pcat_packaging',
            priceMinor: 95_000,
            contactForPrice: false,
            priceUnit: 'CARTON',
            minOrderQuantity: 1,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
          },
          {
            name: 'أكواب بلاستيك 12 أونصة',
            categoryId: 'pcat_packaging',
            priceMinor: 61_000,
            contactForPrice: false,
            priceUnit: 'CARTON',
            minOrderQuantity: 1,
            status: 'PUBLISHED',
            availability: 'OUT_OF_STOCK',
          },
        ],
      },
      {
        tradeName: 'معدات الأصيل',
        legalName: 'الأصيل لمعدات المطاعم',
        description: 'ماكينات إسبريسو ومطاحن وثلاجات عرض جديد ومستعمل بالضمان.',
        phone: '0403330103',
        whatsapp: '01111110103',
        address: 'طنطا – شارع البحر',
        businessHours: '10 ص – 10 م',
        categories: ['pcat_coffee_equipment', 'pcat_refrigeration'],
        verified: 'VERIFIED',
        products: [
          {
            name: 'ماكينة إسبريسو شبه أوتوماتيك',
            categoryId: 'pcat_coffee_equipment',
            priceMinor: 3_450_000,
            contactForPrice: false,
            priceUnit: 'PIECE',
            minOrderQuantity: 1,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
            description: 'ماكينة إسبريسو بمجموعتين، استعمال خفيف، بحالة ممتازة.',
            transactionType: 'SALE_AND_RENT',
            condition: 'USED',
            brand: 'Nuova Simonelli',
            model: 'Appia II',
          },
          {
            name: 'ثلاجة عرض 3 أبواب',
            categoryId: 'pcat_refrigeration',
            priceMinor: null,
            contactForPrice: true,
            priceUnit: 'PIECE',
            minOrderQuantity: 1,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
            transactionType: 'RENT',
            condition: 'NEW',
            brand: 'Fresh Line',
          },
        ],
      },
      {
        tradeName: 'قهوة الحدود',
        legalName: 'الحدود لتوريد البن',
        description: 'بن محمص ومشروبات ساخنة للمقاهي، تحميص أسبوعي.',
        phone: '0403330104',
        whatsapp: '01111110104',
        address: 'طنطا – ميدان الساعة',
        businessHours: '9 ص – 6 م',
        categories: ['pcat_food'],
        verified: 'PENDING',
        products: [
          {
            name: 'بن إسبريسو بلند 1 كجم',
            categoryId: 'pcat_food',
            priceMinor: 38_000,
            contactForPrice: false,
            priceUnit: 'KG',
            minOrderQuantity: 5,
            status: 'PUBLISHED',
            availability: 'AVAILABLE',
          },
        ],
      },
    ];

    rows.forEach((row, index) => {
      const owner = this.createUser({
        accountType: 'SUPPLIER',
        status: 'INVITED',
        fullName: row.tradeName,
        phone: `010000000${30 + index}`,
        passwordHash: null,
      });
      const business: Business = {
        id: this.newId('sup'),
        kind: 'SUPPLIER',
        tradeName: row.tradeName,
        legalName: row.legalName,
        description: row.description,
        cityId: 'cty_tanta',
        verificationStatus: row.verified,
        ownerUserId: owner.id,
        phone: row.phone,
        whatsapp: row.whatsapp,
        address: row.address,
        businessHours: row.businessHours,
        categories: row.categories,
        profileViews: 0,
      };
      this.businesses.set(business.id, business);
      this.memberships.push({ userId: owner.id, businessId: business.id, memberRole: 'OWNER' });
      row.products.forEach((seed) => {
        const product: Product = {
          id: this.newId('prd'),
          supplierId: business.id,
          viewsCount: 0,
          ...seed,
        };
        this.products.set(product.id, product);
      });
    });
  }

  /**
   * The seeded freelancer starts with a half-filled profile and no CV on purpose,
   * so the "complete your profile before applying" rule is visible immediately.
   */
  private seedFreelancerProfile(): void {
    const freelancer = [...this.users.values()].find((user) => user.accountType === 'FREELANCER');
    if (!freelancer) return;
    this.freelancerProfiles.set(freelancer.id, {
      userId: freelancer.id,
      headline: 'باريستا',
      dateOfBirth: '2001-04-12',
      governorateId: 'gov_gharbia',
      educationLevel: 'بكالوريوس',
      addressLine: 'طنطا – شارع سعيد',
      bio: '',
      cityId: 'cty_tanta',
      skills: ['تحضير القهوة'],
      experienceYears: 1,
      expectedSalaryMinor: null,
      availability: 'IMMEDIATE',
      employmentTypes: ['FULL_TIME'],
      updatedAt: new Date(),
    });
  }

  // ── freelancer profile helpers ───────────────────────────────────────────

  freelancerProfile(userId: string): FreelancerProfile {
    const existing = this.freelancerProfiles.get(userId);
    if (existing) return existing;
    const fresh: FreelancerProfile = {
      userId,
      headline: '',
      dateOfBirth: null,
      governorateId: null,
      educationLevel: null,
      addressLine: null,
      bio: '',
      cityId: 'cty_tanta',
      skills: [],
      experienceYears: 0,
      expectedSalaryMinor: null,
      availability: 'IMMEDIATE',
      employmentTypes: [],
      updatedAt: new Date(),
    };
    this.freelancerProfiles.set(userId, fresh);
    return fresh;
  }

  cvFor(userId: string): StoredDocument | undefined {
    return [...this.documents.values()]
      .filter((doc) => doc.ownerUserId === userId && doc.kind === 'CV')
      .sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime())[0];
  }

  /** Every file a freelancer has uploaded, newest first (CVs, certificates, avatar). */
  documentsFor(userId: string): StoredDocument[] {
    return [...this.documents.values()]
      .filter((doc) => doc.ownerUserId === userId)
      .sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime());
  }

  avatarFor(userId: string): StoredDocument | undefined {
    return [...this.documents.values()]
      .filter((doc) => doc.ownerUserId === userId && doc.kind === 'AVATAR')
      .sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime())[0];
  }

  /** Profile cover banner for a business (restaurant or supplier). */
  coverFor(businessId: string): StoredDocument | undefined {
    return [...this.documents.values()]
      .filter((doc) => doc.ownerUserId === businessId && doc.kind === 'COVER')
      .sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime())[0];
  }

  /**
   * Weighted, not guessed: each listed requirement contributes a fixed share so the
   * number the app shows is the same one the apply endpoint enforces.
   */
  profileCompleteness(userId: string): number {
    const profile = this.freelancerProfiles.get(userId);
    const user = this.users.get(userId);
    let score = 0;
    if (user?.fullName) score += 5;
    if (user?.phone) score += 5;
    if (this.avatarFor(userId)) score += 10;
    if (profile?.headline) score += 10;
    if (profile?.bio && profile.bio.trim().length >= 20) score += 10;
    if ((profile?.skills.length ?? 0) > 0) score += 15;
    if ((profile?.skills.length ?? 0) >= 3) score += 5;
    if (profile?.experienceYears) score += 10;
    if (profile?.expectedSalaryMinor) score += 5;
    if ((profile?.employmentTypes.length ?? 0) > 0) score += 5;
    if (this.cvFor(userId)) score += 20;
    return Math.min(score, 100);
  }
}
