import { z } from 'zod';

const moneyMinor = z.number().int().min(0).max(100_000_000);

const jobFields = {
  title: z.string().trim().min(3).max(120),
  description: z.string().trim().min(20).max(5_000),
  requirements: z.string().trim().min(10).max(2_000),
  responsibilities: z.string().trim().max(2_000).optional(),
  workType: z.enum(['FULL_TIME', 'PART_TIME', 'SHIFT_BASED']),
  shiftDetails: z.string().trim().max(200).optional(),
  workingHours: z.string().trim().max(200).optional(),
  minExperienceYears: z.number().min(0).max(50).optional(),
  minAge: z.number().int().min(16).max(70).optional(),
  maxAge: z.number().int().min(16).max(70).optional(),
  salaryType: z.enum(['FIXED', 'NEGOTIABLE', 'BASED_ON_EXPERIENCE']).default('FIXED'),
  salaryMinMinor: moneyMinor.optional(),
  salaryMaxMinor: moneyMinor.optional(),
  salaryPeriod: z.enum(['MONTHLY', 'DAILY', 'HOURLY']).default('MONTHLY'),
  vacancies: z.number().int().min(1).max(999),
  contactNumber: z.string().trim().max(20).optional(),
  skills: z.array(z.string().trim().min(1).max(60)).max(20).default([]),
  workLocation: z.string().trim().min(3).max(200),
  governorateId: z.string().trim().min(1).max(40),
  cityId: z.string().trim().min(1).max(40),
  categoryId: z.string().trim().min(1).max(40).optional(),
  requiredDocuments: z.array(z.string().trim().max(60)).max(10).default([]),
  applicationDeadlineDays: z.number().int().min(1).max(90).optional(),
};

/**
 * Mirrors the CHECK constraints in docs/07 so an inconsistent job is a 422 with a
 * readable Arabic message instead of a database error.
 */
function checkJobValues(value: {
  salaryType?: string;
  salaryMinMinor?: number;
  salaryMaxMinor?: number;
  minAge?: number;
  maxAge?: number;
}): boolean {
  if (value.salaryType === 'FIXED') {
    if (value.salaryMinMinor === undefined) return false;
  } else if (value.salaryMinMinor !== undefined || value.salaryMaxMinor !== undefined) {
    return false;
  }
  if (
    value.salaryMinMinor !== undefined &&
    value.salaryMaxMinor !== undefined &&
    value.salaryMaxMinor < value.salaryMinMinor
  ) {
    return false;
  }
  if (value.minAge !== undefined && value.maxAge !== undefined && value.maxAge < value.minAge) return false;
  return true;
}

const consistencyMessage =
  'راجع بيانات الراتب والأعمار: الراتب الثابت يحتاج حدًا أدنى، والحد الأقصى لا يقل عن الأدنى.';

export const createJobSchema = z
  .object({
    ...jobFields,
    status: z.enum(['DRAFT', 'PUBLISHED']).default('DRAFT'),
  })
  .refine(checkJobValues, consistencyMessage);

export const updateJobSchema = z
  .object({
    title: jobFields.title.optional(),
    description: jobFields.description.optional(),
    requirements: jobFields.requirements.optional(),
    responsibilities: jobFields.responsibilities,
    workType: jobFields.workType.optional(),
    shiftDetails: jobFields.shiftDetails,
    workingHours: jobFields.workingHours,
    minExperienceYears: jobFields.minExperienceYears,
    minAge: jobFields.minAge,
    maxAge: jobFields.maxAge,
    salaryType: z.enum(['FIXED', 'NEGOTIABLE', 'BASED_ON_EXPERIENCE']).optional(),
    salaryMinMinor: jobFields.salaryMinMinor,
    salaryMaxMinor: jobFields.salaryMaxMinor,
    salaryPeriod: z.enum(['MONTHLY', 'DAILY', 'HOURLY']).optional(),
    vacancies: jobFields.vacancies.optional(),
    contactNumber: jobFields.contactNumber,
    skills: z.array(z.string().trim().min(1).max(60)).max(20).optional(),
    workLocation: jobFields.workLocation.optional(),
    governorateId: jobFields.governorateId.optional(),
    cityId: jobFields.cityId.optional(),
    categoryId: jobFields.categoryId,
    requiredDocuments: z.array(z.string().trim().max(60)).max(10).optional(),
    applicationDeadlineDays: jobFields.applicationDeadlineDays,
  })
  .strict()
  .refine((value) => Object.keys(value).length > 0, 'لا يوجد بيانات للتعديل.');

export type CreateJobInput = z.infer<typeof createJobSchema>;
export type UpdateJobInput = z.infer<typeof updateJobSchema>;

export const jobListQuerySchema = z.object({
  status: z.enum(['DRAFT', 'PUBLISHED', 'CLOSED', 'EXPIRED', 'ARCHIVED', 'ALL']).optional(),
  q: z.string().trim().max(80).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
});

export type JobListQueryInput = z.infer<typeof jobListQuerySchema>;

export const applicantListQuerySchema = z.object({
  status: z.enum(['NEW', 'UNDER_REVIEW', 'CONTACTED', 'ACCEPTED', 'REJECTED', 'WITHDRAWN']).optional(),
  q: z.string().trim().max(80).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
});

export type ApplicantListQuery = z.infer<typeof applicantListQuerySchema>;

/** The restaurant may only move an application forward along the approved path. */
export const updateApplicantStatusSchema = z.object({
  status: z.enum(['UNDER_REVIEW', 'CONTACTED', 'ACCEPTED', 'REJECTED']),
  reason: z.string().trim().max(500).optional(),
});

export type UpdateApplicantStatusInput = z.infer<typeof updateApplicantStatusSchema>;
