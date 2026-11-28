import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { CapabilityGuard, CurrentPrincipal, JwtAuthGuard, Principal, RequireAccountType, RequireCaps } from '../auth/auth.guard';
import { ApiError, notFound, ZodPipe } from '../common/api-error';
import { DocumentLinksService } from '../media/document-links.service';
import { ApplicationStatus, JobPost, JobStatus, StoreService } from '../store/store.service';
import {
  applicantListQuerySchema,
  ApplicantListQuery,
  createJobSchema,
  CreateJobInput,
  jobListQuerySchema,
  JobListQueryInput,
  updateApplicantStatusSchema,
  UpdateApplicantStatusInput,
  updateJobSchema,
  UpdateJobInput,
} from './restaurant.schemas';

/** Fields an applicant already saw; frozen once the first application arrives. */
const LOCKED_AFTER_APPLICATIONS: Array<keyof JobPost> = [
  'title',
  'description',
  'requirements',
  'workType',
  'salaryType',
  'salaryMinMinor',
  'salaryMaxMinor',
  'minAge',
  'maxAge',
  'minExperienceYears',
  'vacancies',
  'workLocation',
  'governorateId',
];

/** The only moves the product allows on an application (docs/07 §8.3). */
const ALLOWED_TRANSITIONS: Record<ApplicationStatus, ApplicationStatus[]> = {
  NEW: ['UNDER_REVIEW', 'CONTACTED', 'ACCEPTED', 'REJECTED'],
  UNDER_REVIEW: ['CONTACTED', 'ACCEPTED', 'REJECTED'],
  CONTACTED: ['ACCEPTED', 'REJECTED'],
  ACCEPTED: [],
  REJECTED: [],
  WITHDRAWN: [],
};

@Controller('v1/restaurant')
@UseGuards(JwtAuthGuard, CapabilityGuard)
@RequireAccountType('RESTAURANT')
export class RestaurantController {
  constructor(
    private readonly store: StoreService,
    private readonly links: DocumentLinksService,
  ) {}

  // ── My Jobs ──────────────────────────────────────────────────────────────

  @Get('jobs')
  @RequireCaps('jobs.manage')
  listJobs(@CurrentPrincipal() principal: Principal, @Query(new ZodPipe(jobListQuerySchema)) query: JobListQueryInput) {
    const tenantId = this.requireBusiness(principal);
    const needle = query.q?.toLowerCase();
    const all = [...this.store.jobs.values()].filter((job) => job.restaurantId === tenantId);

    const visible = all
      .filter((job) => (query.status && query.status !== 'ALL' ? job.status === query.status : job.status !== 'ARCHIVED'))
      .filter((job) => !needle || job.title.toLowerCase().includes(needle))
      .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());

