/**
 * Seeds PostgreSQL with exactly the fixtures the in-memory dev adapter builds,
 * so the database starts with the same baseline (plans, 8 accounts, businesses,
 * jobs, products, one freelancer profile).
 *
 * Run from apps/api:  npx ts-node prisma/seed-from-store.ts
 */
import { NestFactory } from '@nestjs/core';
import { PrismaClient } from '@prisma/client';
import { AppModule } from '../src/app.module';
import { StoreService } from '../src/store/store.service';

async function main(): Promise<void> {
  const app = await NestFactory.createApplicationContext(AppModule, { logger: false });
  const store = app.get(StoreService);
  const prisma = new PrismaClient();

  try {
    // Reverse dependency order so foreign keys never block the wipe.
    await prisma.notification.deleteMany();
    await prisma.jobApplication.deleteMany();
    await prisma.jobPost.deleteMany();
    await prisma.product.deleteMany();
    await prisma.storedDocument.deleteMany();
    await prisma.freelancerProfile.deleteMany();
    await prisma.subscription.deleteMany();
    await prisma.membership.deleteMany();
    await prisma.business.deleteMany();
    await prisma.activationToken.deleteMany();
    await prisma.otp.deleteMany();
    await prisma.refreshToken.deleteMany();
    await prisma.session.deleteMany();
    await prisma.user.deleteMany();
    await prisma.plan.deleteMany();

    for (const plan of store.plans.values()) {
      await prisma.plan.create({
        data: {
          id: plan.id,
          code: plan.code,
          audience: plan.audience,
          nameAr: plan.nameAr,
          nameEn: plan.nameEn,
          priceMinor: plan.priceMinor,
          currency: plan.currency,
          durationDays: plan.durationDays,
          features: plan.features as object,
        },
      });
    }
    console.log(`plans: ${store.plans.size}`);

    for (const user of store.users.values()) {
      await prisma.user.create({
        data: {
          id: user.id,
          accountType: user.accountType,
          status: user.status,
          fullName: user.fullName,
          // Empty phone = Google-only account; store NULL so uniqueness holds.
          phone: user.phone || null,
          email: user.email ?? null,
          googleSub: user.googleSub ?? null,
          emailVerified: user.emailVerified ?? false,
          passwordHash: user.passwordHash,
          mustChangePassword: user.mustChangePassword,
          locale: user.locale,
          pep: user.pep,
          avatarUrl: user.avatarUrl ?? null,
          createdAt: user.createdAt,
        },
      });
    }
    console.log(`users: ${store.users.size}`);

    for (const business of store.businesses.values()) {
      await prisma.business.create({
        data: {
          id: business.id,
          kind: business.kind,
          tradeName: business.tradeName,
          legalName: business.legalName,
          logoUrl: business.logoUrl ?? null,
          description: business.description ?? null,
          cityId: business.cityId,
          verificationStatus: business.verificationStatus,
          ownerUserId: business.ownerUserId,
          phone: business.phone,
          whatsapp: business.whatsapp ?? null,
          address: business.address ?? null,
          businessHours: business.businessHours ?? null,
          categories: business.categories ?? [],
          profileViews: business.profileViews ?? 0,
        },
      });
    }
    console.log(`businesses: ${store.businesses.size}`);

    for (const membership of store.memberships) {
      await prisma.membership.create({
        data: {
          userId: membership.userId,
          businessId: membership.businessId,
          memberRole: membership.memberRole,
        },
      });
    }
    console.log(`memberships: ${store.memberships.length}`);

    for (const subscription of store.subscriptions.values()) {
      await prisma.subscription.create({
        data: {
          id: subscription.id,
          businessId: subscription.businessId,
          planId: subscription.planId,
          status: subscription.status,
          startsAt: subscription.startsAt,
          expiresAt: subscription.expiresAt,
        },
      });
    }
    console.log(`subscriptions: ${store.subscriptions.size}`);

    for (const profile of store.freelancerProfiles.values()) {
      await prisma.freelancerProfile.create({
        data: {
          userId: profile.userId,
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
          availability: profile.availability,
          employmentTypes: profile.employmentTypes,
        },
      });
    }
    console.log(`freelancer profiles: ${store.freelancerProfiles.size}`);

    for (const job of store.jobs.values()) {
      await prisma.jobPost.create({
        data: {
          id: job.id,
          restaurantId: job.restaurantId,
          title: job.title,
          categoryId: job.categoryId ?? null,
          description: job.description,
          requirements: job.requirements,
          responsibilities: job.responsibilities ?? null,
          workType: job.workType,
          shiftDetails: job.shiftDetails ?? null,
          workingHours: job.workingHours ?? null,
          minExperienceYears: job.minExperienceYears ?? null,
          minAge: job.minAge ?? null,
          maxAge: job.maxAge ?? null,
          salaryType: job.salaryType,
          salaryMinMinor: job.salaryMinMinor,
          salaryMaxMinor: job.salaryMaxMinor,
          salaryPeriod: job.salaryPeriod,
          vacancies: job.vacancies,
          contactNumber: job.contactNumber ?? null,
          skills: job.skills,
          workLocation: job.workLocation,
          governorateId: job.governorateId,
          cityId: job.cityId,
          requiredDocuments: job.requiredDocuments,
          status: job.status,
          viewsCount: job.viewsCount,
          createdAt: job.createdAt,
          updatedAt: job.updatedAt,
          publishedAt: job.publishedAt,
          closedAt: job.closedAt,
          archivedAt: job.archivedAt,
          applicationDeadline: job.applicationDeadline,
        },
      });
    }
    console.log(`jobs: ${store.jobs.size}`);

    for (const product of store.products.values()) {
      await prisma.product.create({
        data: {
          id: product.id,
          supplierId: product.supplierId,
          name: product.name,
          description: product.description ?? null,
          categoryId: product.categoryId,
          priceMinor: product.priceMinor,
          contactForPrice: product.contactForPrice,
          priceUnit: product.priceUnit,
          minOrderQuantity: product.minOrderQuantity,
          availability: product.availability ?? null,
          status: product.status,
          imageUrl: product.imageUrl ?? null,
          imageDocumentId: product.imageDocumentId ?? null,
          viewsCount: product.viewsCount ?? 0,
          transactionType: product.transactionType ?? null,
          condition: product.condition ?? null,
          brand: product.brand ?? null,
          model: product.model ?? null,
        },
      });
    }
    console.log(`products: ${store.products.size}`);

    for (const document of store.documents.values()) {
      await prisma.storedDocument.create({
        data: {
          id: document.id,
          ownerUserId: document.ownerUserId,
          kind: document.kind,
          filename: document.filename,
          mimeType: document.mimeType,
          sizeBytes: document.sizeBytes,
          content: Buffer.from(document.content) as unknown as Uint8Array<ArrayBuffer>,
          uploadedAt: document.uploadedAt,
        },
      });
    }
    console.log(`documents: ${store.documents.size}`);

    for (const application of store.applications.values()) {
      await prisma.jobApplication.create({
        data: {
          id: application.id,
          jobId: application.jobId,
          restaurantId: application.restaurantId,
          freelancerId: application.freelancerId,
          status: application.status,
          coverNote: application.coverNote,
          cvDocumentId: application.cvDocumentId,
          snapshot: application.snapshot as unknown as object,
          decisionReason: application.decisionReason ?? null,
          decidedAt: application.decidedAt ?? null,
          createdAt: application.createdAt,
          updatedAt: application.updatedAt,
          history: application.history as unknown as object[],
        },
      });
    }
    console.log(`applications: ${store.applications.size}`);

    for (const [id, notification] of store.notifications) {
      await prisma.notification.create({
        data: {
          id,
          userId: notification.userId,
          titleAr: notification.titleAr,
          routeKey: notification.routeKey,
          readAt: notification.readAt ?? null,
        },
      });
    }
    console.log(`notifications: ${store.notifications.size}`);

    for (const entry of store.audits) {
      await prisma.auditEntry.create({
        data: {
          id: store.newId('aud'),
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
    console.log(`audit entries: ${store.audits.length}`);

    console.log('seed complete');
  } finally {
    await prisma.$disconnect();
    await app.close();
  }
}

void main().catch((error) => {
  console.error(error);
  process.exit(1);
});
