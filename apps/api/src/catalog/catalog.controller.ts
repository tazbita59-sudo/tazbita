import { Controller, Get, Header, Param, Query, Res, UseGuards } from '@nestjs/common';
import type { Response } from 'express';
import { ApiError } from '../common/api-error';
import { CurrentPrincipal, CapabilityGuard, JwtAuthGuard, Principal, RequireAccountType, RequireCaps } from '../auth/auth.guard';
import { JobPost, Product, StoreService } from '../store/store.service';
import { PRODUCT_CATEGORIES, categoryName } from './product-categories';
import { buildImportTemplate } from '../supplier/product-import';

const encodeCursor = (offset: number) => Buffer.from(`o:${offset}`).toString('base64url');
const decodeCursor = (cursor?: string): number => {
  if (!cursor) return 0;
  try {
    const raw = Buffer.from(cursor, 'base64url').toString('utf8');
    const value = Number(raw.replace('o:', ''));
    return Number.isFinite(value) && value >= 0 ? value : 0;
  } catch {
    return 0;
  }
};

@Controller('v1')
export class CatalogController {
  constructor(private readonly store: StoreService) {}

  // ── public ───────────────────────────────────────────────────────────────

  @Get('app/config')
  appConfig() {
    return {
      minSupportedVersion: '1.0.0',
      latestVersion: '0.1.0',
      currency: 'EGP',
      defaultCityId: 'cty_tanta',
      jobPostModeration: false,
      payment: {
        methods: ['BANK_TRANSFER', 'VODAFONE_CASH', 'INSTAPAY'],
        reviewSlaHours: 24,
        instructionsAr: 'حوّل المبلغ على حساب المنصة ثم ارفع صورة الإيصال.',
      },
      support: { phone: '+201000000000', whatsapp: '+201000000000', email: 'support@example.com' },
    };
  }

  @Get('lookups/governorates')
  governorates() {
    return { data: [{ id: 'gov_gharbia', nameAr: 'الغربية', nameEn: 'Gharbia' }] };
  }

  @Get('lookups/cities')
  cities() {
    return {
      data: [
        { id: 'cty_tanta', nameAr: 'طنطا', nameEn: 'Tanta', governorateId: 'gov_gharbia' },
        { id: 'cty_mahalla', nameAr: 'المحلة الكبرى', nameEn: 'El Mahalla El Kubra', governorateId: 'gov_gharbia' },
      ],
    };
  }

  @Get('lookups/job-categories')
  jobCategories() {
    return { data: this.jobCategoryOptions() };
  }

  @Get('lookups/product-categories')
  productCategories() {
    return { data: PRODUCT_CATEGORIES };
  }

