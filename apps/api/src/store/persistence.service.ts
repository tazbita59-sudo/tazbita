import {
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnModuleDestroy,
} from '@nestjs/common';
import { PrismaClient } from '@prisma/client';
import { StoreService } from './store.service';

/**
 * PostgreSQL persistence for the working set in StoreService.
 *
 * The controllers keep using StoreService's Maps (fast, no query layer), and
 * this service makes that state durable:
 *   • on boot it loads every table into the Maps, so a restart resumes where
 *     the last process stopped;
 *   • after each mutating request it writes the Maps back in one transaction
 *     (upsert everything present, delete rows that disappeared).
 *
 * Row counts here are small (a marketplace's accounts, jobs, products), so a
 * full sync per mutation is cheap and removes every "did we forget to save
 * this field" risk. Move to per-entity repositories when the tables grow.
 */
@Injectable()
export class PersistenceService implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger(PersistenceService.name);
  readonly enabled = (process.env.PERSISTENCE ?? 'memory').toLowerCase() === 'prisma';

  private readonly prisma = this.enabled ? new PrismaClient() : null;
  private timer?: NodeJS.Timeout;
  private queue: Promise<void> = Promise.resolve();

  constructor(private readonly store: StoreService) {}

  async onApplicationBootstrap(): Promise<void> {
    if (!this.enabled) {
      this.logger.log('PERSISTENCE=memory — data resets on restart');
      return;
    }
    await this.load();
    this.logger.log(
      `Persistence: prisma — loaded ${this.store.users.size} users, ` +
        `${this.store.businesses.size} businesses, ${this.store.jobs.size} jobs`,
    );
  }

  async onModuleDestroy(): Promise<void> {
    if (!this.enabled) return;
    if (this.timer) clearTimeout(this.timer);
    try {
      await this.queue;
      await this.flush();
    } catch (error) {
      this.logger.error(`Final flush failed: ${(error as Error).message}`);
    }
    await this.prisma?.$disconnect();
  }

  /** Coalesces the writes of a single request into one transaction. */
  scheduleFlush(): void {
    if (!this.enabled || this.timer) return;
    this.timer = setTimeout(() => {
      this.timer = undefined;
      void this.flushNow();
    }, 50);
  }

  /** Writes the current Maps to PostgreSQL, serialised with other flushes. */
  flushNow(): Promise<void> {
    if (!this.enabled) return Promise.resolve();
    const startedAt = Date.now();
    this.queue = this.queue
      .then(() => this.flush())
      .then(() => {
        this.logger.log(`Persisted to PostgreSQL in ${Date.now() - startedAt} ms`);
      })
      .catch((error: Error) => {
        this.logger.error(`Persist failed: ${error.message}`);
      });
    return this.queue;
  }

  // ── load ──────────────────────────────────────────────────────────────────

  private async load(): Promise<void> {
    const prisma = this.prisma;
    if (!prisma) return;

    const [
      plans,
      users,
      businesses,
      memberships,
      subscriptions,
      profiles,
      jobs,
      products,
      documents,
      applications,
      notifications,
      audits,
      sessions,
      refreshTokens,
      otps,
      activationTokens,
    ] = await Promise.all([
      prisma.plan.findMany(),
      prisma.user.findMany(),
      prisma.business.findMany(),
      prisma.membership.findMany(),
      prisma.subscription.findMany(),
      prisma.freelancerProfile.findMany(),
      prisma.jobPost.findMany(),
      prisma.product.findMany(),
      prisma.storedDocument.findMany(),
      prisma.jobApplication.findMany(),
      prisma.notification.findMany(),
      prisma.auditEntry.findMany({ orderBy: { occurredAt: 'asc' } }),
      prisma.session.findMany(),
      prisma.refreshToken.findMany(),
      prisma.otp.findMany(),
      prisma.activationToken.findMany(),
    ]);

    const s = this.store;
    s.users.clear();
    s.usersByPhone.clear();
    s.usersByEmail.clear();
    s.businesses.clear();
    s.memberships.length = 0;
    s.plans.clear();
    s.subscriptions.clear();
    s.jobs.clear();
    s.products.clear();
    s.freelancerProfiles.clear();
    s.documents.clear();
    s.applications.clear();
    s.sessions.clear();
    s.refreshTokens.clear();
    s.otps.clear();
    s.activationTokens.clear();
    s.audits.length = 0;
    s.notifications.clear();

    for (const plan of plans) {
      s.plans.set(plan.id, {
        id: plan.id,
        code: plan.code as never,
        audience: plan.audience as never,
        nameAr: plan.nameAr,
        nameEn: plan.nameEn,
        priceMinor: plan.priceMinor,
        currency: plan.currency as never,
        durationDays: plan.durationDays,
        features: plan.features as Record<string, number | boolean>,
      });
    }

    for (const user of users) {
      const phone = user.phone ?? '';
      s.users.set(user.id, {
        id: user.id,
        accountType: user.accountType as never,
        status: user.status as never,
        fullName: user.fullName,
        phone,
        email: user.email ?? undefined,
        googleSub: user.googleSub ?? undefined,
        emailVerified: user.emailVerified,
        passwordHash: user.passwordHash,
        mustChangePassword: user.mustChangePassword,
        locale: user.locale as never,
        pep: user.pep,
        avatarUrl: user.avatarUrl ?? undefined,
        createdAt: user.createdAt,
      });
      if (phone) s.usersByPhone.set(phone, user.id);
      if (user.email) s.usersByEmail.set(user.email, user.id);
    }

    for (const business of businesses) {
      s.businesses.set(business.id, {
        id: business.id,
        kind: business.kind as never,
        tradeName: business.tradeName,
        legalName: business.legalName,
        logoUrl: business.logoUrl ?? undefined,
        description: business.description ?? undefined,
        cityId: business.cityId,
        verificationStatus: business.verificationStatus as never,
        ownerUserId: business.ownerUserId,
        phone: business.phone,
        whatsapp: business.whatsapp ?? undefined,
        address: business.address ?? undefined,
        businessHours: business.businessHours ?? undefined,
        categories: business.categories,
        profileViews: business.profileViews,
      });
    }

    for (const membership of memberships) {
      s.memberships.push({
        userId: membership.userId,
        businessId: membership.businessId,
        memberRole: membership.memberRole as never,
      });
    }

    for (const subscription of subscriptions) {
      s.subscriptions.set(subscription.id, {
        id: subscription.id,
        businessId: subscription.businessId,
        planId: subscription.planId,
        status: subscription.status as never,
        startsAt: subscription.startsAt,
        expiresAt: subscription.expiresAt,
      });
    }

    for (const profile of profiles) {
      s.freelancerProfiles.set(profile.userId, {
        userId: profile.userId,
        headline: profile.headline,
        dateOfBirth: profile.dateOfBirth,
        governorateId: profile.governorateId,
        addressLine: profile.addressLine,
        educationLevel: profile.educationLevel,
        bio: profile.bio,
        cityId: profile.cityId,
        skills: profile.skills,
        experienceYears: profile.experienceYears,
        expectedSalaryMinor: profile.expectedSalaryMinor,
        availability: profile.availability as never,
        employmentTypes: profile.employmentTypes as never,
        updatedAt: profile.updatedAt,
      });
    }

    for (const job of jobs) {
      s.jobs.set(job.id, {
        id: job.id,
        restaurantId: job.restaurantId,
        title: job.title,
        categoryId: job.categoryId,
        description: job.description,
        requirements: job.requirements,
        responsibilities: job.responsibilities ?? undefined,
        workType: job.workType as never,
        shiftDetails: job.shiftDetails ?? undefined,
        workingHours: job.workingHours ?? undefined,
        minExperienceYears: job.minExperienceYears,
        minAge: job.minAge,
        maxAge: job.maxAge,
        salaryType: job.salaryType as never,
        salaryMinMinor: job.salaryMinMinor,
        salaryMaxMinor: job.salaryMaxMinor,
        salaryPeriod: job.salaryPeriod as never,
        vacancies: job.vacancies,
        contactNumber: job.contactNumber,
        skills: job.skills,
        workLocation: job.workLocation,
        governorateId: job.governorateId,
        cityId: job.cityId,
        requiredDocuments: job.requiredDocuments,
        status: job.status as never,
        viewsCount: job.viewsCount,
        createdAt: job.createdAt,
        updatedAt: job.updatedAt,
        publishedAt: job.publishedAt,
        closedAt: job.closedAt,
        archivedAt: job.archivedAt,
        applicationDeadline: job.applicationDeadline,
      });
    }

    for (const product of products) {
      s.products.set(product.id, {
        id: product.id,
        supplierId: product.supplierId,
        name: product.name,
        description: product.description ?? undefined,
        categoryId: product.categoryId,
        priceMinor: product.priceMinor,
        contactForPrice: product.contactForPrice,
        priceUnit: product.priceUnit,
        minOrderQuantity: product.minOrderQuantity,
        availability: (product.availability ?? undefined) as never,
        status: product.status as never,
        updatedAt: product.updatedAt,
        imageUrl: product.imageUrl ?? undefined,
        imageDocumentId: product.imageDocumentId ?? undefined,
        viewsCount: product.viewsCount,
        transactionType: (product.transactionType ?? undefined) as never,
        condition: (product.condition ?? undefined) as never,
        brand: product.brand ?? undefined,
        model: product.model ?? undefined,
      });
    }

    for (const document of documents) {
      s.documents.set(document.id, {
        id: document.id,
        ownerUserId: document.ownerUserId,
        kind: document.kind as never,
        filename: document.filename,
        mimeType: document.mimeType,
        sizeBytes: document.sizeBytes,
        content: Buffer.from(document.content),
        uploadedAt: document.uploadedAt,
      });
    }

    for (const application of applications) {
      s.applications.set(application.id, {
        id: application.id,
        jobId: application.jobId,
        restaurantId: application.restaurantId,
        freelancerId: application.freelancerId,
        status: application.status as never,
        coverNote: application.coverNote,
        cvDocumentId: application.cvDocumentId,
        snapshot: application.snapshot as never,
        decisionReason: application.decisionReason ?? undefined,
        decidedAt: application.decidedAt ?? undefined,
        createdAt: application.createdAt,
        updatedAt: application.updatedAt,
        history: application.history as never,
      });
    }

    for (const notification of notifications) {
      s.notifications.set(notification.id, {
        userId: notification.userId,
        titleAr: notification.titleAr,
        routeKey: notification.routeKey,
        readAt: notification.readAt ?? undefined,
      });
    }

    for (const entry of audits) {
      s.audits.push({
        actorId: entry.actorId ?? undefined,
        actorType: entry.actorType,
        action: entry.action,
        subjectType: entry.subjectType,
        subjectId: entry.subjectId,
        metadata: (entry.metadata ?? undefined) as never,
        occurredAt: entry.occurredAt,
      });
    }

    for (const session of sessions) {
      s.sessions.set(session.id, {
        id: session.id,
        userId: session.userId,
        createdAt: session.createdAt,
        lastSeenAt: session.lastSeenAt,
        revokedAt: session.revokedAt ?? undefined,
      });
    }

    for (const token of refreshTokens) {
      s.refreshTokens.set(token.hash, {
        hash: token.hash,
        userId: token.userId,
        sessionId: token.sessionId,
        familyId: token.familyId,
        expiresAt: token.expiresAt,
        usedAt: token.usedAt ?? undefined,
      });
    }

    for (const otp of otps) {
      s.otps.set(otp.id, {
        id: otp.id,
        userId: otp.userId,
        phone: otp.phone,
        purpose: otp.purpose as never,
        code: otp.code,
        expiresAt: otp.expiresAt,
        attempts: otp.attempts,
        consumedAt: otp.consumedAt ?? undefined,
      });
    }

    for (const token of activationTokens) {
      s.activationTokens.set(token.hash, {
        hash: token.hash,
        userId: token.userId,
        expiresAt: token.expiresAt,
        consumedAt: token.consumedAt ?? undefined,
      });
    }
  }

  // ── flush ─────────────────────────────────────────────────────────────────

  private async flush(): Promise<void> {
    const prisma = this.prisma;
    if (!prisma) return;
    const s = this.store;

    const users = [...s.users.values()];
    const businesses = [...s.businesses.values()];
    const plans = [...s.plans.values()];
    const subscriptions = [...s.subscriptions.values()];
    const profiles = [...s.freelancerProfiles.values()];
    const jobs = [...s.jobs.values()];
    const products = [...s.products.values()];
    const documents = [...s.documents.values()];
    const applications = [...s.applications.values()];
    const notifications = [...s.notifications.entries()].map(([id, value]) => ({ id, ...value }));
    // Snapshot every collection up front: a request that arrives while this
    // transaction is running must not half-enter the write (that used to
    // violate the memberships→users foreign key).
    const memberships = [...s.memberships];
    const audits = [...s.audits];
    const sessions = [...s.sessions.values()];
    const refreshTokens = [...s.refreshTokens.values()];
    const otps = [...s.otps.values()];
    const activationTokens = [...s.activationTokens.values()];

    await prisma.$transaction(
      async (tx) => {
        // Children first when deleting, parents first when writing.
        await tx.notification.deleteMany({ where: { id: { notIn: notifications.map((n) => n.id) } } });
        await tx.jobApplication.deleteMany({ where: { id: { notIn: applications.map((a) => a.id) } } });
        await tx.jobPost.deleteMany({ where: { id: { notIn: jobs.map((j) => j.id) } } });
        await tx.product.deleteMany({ where: { id: { notIn: products.map((p) => p.id) } } });
        await tx.storedDocument.deleteMany({ where: { id: { notIn: documents.map((d) => d.id) } } });
        await tx.freelancerProfile.deleteMany({ where: { userId: { notIn: profiles.map((p) => p.userId) } } });
        await tx.subscription.deleteMany({ where: { id: { notIn: subscriptions.map((x) => x.id) } } });
        await tx.membership.deleteMany({
          where: {
            NOT: memberships.map((m) => ({ userId: m.userId, businessId: m.businessId })),
          },
        });
        await tx.business.deleteMany({ where: { id: { notIn: businesses.map((b) => b.id) } } });
        await tx.activationToken.deleteMany({
          where: { hash: { notIn: activationTokens.map((t) => t.hash) } },
        });
        await tx.otp.deleteMany({ where: { id: { notIn: otps.map((o) => o.id) } } });
        await tx.refreshToken.deleteMany({
          where: { hash: { notIn: refreshTokens.map((t) => t.hash) } },
        });
        await tx.session.deleteMany({ where: { id: { notIn: sessions.map((x) => x.id) } } });
        await tx.user.deleteMany({ where: { id: { notIn: users.map((u) => u.id) } } });
        await tx.plan.deleteMany({ where: { id: { notIn: plans.map((p) => p.id) } } });

        for (const plan of plans) {
          const data = {
            code: plan.code as never,
            audience: plan.audience as never,
            nameAr: plan.nameAr,
            nameEn: plan.nameEn,
            priceMinor: plan.priceMinor,
            currency: plan.currency,
            durationDays: plan.durationDays,
            features: plan.features as never,
          };
          await tx.plan.upsert({ where: { id: plan.id }, create: { id: plan.id, ...data }, update: data });
        }

        for (const user of users) {
          const data = {
            accountType: user.accountType as never,
            status: user.status as never,
            fullName: user.fullName,
            phone: user.phone || null,
            email: user.email ?? null,
            googleSub: user.googleSub ?? null,
            emailVerified: user.emailVerified ?? false,
            passwordHash: user.passwordHash,
            mustChangePassword: user.mustChangePassword,
            locale: user.locale as never,
            pep: user.pep,
            avatarUrl: user.avatarUrl ?? null,
          };
          await tx.user.upsert({ where: { id: user.id }, create: { id: user.id, ...data }, update: data });
        }

        for (const business of businesses) {
          const data = {
            kind: business.kind as never,
            tradeName: business.tradeName,
            legalName: business.legalName,
            logoUrl: business.logoUrl ?? null,
            description: business.description ?? null,
            cityId: business.cityId,
            verificationStatus: business.verificationStatus as never,
            ownerUserId: business.ownerUserId,
            phone: business.phone,
            whatsapp: business.whatsapp ?? null,
            address: business.address ?? null,
            businessHours: business.businessHours ?? null,
            categories: business.categories ?? [],
            profileViews: business.profileViews ?? 0,
          };
          await tx.business.upsert({
            where: { id: business.id },
            create: { id: business.id, ...data },
            update: data,
          });
        }

        for (const membership of memberships) {
          await tx.membership.upsert({
            where: {
              userId_businessId: { userId: membership.userId, businessId: membership.businessId },
            },
            create: {
              userId: membership.userId,
              businessId: membership.businessId,
              memberRole: membership.memberRole as never,
            },
            update: { memberRole: membership.memberRole as never },
          });
        }

        for (const subscription of subscriptions) {
          const data = {
            businessId: subscription.businessId,
            planId: subscription.planId,
            status: subscription.status as never,
            startsAt: subscription.startsAt,
            expiresAt: subscription.expiresAt,
          };
          await tx.subscription.upsert({
            where: { id: subscription.id },
            create: { id: subscription.id, ...data },
            update: data,
          });
        }

        for (const profile of profiles) {
          const data = {
            headline: profile.headline,
            dateOfBirth: profile.dateOfBirth ?? null,
            governorateId: profile.governorateId ?? null,
            addressLine: profile.addressLine ?? null,
            educationLevel: profile.educationLevel ?? null,
            bio: profile.bio,
            cityId: profile.cityId,
            skills: profile.skills,
            experienceYears: profile.experienceYears,
            expectedSalaryMinor: profile.expectedSalaryMinor ?? null,
            availability: profile.availability as never,
            employmentTypes: profile.employmentTypes as never,
          };
          await tx.freelancerProfile.upsert({
            where: { userId: profile.userId },
            create: { userId: profile.userId, ...data },
            update: data,
          });
        }

        for (const job of jobs) {
          const data = {
            restaurantId: job.restaurantId,
            title: job.title,
            categoryId: job.categoryId ?? null,
            description: job.description,
            requirements: job.requirements,
            responsibilities: job.responsibilities ?? null,
            workType: job.workType as never,
            shiftDetails: job.shiftDetails ?? null,
            workingHours: job.workingHours ?? null,
            minExperienceYears: job.minExperienceYears ?? null,
            minAge: job.minAge ?? null,
            maxAge: job.maxAge ?? null,
            salaryType: job.salaryType as never,
            salaryMinMinor: job.salaryMinMinor,
            salaryMaxMinor: job.salaryMaxMinor,
            salaryPeriod: job.salaryPeriod as never,
            vacancies: job.vacancies,
            contactNumber: job.contactNumber ?? null,
            skills: job.skills,
            workLocation: job.workLocation,
            governorateId: job.governorateId,
            cityId: job.cityId,
            requiredDocuments: job.requiredDocuments,
            status: job.status as never,
            viewsCount: job.viewsCount,
            publishedAt: job.publishedAt,
            closedAt: job.closedAt,
            archivedAt: job.archivedAt,
            applicationDeadline: job.applicationDeadline,
          };
          await tx.jobPost.upsert({ where: { id: job.id }, create: { id: job.id, ...data }, update: data });
        }

        for (const product of products) {
          const data = {
            supplierId: product.supplierId,
            name: product.name,
            description: product.description ?? null,
            categoryId: product.categoryId,
            priceMinor: product.priceMinor,
            contactForPrice: product.contactForPrice,
            priceUnit: product.priceUnit,
            minOrderQuantity: product.minOrderQuantity,
            availability: (product.availability ?? null) as never,
            status: product.status as never,
            imageUrl: product.imageUrl ?? null,
            imageDocumentId: product.imageDocumentId ?? null,
            viewsCount: product.viewsCount ?? 0,
            transactionType: (product.transactionType ?? null) as never,
            condition: (product.condition ?? null) as never,
            brand: product.brand ?? null,
            model: product.model ?? null,
          };
          await tx.product.upsert({
            where: { id: product.id },
            create: { id: product.id, ...data },
            update: data,
          });
        }

        for (const document of documents) {
          const data = {
            ownerUserId: document.ownerUserId,
            kind: document.kind as never,
            filename: document.filename,
            mimeType: document.mimeType,
            sizeBytes: document.sizeBytes,
            content: Buffer.from(document.content) as unknown as Uint8Array<ArrayBuffer>,
          };
          await tx.storedDocument.upsert({
            where: { id: document.id },
            create: { id: document.id, ...data },
            update: data,
          });
        }

        for (const application of applications) {
          const data = {
            jobId: application.jobId,
            restaurantId: application.restaurantId,
            freelancerId: application.freelancerId,
            status: application.status as never,
            coverNote: application.coverNote,
            cvDocumentId: application.cvDocumentId,
            snapshot: application.snapshot as never,
            decisionReason: application.decisionReason ?? null,
            decidedAt: application.decidedAt ?? null,
            history: application.history as never,
          };
          await tx.jobApplication.upsert({
            where: { id: application.id },
            create: { id: application.id, ...data },
            update: data,
          });
        }

        for (const notification of notifications) {
          const data = {
            userId: notification.userId,
            titleAr: notification.titleAr,
            routeKey: notification.routeKey,
            readAt: notification.readAt ?? null,
          };
          await tx.notification.upsert({
            where: { id: notification.id },
            create: { id: notification.id, ...data },
            update: data,
          });
        }

        for (const session of sessions) {
          const data = {
            userId: session.userId,
            lastSeenAt: session.lastSeenAt,
            revokedAt: session.revokedAt ?? null,
          };
          await tx.session.upsert({
            where: { id: session.id },
            create: { id: session.id, createdAt: session.createdAt, ...data },
            update: data,
          });
        }

        for (const token of refreshTokens) {
          const data = {
            userId: token.userId,
            sessionId: token.sessionId,
            familyId: token.familyId,
            expiresAt: token.expiresAt,
            usedAt: token.usedAt ?? null,
          };
          await tx.refreshToken.upsert({
            where: { hash: token.hash },
            create: { hash: token.hash, ...data },
            update: data,
          });
        }

        for (const otp of otps) {
          const data = {
            userId: otp.userId,
            phone: otp.phone,
            purpose: otp.purpose as never,
            code: otp.code,
            expiresAt: otp.expiresAt,
            attempts: otp.attempts,
            consumedAt: otp.consumedAt ?? null,
          };
          await tx.otp.upsert({ where: { id: otp.id }, create: { id: otp.id, ...data }, update: data });
        }

        for (const token of activationTokens) {
          const data = {
            userId: token.userId,
            expiresAt: token.expiresAt,
            consumedAt: token.consumedAt ?? null,
          };
          await tx.activationToken.upsert({
            where: { hash: token.hash },
            create: { hash: token.hash, ...data },
            update: data,
          });
        }

        // Audit log is append-only: insert the rows we have not stored yet.
        const stored = await tx.auditEntry.count();
        for (const entry of audits.slice(stored)) {
          await tx.auditEntry.create({
            data: {
              id: this.store.newId('aud'),
              actorId: entry.actorId ?? null,
              actorType: entry.actorType,
              action: entry.action,
              subjectType: entry.subjectType,
              subjectId: entry.subjectId,
              metadata: (entry.metadata ?? null) as never,
              occurredAt: entry.occurredAt,
            },
          });
        }
      },
      { timeout: 30_000 },
    );
  }
}
