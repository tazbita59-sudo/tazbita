import { z } from 'zod';

const employmentType = z.enum(['FULL_TIME', 'PART_TIME', 'SHIFT']);

export const updateFreelancerProfileSchema = z
  .object({
    headline: z.string().trim().max(80).optional(),
    bio: z.string().trim().max(1000).optional(),
    cityId: z.string().trim().optional(),
    skills: z.array(z.string().trim().min(1).max(40)).max(20).optional(),
    experienceYears: z.number().int().min(0).max(60).optional(),
    expectedSalaryMinor: z.number().int().min(0).max(100_000_000).nullable().optional(),
    availability: z.enum(['IMMEDIATE', 'TWO_WEEKS', 'ONE_MONTH']).optional(),
    employmentTypes: z.array(employmentType).max(3).optional(),
  })
  .strict();

/** 5 MB decoded ceiling — the same limit the client checks before uploading. */
export const MAX_CV_BYTES = 5 * 1024 * 1024;

const ALLOWED_CV_MIME = [
  'application/pdf',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
];

export const uploadDocumentSchema = z
  .object({
    kind: z.enum(['CV', 'CERTIFICATE', 'TRAINING']).default('CV'),
    filename: z.string().trim().min(1).max(160),
    mimeType: z.string().trim().refine((value) => ALLOWED_CV_MIME.includes(value), {
      message: 'Only PDF or Word documents are accepted.',
    }),
    contentBase64: z.string().min(1),
  })
  .strict();

export const applySchema = z
  .object({
    coverNote: z.string().trim().max(1000).optional(),
    cvDocumentId: z.string().trim().optional(),
  })
  .strict();

export const applicantQuerySchema = z
  .object({
    jobId: z.string().trim().optional(),
    status: z
      .enum(['SUBMITTED', 'UNDER_REVIEW', 'SHORTLISTED', 'INTERVIEW_SCHEDULED', 'ACCEPTED', 'REJECTED', 'WITHDRAWN'])
      .optional(),
  })
  .strict();

export type UpdateFreelancerProfileInput = z.infer<typeof updateFreelancerProfileSchema>;
export type UploadDocumentInput = z.infer<typeof uploadDocumentSchema>;
export type ApplyInput = z.infer<typeof applySchema>;
export type ApplicantQuery = z.infer<typeof applicantQuerySchema>;