    return {
      data: visible.slice(query.offset, query.offset + query.limit).map((job) => this.jobCard(job)),
      counts: {
        total: all.filter((job) => job.status !== 'ARCHIVED').length,
        published: all.filter((job) => job.status === 'PUBLISHED').length,
        draft: all.filter((job) => job.status === 'DRAFT').length,
        closed: all.filter((job) => job.status === 'CLOSED').length,
        archived: all.filter((job) => job.status === 'ARCHIVED').length,
        applicants: this.applicationsFor(tenantId).length,
        newApplicants: this.applicationsFor(tenantId).filter((application) => application.status === 'NEW').length,
      },
      page: { total: visible.length, limit: query.limit, offset: query.offset },
    };
  }

  @Get('jobs/:id')
  @RequireCaps('jobs.manage')
  getJob(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    return this.jobPayload(this.requireJob(principal, id));
  }

  @Post('jobs')
  @HttpCode(201)
  @RequireCaps('jobs.create')
  createJob(
    @CurrentPrincipal() principal: Principal,
    @Body(new ZodPipe(createJobSchema)) body: CreateJobInput,
  ) {
    const tenantId = this.requireBusiness(principal);
    const now = new Date();
    const job: JobPost = {
      id: this.store.newId('job'),
      restaurantId: tenantId,
      title: body.title,
      categoryId: body.categoryId ?? null,
      description: body.description,
      requirements: body.requirements,
      responsibilities: body.responsibilities,
      workType: body.workType,
      shiftDetails: body.shiftDetails,
      workingHours: body.workingHours,
      minExperienceYears: body.minExperienceYears ?? null,
      minAge: body.minAge ?? null,
      maxAge: body.maxAge ?? null,
      salaryType: body.salaryType,
      salaryMinMinor: body.salaryMinMinor ?? null,
      salaryMaxMinor: body.salaryMaxMinor ?? null,
      salaryPeriod: body.salaryPeriod,
      vacancies: body.vacancies,
      contactNumber: body.contactNumber ?? null,
      skills: body.skills,
      workLocation: body.workLocation,
      governorateId: body.governorateId,
      cityId: body.cityId,
      requiredDocuments: body.requiredDocuments,
      status: 'DRAFT',
      viewsCount: 0,
      createdAt: now,
      updatedAt: now,
      publishedAt: null,
      closedAt: null,
      archivedAt: null,
      applicationDeadline: this.deadline(body.applicationDeadlineDays),
    };

    if (body.status === 'PUBLISHED') this.publishJob(job, principal.userId);

    this.store.jobs.set(job.id, job);
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: job.publishedAt ? 'job.published' : 'job.draft_created',
      subjectType: 'JOB',
      subjectId: job.id,
      metadata: { title: job.title },
      occurredAt: now,
    });

    return this.jobPayload(job);
  }

  @Patch('jobs/:id')
  @RequireCaps('jobs.manage')
  updateJob(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(updateJobSchema)) body: UpdateJobInput,
  ) {
    const job = this.requireJob(principal, id);
    if (job.status === 'ARCHIVED') {
      throw new ApiError(409, 'JOB_ARCHIVED', 'This job is archived and can no longer be edited.', 'الإعلان مؤرشف ولا يمكن تعديله.');
    }

    const applicants = this.applicationsForJob(job.id);
    if (applicants.length > 0) {
      const changedLocked = LOCKED_AFTER_APPLICATIONS.filter((field) => {
        const next = (body as Record<string, unknown>)[field as string];
        if (next === undefined) return false;
        const current = (job as unknown as Record<string, unknown>)[field as string];
        return next !== current;
      });
      if (changedLocked.length > 0) {
        throw new ApiError(
          409,
          'JOB_LOCKED_AFTER_APPLICATIONS',
          'Job details are locked because people have already applied. Close it and post a new one, or edit only the free fields.',
          'تم تقديم طلبات على هذا الإعلان، فلا يمكن تعديل بياناته الأساسية. أغلق الإعلان وانشر إعلانًا جديدًا.',
          { lockedFields: changedLocked },
        );
      }
    }

    // Merged view so a partial update can never create an inconsistent job.
    const merged = {
      ...job,
      ...body,
      applicationDeadline:
        body.applicationDeadlineDays !== undefined ? this.deadline(body.applicationDeadlineDays) : job.applicationDeadline,
    };
    this.assertJobConsistent(merged);

    for (const [key, value] of Object.entries(body)) {
      if (key === 'applicationDeadlineDays') continue;
      if (value === undefined) continue;
      (job as unknown as Record<string, unknown>)[key] = value;
    }
    if (body.applicationDeadlineDays !== undefined) job.applicationDeadline = merged.applicationDeadline;
    job.updatedAt = new Date();

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'job.updated',
      subjectType: 'JOB',
      subjectId: job.id,
      metadata: { fields: Object.keys(body) },
      occurredAt: job.updatedAt,
    });

    return this.jobPayload(job);
  }

  @Post('jobs/:id/publish')
  @HttpCode(200)
  @RequireCaps('jobs.publish')
  publish(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const job = this.requireJob(principal, id);
    if (job.status === 'ARCHIVED') {
      throw new ApiError(409, 'JOB_ARCHIVED', 'This job is archived.', 'الإعلان مؤرشف.');
    }
    if (job.status === 'PUBLISHED') return this.jobPayload(job);
    this.publishJob(job, principal.userId);
    return this.jobPayload(job);
  }

  @Post('jobs/:id/close')
  @HttpCode(200)
  @RequireCaps('jobs.manage')
  close(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const job = this.requireJob(principal, id);
    if (job.status === 'CLOSED') return this.jobPayload(job);
    job.status = 'CLOSED';
    job.closedAt = new Date();
    job.updatedAt = job.closedAt;
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'job.closed',
      subjectType: 'JOB',
      subjectId: job.id,
      occurredAt: job.closedAt,
    });
    return this.jobPayload(job);
  }

  /** Duplicate = a fresh draft; the original is untouched. */
  @Post('jobs/:id/duplicate')
  @HttpCode(201)
  @RequireCaps('jobs.create')
  duplicate(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const source = this.requireJob(principal, id);
    const now = new Date();
    const copy: JobPost = {
      ...source,
      id: this.store.newId('job'),
      title: `${source.title} (نسخة)`,
      status: 'DRAFT',
      viewsCount: 0,
      createdAt: now,
      updatedAt: now,
      publishedAt: null,
      closedAt: null,
      archivedAt: null,
    };
    this.store.jobs.set(copy.id, copy);
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'job.duplicated',
      subjectType: 'JOB',
      subjectId: copy.id,
      metadata: { sourceJobId: source.id },
      occurredAt: now,
    });
    return this.jobPayload(copy);
  }

  /** Delete is archive: applicants keep their history. */
  @Delete('jobs/:id')
  @RequireCaps('jobs.manage')
  archive(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const job = this.requireJob(principal, id);
    job.status = 'ARCHIVED';
    job.archivedAt = new Date();
    job.updatedAt = job.archivedAt;
    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'job.archived',
      subjectType: 'JOB',
      subjectId: job.id,
      occurredAt: job.archivedAt,
    });
    return { ok: true, id: job.id, status: job.status };
  }

  // ── Applications (Recruitment → Applications) ────────────────────────────

  @Get('jobs/:id/applicants')
  @RequireCaps('applicants.view')
  applicants(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Query(new ZodPipe(applicantListQuerySchema)) query: ApplicantListQuery,
  ) {
    const job = this.requireJob(principal, id);
    const needle = query.q?.toLowerCase();
    const all = this.applicationsForJob(job.id);
    const filtered = all
      .filter((application) => !query.status || application.status === query.status)
      .filter(
        (application) =>
          !needle ||
          application.snapshot.fullName.toLowerCase().includes(needle) ||
          application.snapshot.phone.includes(needle),
      )
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());

    return {
      job: this.jobCard(job),
      data: filtered.slice(query.offset, query.offset + query.limit).map((application) => this.applicantCard(application.id)),
      counts: this.statusCounts(all),
      page: { total: filtered.length, limit: query.limit, offset: query.offset },
    };
  }

  @Get('applicants/:id')
  @RequireCaps('applicants.view')
  applicant(@CurrentPrincipal() principal: Principal, @Param('id') id: string) {
    const application = this.requireApplication(principal, id);
    const job = this.store.jobs.get(application.jobId);
    const profile = this.store.freelancerProfiles.get(application.freelancerId);
    const user = this.store.users.get(application.freelancerId);

    return {
      id: application.id,
      status: application.status,
      coverNote: application.coverNote,
      createdAt: application.createdAt.toISOString(),
      updatedAt: application.updatedAt.toISOString(),
      job: { id: application.jobId, title: job?.title ?? '' },
      /** What was true when they applied. */
      snapshot: {
        ...application.snapshot,
        capturedAt: application.snapshot.capturedAt.toISOString(),
      },
      /** What is true now — shown as "الملف الحالي" so the restaurant is not misled. */
      current: {
        fullName: user?.fullName ?? '',
        phone: user?.phone ?? '',
        email: user?.email ?? null,
        age: this.ageOf(profile?.dateOfBirth ?? null),
        headline: profile?.headline ?? '',
        bio: profile?.bio ?? '',
        cityId: profile?.cityId ?? null,
        governorateId: profile?.governorateId ?? null,
        addressLine: profile?.addressLine ?? null,
        educationLevel: profile?.educationLevel ?? null,
        experienceYears: profile?.experienceYears ?? 0,
        skills: profile?.skills ?? [],
      },
      cv: {
        documentId: application.cvDocumentId,
        url: `/v1/restaurant/applications/${application.id}/cv`,
        viewUrl: this.links.viewUrl(application.cvDocumentId),
        downloadUrl: this.links.downloadUrl(application.cvDocumentId),
      },
      documents: this.store.documentsFor(application.freelancerId).map((document) => ({
        id: document.id,
        kind: document.kind,
        filename: document.filename,
        url: `/v1/freelancer/documents/${document.id}/download`,
      })),
      avatar: this.store.avatarFor(application.freelancerId)
        ? { url: `/v1/restaurant/applications/${application.id}/avatar` }
        : null,
      history: application.history.map((entry) => ({ status: entry.status, at: entry.at.toISOString() })),
      decision: application.decidedAt
        ? { at: application.decidedAt.toISOString(), reason: application.decisionReason ?? null }
        : null,
      allowedTransitions: ALLOWED_TRANSITIONS[application.status],
    };
  }

  @Patch('applicants/:id/status')
  @RequireCaps('applicants.decide')
  updateApplicantStatus(
    @CurrentPrincipal() principal: Principal,
    @Param('id') id: string,
    @Body(new ZodPipe(updateApplicantStatusSchema)) body: UpdateApplicantStatusInput,
  ) {
    const application = this.requireApplication(principal, id);
    const allowed = ALLOWED_TRANSITIONS[application.status];
    if (!allowed.includes(body.status)) {
      throw new ApiError(
        409,
        'INVALID_STATUS_TRANSITION',
        `An application in ${application.status} cannot move to ${body.status}.`,
        'لا يمكن نقل الطلب إلى هذه الحالة من حالته الحالية.',
        { current: application.status, allowed },
      );
    }

    const now = new Date();
    application.status = body.status;
    application.updatedAt = now;
    application.history.push({ status: body.status, at: now, byUserId: principal.userId });
    if (body.status === 'ACCEPTED' || body.status === 'REJECTED') {
      application.decidedAt = now;
      application.decisionReason = body.reason;
    }

    this.store.notifications.set(this.store.newId('ntf'), {
      userId: application.freelancerId,
      titleAr: `تحديث حالة طلبك: ${STATUS_LABEL_AR[body.status]}`,
      routeKey: `/freelancer/applications?applicationId=${application.id}`,
    });

    this.store.audits.push({
      actorId: principal.userId,
      actorType: 'RESTAURANT',
      action: 'application.status_change',
      subjectType: 'APPLICATION',
      subjectId: application.id,
      metadata: { status: body.status, reason: body.reason ?? null },
      occurredAt: now,
    });

    return this.applicantCard(application.id);
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  private requireBusiness(principal: Principal): string {
    const business = principal.session.business;
    if (!business) throw new ApiError(404, 'NOT_FOUND', 'Business not found.', 'النشاط غير موجود.');
    return business.id;
  }

  private requireJob(principal: Principal, id: string): JobPost {
    const job = this.store.jobs.get(id);
    // Another restaurant's job is a 404, never a 403.
    if (!job || job.restaurantId !== this.requireBusiness(principal)) throw notFound('Job');
    return job;
  }

  private requireApplication(principal: Principal, id: string) {
    const application = this.store.applications.get(id);
    if (!application || application.restaurantId !== this.requireBusiness(principal)) throw notFound('Application');
    return application;
  }

  private applicationsFor(tenantId: string) {
    return [...this.store.applications.values()].filter((application) => application.restaurantId === tenantId);
  }

  private applicationsForJob(jobId: string) {
    return [...this.store.applications.values()].filter((application) => application.jobId === jobId);
  }

  private deadline(days?: number): Date | null {
    return days ? new Date(Date.now() + days * 86_400_000) : null;
  }

  private ageOf(dateOfBirth: string | null): number | null {
    if (!dateOfBirth) return null;
    const born = new Date(dateOfBirth);
    if (Number.isNaN(born.getTime())) return null;
    const diff = Date.now() - born.getTime();
    return Math.max(0, Math.floor(diff / (365.25 * 86_400_000)));
  }

  private statusCounts(applications: Array<{ status: ApplicationStatus }>) {
    const base = { total: applications.length, NEW: 0, UNDER_REVIEW: 0, CONTACTED: 0, ACCEPTED: 0, REJECTED: 0, WITHDRAWN: 0 };
    for (const application of applications) base[application.status] += 1;
    return base;
  }

  /** Everything publishable must be present — the DB CHECK, surfaced as a 422. */
  private assertJobConsistent(job: JobPost): void {
    const missing: string[] = [];
    if (job.title.trim().length < 3) missing.push('title');
    if (job.description.trim().length < 20) missing.push('description');
    if (job.requirements.trim().length < 10) missing.push('requirements');
    if (!job.workLocation?.trim()) missing.push('workLocation');
    if (!job.governorateId) missing.push('governorateId');
    if (!job.cityId) missing.push('cityId');
    if (!job.vacancies || job.vacancies < 1) missing.push('vacancies');
    if (job.salaryType === 'FIXED' && (job.salaryMinMinor ?? null) === null) missing.push('salaryMinMinor');
    if (
      job.salaryMinMinor !== null &&
      job.salaryMaxMinor !== null &&
      job.salaryMaxMinor < job.salaryMinMinor
    ) {
      missing.push('salaryMaxMinor');
    }
    if (job.minAge !== null && job.minAge !== undefined && (job.minAge as number) < 16) missing.push('minAge');
    if (
      job.minAge !== null &&
      job.minAge !== undefined &&
      job.maxAge !== null &&
      job.maxAge !== undefined &&
      (job.maxAge as number) < (job.minAge as number)
    ) {
      missing.push('maxAge');
    }
    if (missing.length > 0) {
      throw new ApiError(
        422,
        'JOB_VALUES_INCONSISTENT',
        'Some job fields are missing or inconsistent.',
        'فيه بيانات ناقصة أو غير متوافقة في الإعلان.',
        { fields: missing },
      );
    }
  }

  private publishJob(job: JobPost, actorId: string): void {
    this.assertJobConsistent(job);
    const now = new Date();
    job.status = 'PUBLISHED';
    job.publishedAt = job.publishedAt ?? now;
    job.closedAt = null;
    job.updatedAt = now;
    if (!job.applicationDeadline) job.applicationDeadline = new Date(now.getTime() + 30 * 86_400_000);
    void actorId;
  }

  private jobCard(job: JobPost) {
    const applicants = this.applicationsForJob(job.id);
    return {
      id: job.id,
      title: job.title,
      status: job.status,
      publishedAt: job.publishedAt?.toISOString() ?? null,
      createdAt: job.createdAt.toISOString(),
      updatedAt: job.updatedAt.toISOString(),
      applicantsCount: applicants.length,
      newApplicantsCount: applicants.filter((application) => application.status === 'NEW').length,
      vacancies: job.vacancies,
      workType: job.workType,
      salary: {
        type: job.salaryType,
        amountMinor: job.salaryMinMinor,
        maxMinor: job.salaryMaxMinor,
        currency: 'EGP',
        period: job.salaryPeriod,
        negotiable: job.salaryType !== 'FIXED',
      },
      canEdit: applicants.length === 0 && job.status !== 'ARCHIVED',
      canPublish: job.status === 'DRAFT' || job.status === 'CLOSED',
      canClose: job.status === 'PUBLISHED',
      canArchive: job.status !== 'ARCHIVED',
    };
  }

  private jobPayload(job: JobPost) {
    return {
      ...this.jobCard(job),
      description: job.description,
      requirements: job.requirements,
      responsibilities: job.responsibilities ?? '',
      skills: job.skills,
      workLocation: job.workLocation,
      governorateId: job.governorateId,
      cityId: job.cityId,
      workingHours: job.workingHours ?? '',
      shiftDetails: job.shiftDetails ?? '',
      minExperienceYears: job.minExperienceYears,
      minAge: job.minAge,
      maxAge: job.maxAge,
      contactNumber: job.contactNumber ?? null,
      requiredDocuments: job.requiredDocuments,
      deadline: job.applicationDeadline?.toISOString() ?? null,
      archivedAt: job.archivedAt?.toISOString() ?? null,
      closedAt: job.closedAt?.toISOString() ?? null,
      /** Explains the lock in the UI before the user tries to edit. */
      lockedFields: this.applicationsForJob(job.id).length > 0 ? LOCKED_AFTER_APPLICATIONS : [],
    };
  }

  private applicantCard(applicationId: string) {
    const application = this.store.applications.get(applicationId)!;
    const job = this.store.jobs.get(application.jobId);
    const profile = this.store.freelancerProfiles.get(application.freelancerId);
    const user = this.store.users.get(application.freelancerId);
    return {
      id: application.id,
      status: application.status,
      createdAt: application.createdAt.toISOString(),
      updatedAt: application.updatedAt.toISOString(),
      job: { id: application.jobId, title: job?.title ?? '' },
      applicant: {
        id: application.freelancerId,
        fullName: application.snapshot.fullName,
        phone: application.snapshot.phone,
        age: application.snapshot.age,
        cityId: application.snapshot.cityId,
        educationLevel: application.snapshot.educationLevel,
        experienceYears: application.snapshot.experienceYears,
        skills: application.snapshot.skills,
        headline: application.snapshot.headline,
      },
      /** Live profile change indicator, so a rename never looks like a bug. */
      profileChanged:
        (user?.fullName ?? '') !== application.snapshot.fullName ||
        (profile?.skills ?? []).join('|') !== application.snapshot.skills.join('|'),
      hasCv: Boolean(application.cvDocumentId),
      allowedTransitions: ALLOWED_TRANSITIONS[application.status],
    };
  }
}

const STATUS_LABEL_AR: Record<ApplicationStatus, string> = {
  NEW: 'جديد',
  UNDER_REVIEW: 'قيد المراجعة',
  CONTACTED: 'تم التواصل',
  ACCEPTED: 'مقبول',
  REJECTED: 'مرفوض',
  WITHDRAWN: 'منسحب',
};

export const JOB_STATUSES: JobStatus[] = ['DRAFT', 'PUBLISHED', 'CLOSED', 'EXPIRED', 'ARCHIVED'];