  /**
   * Blank import workbook — public on purpose: it carries no tenant data, so the
   * supplier can download it before signing in and without a token in a URL.
   */
  @Get('public/product-import-template')
  @Header('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
  @Header('Content-Disposition', 'attachment; filename="tazbita-products-template.xlsx"')
  productImportTemplate(@Res() response: Response) {
    response.end(buildImportTemplate());
  }

  /** Product photos are catalogue content: public, addressed by an opaque id. */
  @Get('media/product/:id')
  productImage(@Param('id') id: string, @Res() response: Response) {
    const product = this.store.products.get(id);
    const document = product?.imageDocumentId ? this.store.documents.get(product.imageDocumentId) : undefined;
    if (!document) throw new ApiError(404, 'NOT_FOUND', 'Image not found.', 'الصورة غير موجودة.');
    response.setHeader('Content-Type', document.mimeType);
    response.setHeader('Cache-Control', 'public, max-age=3600');
    response.end(document.content);
  }

  /** Prices come from the database only — never from the client (§18 rule 11). */
  @Get('billing/plans')
  plans(@Query('audience') audience?: string) {
    const data = [...this.store.plans.values()]
      .filter((plan) => !audience || plan.audience === audience)
      .sort((a, b) => a.priceMinor - b.priceMinor)
      .map((plan) => ({
        id: plan.id,
        code: plan.code,
        audience: plan.audience,
        nameAr: plan.nameAr,
        nameEn: plan.nameEn,
        price: { amountMinor: plan.priceMinor, currency: plan.currency },
        durationDays: plan.durationDays,
        features: plan.features,
      }));
    return { data };
  }

  // ── freelancer: job feed ─────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireCaps('jobs.browse')
  @Get('jobs')
  jobs(
    @CurrentPrincipal() principal: Principal,
    @Query('limit') limit?: string,
    @Query('cursor') cursor?: string,
    @Query('cityId') cityId?: string,
    @Query('categoryId') categoryId?: string,
    @Query('q') q?: string,
  ) {
    const take = Math.min(Math.max(Number(limit ?? 20) || 20, 1), 50);
    const offset = decodeCursor(cursor);
    const needle = q?.trim().toLowerCase();

    const filtered = [...this.store.jobs.values()]
      .filter((job) => job.status === 'PUBLISHED')
      .filter((job) => !cityId || job.cityId === cityId)
      .filter((job) => !categoryId || job.categoryId === categoryId)
      .filter((job) => {
        if (!needle) return true;
        const business = this.store.businesses.get(job.restaurantId);
        return (
          job.title.toLowerCase().includes(needle) ||
          (business?.tradeName.toLowerCase().includes(needle) ?? false)
        );
      })
      .sort((a, b) => (b.publishedAt ?? b.updatedAt).getTime() - (a.publishedAt ?? a.updatedAt).getTime());

    const page = filtered.slice(offset, offset + take);
    const hasMore = offset + take < filtered.length;

    // One query for the whole page rather than one per card.
    const appliedJobIds = new Set(
      [...this.store.applications.values()]
        .filter((application) => application.freelancerId === principal.userId && application.status !== 'WITHDRAWN')
        .map((application) => application.jobId),
    );

    return {
      data: page.map((job) => this.toFeedItem(job, appliedJobIds.has(job.id))),
      page: { nextCursor: hasMore ? encodeCursor(offset + take) : null, hasMore },
      categories: this.jobCategoryOptions(),
    };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireCaps('jobs.browse')
  @Get('jobs/:id')
  job(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const job = this.store.jobs.get(id);
    if (!job || job.status !== 'PUBLISHED') {
      throw new ApiError(404, 'NOT_FOUND', 'Job not found.', 'الوظيفة غير موجودة.');
    }
    const myApplication = [...this.store.applications.values()].find(
      (application) => application.jobId === id && application.freelancerId === principal.userId,
    );
    const cv = this.store.cvFor(principal.userId);
    return {
      ...this.toFeedItem(job, Boolean(myApplication && myApplication.status !== 'WITHDRAWN')),
      description: job.description,
      responsibilities: job.responsibilities ? this.toLines(job.responsibilities) : [],
      requirements: this.toLines(job.requirements),
      skills: job.skills,
      benefits: [],
      workingHours: job.workingHours ?? '',
      workLocation: job.workLocation,
      minExperienceYears: job.minExperienceYears ?? null,
      minAge: job.minAge ?? null,
      maxAge: job.maxAge ?? null,
      salaryType: job.salaryType,
      requiredDocuments: job.requiredDocuments,
      contactNumber: job.contactNumber ?? null,
      vacancies: job.vacancies,
      application: myApplication
        ? { id: myApplication.id, status: myApplication.status, createdAt: myApplication.createdAt.toISOString() }
        : null,
      /** Lets the app disable Apply and explain why before the request is made. */
      eligibility: {
        hasCv: Boolean(cv),
        hasAvatar: Boolean(this.store.avatarFor(principal.userId)),
        completenessPct: this.store.profileCompleteness(principal.userId),
        minCompleteness: 60,
      },
    };
  }

  // ── restaurant ───────────────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @Get('restaurant/dashboard')
  restaurantDashboard(@CurrentPrincipal() principal: Principal) {
    const business = principal.session.business;
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');

    const jobs = [...this.store.jobs.values()].filter((job) => job.restaurantId === business.id);
    const applications = [...this.store.applications.values()].filter(
      (application) => application.restaurantId === business.id,
    );
    return {
      business: { id: business.id, name: business.name, logoUrl: business.logoUrl },
      subscription: principal.session.subscription ?? null,
      kpi: {
        activeJobs: jobs.filter((job) => job.status === 'PUBLISHED').length,
        draftJobs: jobs.filter((job) => job.status === 'DRAFT').length,
        totalApplicants: applications.length,
        newApplicants: applications.filter((application) => application.status === 'NEW').length,
        underReview: applications.filter((application) => application.status === 'UNDER_REVIEW').length,
        contacted: applications.filter((application) => application.status === 'CONTACTED').length,
        accepted: applications.filter((application) => application.status === 'ACCEPTED').length,
      },
      limits: principal.session.limits,
      quickActions: ['create_job', 'manage_jobs', 'view_applicants', 'browse_suppliers'],
      recentActivity: this.restaurantActivity(business.id),
    };
  }

  /** Restaurant → supplier directory: a public projection, never supplier internals. */
  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('directory.browse')
  @Get('restaurant/suppliers')
  supplierDirectory(
    @Query('categoryId') categoryId?: string,
    @Query('cityId') cityId?: string,
    @Query('q') q?: string,
  ) {
    const needle = q?.trim().toLowerCase();
    const suppliers = [...this.store.businesses.values()].filter((b) => b.kind === 'SUPPLIER');
    const data = suppliers
      .map((supplier) => {
        const products = [...this.store.products.values()].filter(
          (product) => product.supplierId === supplier.id && product.status === 'PUBLISHED',
        );
        const categories = supplier.categories?.length
          ? supplier.categories
          : products.map((product) => product.categoryId);
        return {
          id: supplier.id,
          name: supplier.tradeName,
          logoUrl: supplier.logoUrl ?? null,
          verified: supplier.verificationStatus === 'VERIFIED',
          description: supplier.description ?? '',
          cityId: supplier.cityId,
          categories: [...new Set(categories)].map((categoryId) => {
            const found = this.productCategoryOptions().find((option) => option.id === categoryId);
            return { id: categoryId, nameAr: found?.nameAr ?? categoryId, nameEn: found?.nameEn ?? categoryId };
          }),
          productCount: categoryId
            ? products.filter((product) => product.categoryId === categoryId).length
            : products.length,
          _search: [supplier.tradeName, supplier.legalName, supplier.description ?? '', ...products.map((p) => p.name)]
            .join(' ')
            .toLowerCase(),
        };
      })
      .filter((supplier) => !categoryId || supplier.categories.some((c) => c.id === categoryId))
      .filter((supplier) => !cityId || supplier.cityId === cityId)
      .filter((supplier) => !needle || supplier._search.includes(needle))
      .sort((a, b) => Number(b.verified) - Number(a.verified) || b.productCount - a.productCount)
      .map(({ _search, ...supplier }) => supplier);

    return {
      data,
      categories: this.productCategoryOptions(),
      featured: data.filter((supplier) => supplier.verified).slice(0, 3).map((supplier) => supplier.id),
      total: data.length,
    };
  }

  /**
   * Public supplier profile for restaurants (spec §4 Supplier Details). Contact
   * details are exposed because the whole point is a direct call/WhatsApp — the
   * supplier's internal data (limits, members, billing) never is.
   */
  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('directory.browse')
  @Get('restaurant/suppliers/:id')
  supplierProfile(@Param('id') id: string) {
    const supplier = this.store.businesses.get(id);
    if (!supplier || supplier.kind !== 'SUPPLIER') {
      throw new ApiError(404, 'NOT_FOUND', 'Supplier not found.', 'المورد غير موجود.');
    }
    supplier.profileViews = (supplier.profileViews ?? 0) + 1;

    const products = [...this.store.products.values()]
      .filter((product) => product.supplierId === supplier.id && product.status === 'PUBLISHED')
      .sort((a, b) => a.name.localeCompare(b.name, 'ar'));
    const categoryNames = new Map(
      this.productCategoryOptions().map((category) => [category.id, category]),
    );

    return {
      id: supplier.id,
      name: supplier.tradeName,
      legalName: supplier.legalName,
      logoUrl: supplier.logoUrl ?? null,
      description: supplier.description ?? '',
      verified: supplier.verificationStatus === 'VERIFIED',
      verificationStatus: supplier.verificationStatus,
      city: this.cityName(supplier.cityId),
      address: supplier.address ?? null,
      businessHours: supplier.businessHours ?? null,
      phone: supplier.phone,
      whatsapp: supplier.whatsapp ?? supplier.phone,
      categories: (supplier.categories ?? []).map((categoryId) => {
        const found = categoryNames.get(categoryId);
        return { id: categoryId, nameAr: found?.nameAr ?? categoryId, nameEn: found?.nameEn ?? categoryId };
      }),
      stats: { products: products.length, profileViews: supplier.profileViews },
      products: products.map((product) => this.toProductCard(product, categoryNames)),
    };
  }

  /** One published product, used by the product detail sheet; counts a view. */
  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('directory.browse')
  @Get('restaurant/products/:id')
  supplierProduct(@Param('id') id: string) {
    const product = this.store.products.get(id);
    if (!product || product.status !== 'PUBLISHED') {
      throw new ApiError(404, 'NOT_FOUND', 'Product not found.', 'المنتج غير موجود.');
    }
    product.viewsCount = (product.viewsCount ?? 0) + 1;
    const supplier = this.store.businesses.get(product.supplierId);
    const categoryNames = new Map(
      this.productCategoryOptions().map((category) => [category.id, category]),
    );
    return {
      ...this.toProductCard(product, categoryNames),
      supplier: supplier
        ? {
            id: supplier.id,
            name: supplier.tradeName,
            verified: supplier.verificationStatus === 'VERIFIED',
            phone: supplier.phone,
            whatsapp: supplier.whatsapp ?? supplier.phone,
            city: this.cityName(supplier.cityId),
            address: supplier.address ?? null,
          }
        : null,
    };
  }

  // ── supplier ─────────────────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('SUPPLIER')
  @Get('supplier/dashboard')
  supplierDashboard(@CurrentPrincipal() principal: Principal) {
    const business = principal.session.business;
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');

    const products = [...this.store.products.values()].filter(
      (product) => product.supplierId === business.id,
    );
    return {
      business: { id: business.id, name: business.name, logoUrl: business.logoUrl, verificationStatus: business.verificationStatus },
      subscription: principal.session.subscription ?? null,
      kpi: {
        totalProducts: products.length,
        activeProducts: products.filter((product) => product.status === 'PUBLISHED').length,
        outOfStock: products.filter((product) => product.availability === 'OUT_OF_STOCK').length,
        pendingReview: products.filter((product) => product.status === 'PENDING_REVIEW').length,
        profileViews: this.store.businesses.get(business.id)?.profileViews ?? 0,
        productViews: products.reduce((sum, product) => sum + (product.viewsCount ?? 0), 0),
      },
      limits: principal.session.limits,
      quickActions: ['add_product', 'manage_products', 'edit_profile', 'view_analytics'],
      recentActivity: products
        .slice()
        .sort((a, b) => (b.updatedAt?.getTime() ?? 0) - (a.updatedAt?.getTime() ?? 0))
        .slice(0, 5)
        .map((product) => ({
          type: 'PRODUCT',
          titleAr: product.name,
          titleEn: product.name,
          detailAr: product.status === 'PUBLISHED' ? 'منتج منشور' : 'منتج غير منشور',
          detailEn: product.status === 'PUBLISHED' ? 'Published product' : 'Unpublished product',
          at: (product.updatedAt ?? new Date()).toISOString(),
        })),
    };
  }

  // ── billing (shared) ─────────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireCaps('subscription.view')
  @Get('billing/subscription')
  subscription(@CurrentPrincipal() principal: Principal) {
    return {
      current: principal.session.subscription ?? null,
      limits: principal.session.limits,
      history: [],
    };
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  /** Requirements are authored as free text; the app renders them as a checklist. */
  private toLines(value: string): string[] {
    return value
      .split(/\r?\n|•|\u2022/)
      .map((line) => line.replace(/^[-*\s]+/, '').trim())
      .filter((line) => line.length > 0);
  }

  private jobCategoryOptions() {
    return [
      { id: 'jcat_fnb', nameAr: 'مطاعم ومقاهي', nameEn: 'Food & Beverage' },
      { id: 'jcat_service', nameAr: 'خدمة العملاء', nameEn: 'Customer Service' },
      { id: 'jcat_kitchen', nameAr: 'مطبخ', nameEn: 'Kitchen' },
    ];
  }

  private cityOption(id: string) {
    const cities: Record<string, { id: string; nameAr: string; nameEn: string }> = {
      cty_tanta: { id: 'cty_tanta', nameAr: 'طنطا', nameEn: 'Tanta' },
      cty_mahalla: { id: 'cty_mahalla', nameAr: 'المحلة الكبرى', nameEn: 'El Mahalla El Kubra' },
    };
    return cities[id] ?? { id, nameAr: id, nameEn: id };
  }

  private cityName(id: string) {
    const city = this.cityOption(id);
    return { id: city.id, nameAr: city.nameAr, nameEn: city.nameEn };
  }

  private productCategoryOptions() {
    return PRODUCT_CATEGORIES;
  }

  /** The directory card/badge shape shared by the profile and product endpoints. */
  private toProductCard(
    product: Product,
    categories: Map<string, { id: string; nameAr: string; nameEn: string; group?: string }>,
  ) {
    const category = categories.get(product.categoryId);
    return {
      id: product.id,
      name: product.name,
      description: product.description ?? '',
      imageUrl: product.imageDocumentId ? `/api/v1/media/product/${product.id}` : null,
      category: {
        id: product.categoryId,
        nameAr: category?.nameAr ?? categoryName(product.categoryId, 'ar'),
        nameEn: category?.nameEn ?? categoryName(product.categoryId, 'en'),
        group: category?.group ?? null,
      },
      price: {
        amountMinor: product.priceMinor,
        currency: 'EGP',
        unit: product.priceUnit,
        contactForPrice: product.contactForPrice,
        minOrderQuantity: product.minOrderQuantity,
      },
      availability: product.availability ?? 'AVAILABLE',
      transactionType: product.transactionType ?? 'SALE',
      condition: product.condition ?? null,
      brand: product.brand ?? null,
      model: product.model ?? null,
      viewsCount: product.viewsCount ?? 0,
      updatedAt: (product.updatedAt ?? new Date()).toISOString(),
    };
  }

  /** Recent activity for the restaurant dashboard (spec §2). */
  private restaurantActivity(businessId: string) {
    const applications = [...this.store.applications.values()]
      .filter((application) => application.restaurantId === businessId)
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime())
      .slice(0, 4)
      .map((application) => {
        const job = this.store.jobs.get(application.jobId);
        const applicant = this.store.users.get(application.freelancerId);
        return {
          type: 'APPLICATION',
          titleAr: `متقدم جديد على ${job?.title ?? ''}`,
          titleEn: `New applicant for ${job?.title ?? ''}`,
          detailAr: applicant?.fullName ?? '',
          detailEn: applicant?.fullName ?? '',
          at: application.createdAt.toISOString(),
        };
      });

    const jobs = [...this.store.jobs.values()]
      .filter((job) => job.restaurantId === businessId && job.status === 'PUBLISHED')
      .sort((a, b) => (b.publishedAt ?? b.createdAt).getTime() - (a.publishedAt ?? a.createdAt).getTime())
      .slice(0, 3)
      .map((job) => ({
        type: 'JOB',
        titleAr: `تم نشر وظيفة ${job.title}`,
        titleEn: `Published job ${job.title}`,
        detailAr: job.workLocation,
        detailEn: job.workLocation,
        at: (job.publishedAt ?? job.createdAt).toISOString(),
      }));

    return [...applications, ...jobs]
      .sort((a, b) => new Date(b.at).getTime() - new Date(a.at).getTime())
      .slice(0, 6);
  }

  private toFeedItem(job: JobPost, hasApplied = false) {
    const business = this.store.businesses.get(job.restaurantId);
    const category = this.jobCategoryOptions().find((option) => option.id === job.categoryId);
    return {
      id: job.id,
      title: job.title,
      category: category ?? { id: job.categoryId, nameAr: job.categoryId, nameEn: job.categoryId },
      business: {
        id: business?.id ?? job.restaurantId,
        name: business?.tradeName ?? '',
        logoUrl: business?.logoUrl,
        verified: business?.verificationStatus === 'VERIFIED',
      },
      city: this.cityOption(job.cityId),
      workType: job.workType,
      employmentType: job.workType,
      shiftType: job.shiftDetails ?? null,
      workLocation: job.workLocation,
      minExperienceYears: job.minExperienceYears ?? null,
      salary: {
        type: job.salaryType,
        amountMinor: job.salaryMinMinor,
        maxMinor: job.salaryMaxMinor,
        currency: 'EGP',
        period: job.salaryPeriod,
        negotiable: job.salaryType !== 'FIXED',
      },
      publishedAt: job.publishedAt?.toISOString() ?? job.updatedAt.toISOString(),
      deadline: job.applicationDeadline?.toISOString() ?? null,
      vacancies: job.vacancies,
      isFeatured: false,
      hasApplied,
      isSaved: false,
    };
  }
}
