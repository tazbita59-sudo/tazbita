import { Body, Controller, Delete, Get, Param, Patch, Post, Query, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { CapabilityGuard, CurrentPrincipal, JwtAuthGuard, Principal, RequireAccountType, RequireCaps } from '../auth/auth.guard';
import { ApiError, notFound, ZodPipe } from '../common/api-error';
import { DocumentLinksService } from '../media/document-links.service';
import { StoreService } from '../store/store.service';
import {
  ApplyInput,
  ApplicantQuery,
  applicantQuerySchema,
  applySchema,
  MAX_CV_BYTES,
  UpdateFreelancerProfileInput,
  updateFreelancerProfileSchema,
  uploadDocumentSchema,
  UploadDocumentInput,
} from './recruitment.schemas';

/** Profile must be at least this complete before an application is accepted. */
const MIN_COMPLETENESS_TO_APPLY = 60;

@Controller('v1')
export class RecruitmentController {
  constructor(
    private readonly store: StoreService,
    private readonly links: DocumentLinksService,
  ) {}

  // ── freelancer profile ───────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('profile.edit')
  @Get('freelancer/profile')
  getProfile(@CurrentPrincipal() principal: Principal) {
    return this.profilePayload(principal.userId);
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('profile.edit')
  @Patch('freelancer/profile')
  updateProfile(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(updateFreelancerProfileSchema)) body: UpdateFreelancerProfileInput,
  ) {
    const profile = this.store.freelancerProfile(principal.userId);
    if (body.headline !== undefined) profile.headline = body.headline;
    if (body.bio !== undefined) profile.bio = body.bio;
    if (body.cityId !== undefined) profile.cityId = body.cityId;
    if (body.skills !== undefined) profile.skills = [...new Set(body.skills)];
    if (body.experienceYears !== undefined) profile.experienceYears = body.experienceYears;
    if (body.expectedSalaryMinor !== undefined) profile.expectedSalaryMinor = body.expectedSalaryMinor;
    if (body.availability !== undefined) profile.availability = body.availability;
    if (body.employmentTypes !== undefined) profile.employmentTypes = body.employmentTypes;
    profile.updatedAt = new Date();

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'FREELANCER',
      action: 'freelancer.profile.updated',
      subjectType: 'freelancer_profile',
      subjectId: principal.userId,
      occurredAt: new Date(),
    });

    return this.profilePayload(principal.userId);
  }

  // ── freelancer documents (CV first) ──────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('documents.manage')
  @Get('freelancer/documents')
  listDocuments(@CurrentPrincipal() principal: Principal) {
    return {
      data: [...this.store.documents.values()]
        .filter((doc) => doc.ownerUserId === principal.userId)
        .sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime())
        .map((doc) => this.documentPayload(doc)),
    };
  }

  /**
   * JSON + base64 rather than multipart: it keeps one code path for web and
   * mobile, and the 5 MB ceiling is checked before the buffer is allocated.
   */
  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('documents.manage')
  @Post('freelancer/documents')
  uploadDocument(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(uploadDocumentSchema)) body: UploadDocumentInput,
  ) {
    const raw = body.contentBase64.includes(',')
      ? body.contentBase64.slice(body.contentBase64.indexOf(',') + 1)
      : body.contentBase64;
    const content = Buffer.from(raw, 'base64');

    if (content.length === 0) {
      throw new ApiError(422, 'EMPTY_FILE', 'The file is empty.', 'الملف فارغ.');
    }
    if (content.length > MAX_CV_BYTES) {
      throw new ApiError(413, 'FILE_TOO_LARGE', 'The file exceeds 5 MB.', 'حجم الملف أكبر من 5 ميجابايت.');
    }

    // A freelancer keeps one CV: uploading again replaces it, so "download CV"
    // never depends on which copy the restaurant picked.
    if (body.kind === 'CV') {
      for (const [id, doc] of this.store.documents) {
        if (doc.ownerUserId === principal.userId && doc.kind === 'CV') this.store.documents.delete(id);
      }
    }

    const document = {
      id: this.store.newId('doc'),
      ownerUserId: principal.userId,
      kind: body.kind,
      filename: body.filename,
      mimeType: body.mimeType,
      sizeBytes: content.length,
      content,
      uploadedAt: new Date(),
    };
    this.store.documents.set(document.id, document);

    return { ...this.documentPayload(document), completenessPct: this.store.profileCompleteness(principal.userId) };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('documents.manage')
  @Delete('freelancer/documents/:id')
  deleteDocument(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const document = this.store.documents.get(id);
    if (!document || document.ownerUserId !== principal.userId) throw notFound('Document');
    this.store.documents.delete(id);
    return { ok: true, completenessPct: this.store.profileCompleteness(principal.userId) };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireCaps('documents.manage')
  @Get('freelancer/documents/:id/download')
  async downloadOwnDocument(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Res() res: Response,
  ): Promise<void> {
    const document = this.store.documents.get(id);
    if (!document || document.ownerUserId !== principal.userId) throw notFound('Document');
    this.sendDocument(res, document.filename, document.mimeType, document.content);
  }

  // ── apply ────────────────────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('jobs.apply')
  @Post('jobs/:id/apply')
  apply(
    @CurrentPrincipal() principal: Principal,
    @Param('id') jobId: string,
    @Body(new ZodPipe(applySchema)) body: ApplyInput,
  ) {
    const job = this.store.jobs.get(jobId);
    if (!job || job.status !== 'PUBLISHED') throw notFound('Job');

    if (job.applicationDeadline && job.applicationDeadline.getTime() < Date.now()) {
      throw new ApiError(409, 'JOB_CLOSED', 'This job is no longer accepting applications.', 'انتهى موعد التقديم على هذه الوظيفة.');
    }

    const existing = [...this.store.applications.values()].find(
      (application) => application.jobId === jobId && application.freelancerId === principal.userId,
    );
    if (existing && existing.status !== 'WITHDRAWN') {
      throw new ApiError(409, 'ALREADY_APPLIED', 'You have already applied to this job.', 'لقد تقدمت لهذه الوظيفة بالفعل.');
    }
    if (existing) this.store.applications.delete(existing.id);

    const cv = body.cvDocumentId
      ? this.store.documents.get(body.cvDocumentId)
      : this.store.cvFor(principal.userId);
    if (!cv || cv.ownerUserId !== principal.userId || cv.kind !== 'CV') {
      throw new ApiError(409, 'CV_REQUIRED', 'Upload your CV before applying.', 'ارفع سيرتك الذاتية قبل التقديم.');
    }

    // A photo is mandatory: the restaurant must be able to put a face to the
    // application before it reaches their inbox.
    if (!this.store.avatarFor(principal.userId)) {
      throw new ApiError(409, 'AVATAR_REQUIRED', 'Add a profile photo before applying.', 'أضف صورة شخصية قبل التقديم.');
    }

    const completeness = this.store.profileCompleteness(principal.userId);
    if (completeness < MIN_COMPLETENESS_TO_APPLY) {
      throw new ApiError(
        409,
        'PROFILE_INCOMPLETE',
        'Complete your profile before applying.',
        'أكمل ملفك الشخصي قبل التقديم.',
        { completenessPct: completeness, required: MIN_COMPLETENESS_TO_APPLY },
      );
    }

    const age = this.ageOf(this.store.freelancerProfiles.get(principal.userId)?.dateOfBirth ?? null);
    if (job.minAge !== null && job.minAge !== undefined && age !== null && age < job.minAge) {
      throw new ApiError(
        409,
        'AGE_BELOW_MINIMUM',
        `This job requires an age of at least ${job.minAge}.`,
        `هذه الوظيفة تتطلب سنًا لا يقل عن ${job.minAge} سنة.`,
        { minAge: job.minAge },
      );
    }
    if (job.maxAge !== null && job.maxAge !== undefined && age !== null && age > job.maxAge) {
      throw new ApiError(
        409,
        'AGE_ABOVE_MAXIMUM',
        `This job requires an age of at most ${job.maxAge}.`,
        `هذه الوظيفة تتطلب سنًا لا يزيد عن ${job.maxAge} سنة.`,
        { maxAge: job.maxAge },
      );
    }

    const now = new Date();
    const user = this.store.users.get(principal.userId);
    const profile = this.store.freelancerProfile(principal.userId);
    const application = {
      id: this.store.newId('app'),
      jobId,
      restaurantId: job.restaurantId,
      freelancerId: principal.userId,
      status: 'NEW' as const,
      coverNote: body.coverNote ?? '',
      cvDocumentId: cv.id,
      /** Frozen now: the restaurant reviews what it was shown, forever. */
      snapshot: {
        fullName: user?.fullName ?? '',
        phone: user?.phone ?? '',
        email: user?.email ?? null,
        age,
        cityId: profile.cityId ?? null,
        governorateId: profile.governorateId ?? null,
        addressLine: profile.addressLine ?? null,
        educationLevel: profile.educationLevel ?? null,
        experienceYears: profile.experienceYears,
        skills: [...profile.skills],
        headline: profile.headline,
        cvDocumentId: cv.id,
        capturedAt: now,
      },
      createdAt: now,
      updatedAt: now,
      history: [{ status: 'NEW' as const, at: now, byUserId: principal.userId }],
    };
    this.store.applications.set(application.id, application);

    // The restaurant's inbox is a stored record, not a push-only side effect.
    const owner = this.store.memberships.find((member) => member.businessId === job.restaurantId);
    if (owner) {
      this.store.notifications.set(this.store.newId('ntf'), {
        userId: owner.userId,
        titleAr: `طلب توظيف جديد على «${job.title}»`,
        routeKey: `/restaurant/applicants?applicationId=${application.id}`,
      });
    }

    return {
      id: application.id,
      status: application.status,
      createdAt: application.createdAt.toISOString(),
      job: { id: job.id, title: job.title },
    };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('jobs.withdraw')
  @Get('freelancer/applications')
  myApplications(@CurrentPrincipal() principal: Principal) {
    const data = [...this.store.applications.values()]
      .filter((application) => application.freelancerId === principal.userId)
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime())
      .map((application) => {
        const job = this.store.jobs.get(application.jobId);
        const business = job ? this.store.businesses.get(job.restaurantId) : undefined;
        return {
          id: application.id,
          status: application.status,
          createdAt: application.createdAt.toISOString(),
          updatedAt: application.updatedAt.toISOString(),
          job: {
            id: application.jobId,
            title: job?.title ?? '',
            businessName: business?.tradeName ?? '',
          },
        };
      });
    return { data };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('FREELANCER')
  @RequireCaps('jobs.withdraw')
  @Post('freelancer/applications/:id/withdraw')
  withdraw(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const application = this.store.applications.get(id);
    if (!application || application.freelancerId !== principal.userId) throw notFound('Application');
    if (application.status === 'WITHDRAWN') return { ok: true, status: application.status };
    if (['ACCEPTED', 'REJECTED'].includes(application.status)) {
      throw new ApiError(409, 'INVALID_STATUS', 'This application can no longer be withdrawn.', 'لا يمكن سحب الطلب في هذه المرحلة.');
    }
    application.status = 'WITHDRAWN';
    application.updatedAt = new Date();
    application.history.push({ status: 'WITHDRAWN', at: application.updatedAt, byUserId: principal.userId });
    return { ok: true, status: application.status };
  }

  // ── restaurant inbox ─────────────────────────────────────────────────────

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('applicants.view')
  @Get('restaurant/applications')
  restaurantApplications(
    @CurrentPrincipal() principal: Principal,
    @Query(new ZodPipe(applicantQuerySchema)) query: ApplicantQuery,
  ) {
    const businessId = this.requireBusiness(principal);
    const data = [...this.store.applications.values()]
      .filter((application) => application.restaurantId === businessId)
      .filter((application) => !query.jobId || application.jobId === query.jobId)
      .filter((application) => !query.status || application.status === query.status)
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime())
      .map((application) => {
        const user = this.store.users.get(application.freelancerId);
        const job = this.store.jobs.get(application.jobId);
        const profile = this.store.freelancerProfiles.get(application.freelancerId);
        return {
          id: application.id,
          status: application.status,
          createdAt: application.createdAt.toISOString(),
          job: { id: application.jobId, title: job?.title ?? '' },
          applicant: {
            id: application.freelancerId,
            fullName: application.snapshot.fullName,
            phone: application.snapshot.phone,
            age: application.snapshot.age,
            cityId: application.snapshot.cityId,
            educationLevel: application.snapshot.educationLevel,
            headline: application.snapshot.headline,
            experienceYears: application.snapshot.experienceYears,
            skills: application.snapshot.skills,
          },
          hasCv: true,
          avatar: this.store.avatarFor(application.freelancerId)
            ? { url: `/v1/restaurant/applications/${application.id}/avatar` }
            : null,
        };
      });

    return {
      data,
      counts: {
        total: [...this.store.applications.values()].filter((a) => a.restaurantId === businessId).length,
        new: [...this.store.applications.values()].filter(
          (a) => a.restaurantId === businessId && a.status === 'NEW',
        ).length,
      },
    };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('applicants.view')
  @Get('restaurant/applications/:id')
  restaurantApplication(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const businessId = this.requireBusiness(principal);
    const application = this.store.applications.get(id);
    // Another restaurant's application is a 404, never a 403: no existence leak.
    if (!application || application.restaurantId !== businessId) throw notFound('Application');

    const user = this.store.users.get(application.freelancerId);
    const job = this.store.jobs.get(application.jobId);
    const profile = this.store.freelancerProfile(application.freelancerId);
    return {
      id: application.id,
      status: application.status,
      coverNote: application.coverNote,
      createdAt: application.createdAt.toISOString(),
      job: { id: application.jobId, title: job?.title ?? '' },
      applicant: {
        id: application.freelancerId,
        fullName: application.snapshot.fullName,
        phone: application.snapshot.phone,
        email: application.snapshot.email,
        age: application.snapshot.age,
        headline: application.snapshot.headline,
        bio: profile.bio,
        cityId: application.snapshot.cityId,
        governorateId: application.snapshot.governorateId,
        addressLine: application.snapshot.addressLine,
        educationLevel: application.snapshot.educationLevel,
        skills: application.snapshot.skills,
        experienceYears: application.snapshot.experienceYears,
        availability: profile.availability,
      },
      currentProfile: {
        fullName: user?.fullName ?? '',
        phone: user?.phone ?? '',
        headline: profile.headline,
        skills: profile.skills,
        experienceYears: profile.experienceYears,
      },
      cv: {
        documentId: application.cvDocumentId,
        url: `/v1/restaurant/applications/${application.id}/cv`,
        viewUrl: this.links.viewUrl(application.cvDocumentId),
        downloadUrl: this.links.downloadUrl(application.cvDocumentId),
      },
      avatar: this.store.avatarFor(application.freelancerId)
        ? { url: `/v1/restaurant/applications/${application.id}/avatar` }
        : null,
      history: application.history.map((entry) => ({ status: entry.status, at: entry.at.toISOString() })),
    };
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('applicants.cv.download')
  @Get('restaurant/applications/:id/cv')
  async restaurantCv(@CurrentPrincipal() principal: Principal, @Param('id') id: string, @Res() res: Response): Promise<void> {
    const businessId = this.requireBusiness(principal);
    const application = this.store.applications.get(id);
    if (!application || application.restaurantId !== businessId) throw notFound('Application');

    const document = this.store.documents.get(application.cvDocumentId);
    if (!document) throw notFound('CV');

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'applicant.cv.downloaded',
      subjectType: 'application',
      subjectId: application.id,
      occurredAt: new Date(),
    });

    this.sendDocument(res, document.filename, document.mimeType, document.content);
  }

  @UseGuards(JwtAuthGuard, CapabilityGuard)
  @RequireAccountType('RESTAURANT')
  @RequireCaps('applicants.view')
  @Get('restaurant/applications/:id/avatar')
  applicantAvatar(@CurrentPrincipal() principal: Principal, @Param('id') id: string, @Res() res: Response): void {
    const businessId = this.requireBusiness(principal);
    const application = this.store.applications.get(id);
    if (!application || application.restaurantId !== businessId) throw notFound('Application');

    const avatar = this.store.avatarFor(application.freelancerId);
    if (!avatar) throw notFound('Avatar');

    res.setHeader('content-type', avatar.mimeType);
    res.setHeader('content-length', String(avatar.content.length));
    res.setHeader('cache-control', 'private, max-age=300');
    res.end(avatar.content);
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  /** Age is derived, never stored (docs/07 §6.1). */
  private ageOf(dateOfBirth: string | null): number | null {
    if (!dateOfBirth) return null;
    const born = new Date(dateOfBirth);
    if (Number.isNaN(born.getTime())) return null;
    return Math.max(0, Math.floor((Date.now() - born.getTime()) / (365.25 * 86_400_000)));
  }

  private requireBusiness(principal: Principal): string {
    const business = principal.session.business;
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');
    return business.id;
  }

  private profilePayload(userId: string) {
    const profile = this.store.freelancerProfile(userId);
    const user = this.store.users.get(userId);
    const cv = this.store.cvFor(userId);
    return {
      userId,
      fullName: user?.fullName ?? '',
      phone: user?.phone ?? '',
      email: user?.email ?? null,
      headline: profile.headline,
      bio: profile.bio,
      cityId: profile.cityId,
      skills: profile.skills,
      experienceYears: profile.experienceYears,
      expectedSalaryMinor: profile.expectedSalaryMinor,
      availability: profile.availability,
      employmentTypes: profile.employmentTypes,
      updatedAt: profile.updatedAt.toISOString(),
      completenessPct: this.store.profileCompleteness(userId),
      cv: cv ? this.documentPayload(cv) : null,
      avatar: this.store.avatarFor(userId)
        ? { path: '/v1/users/me/avatar', updatedAt: this.store.avatarFor(userId)!.uploadedAt.toISOString() }
        : null,
      missing: this.missingProfileFields(userId),
    };
  }

  /** Ordered so the app can show the next thing to fix, not a wall of errors. */
  private missingProfileFields(userId: string): string[] {
    const profile = this.store.freelancerProfile(userId);
    const missing: string[] = [];
    if (!this.store.avatarFor(userId)) missing.push('avatar');
    if (!this.store.cvFor(userId)) missing.push('cv');
    if (!profile.headline) missing.push('headline');
    if (profile.bio.trim().length < 20) missing.push('bio');
    if (profile.skills.length === 0) missing.push('skills');
    if (!profile.experienceYears) missing.push('experienceYears');
    if (!profile.expectedSalaryMinor) missing.push('expectedSalary');
    if (profile.employmentTypes.length === 0) missing.push('employmentTypes');
    return missing;
  }

  private documentPayload(document: { id: string; kind: string; filename: string; mimeType: string; sizeBytes: number; uploadedAt: Date }) {
    return {
      id: document.id,
      kind: document.kind,
      filename: document.filename,
      mimeType: document.mimeType,
      sizeBytes: document.sizeBytes,
      uploadedAt: document.uploadedAt.toISOString(),
      downloadPath: `/v1/freelancer/documents/${document.id}/download`,
      viewUrl: this.links.viewUrl(document.id),
      downloadUrl: this.links.downloadUrl(document.id),
    };
  }

  /** Private by default: no-store, no caching proxies, forced download. */
  private sendDocument(res: Response, filename: string, mimeType: string, content: Buffer): void {
    res.setHeader('content-type', mimeType);
    res.setHeader('content-length', String(content.length));
    res.setHeader('cache-control', 'private, no-store');
    res.setHeader('content-disposition', `attachment; filename*=UTF-8''${encodeURIComponent(filename)}`);
    res.end(content);
  }
}
