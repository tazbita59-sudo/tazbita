import { z } from 'zod';

// Egyptian mobile: 01[0125]xxxxxxxx, also accepting +20 / 0020 prefixes.
const egyptianPhone = z
  .string()
  .trim()
  .refine((value) => {
    const digits = value.replace(/[^\d+]/g, '');
    const local = digits.startsWith('+20')
      ? `0${digits.slice(3)}`
      : digits.startsWith('0020')
        ? `0${digits.slice(4)}`
        : digits;
    return /^01[0125]\d{8}$/.test(local);
  }, 'Enter a valid Egyptian mobile number.');

const password = z
  .string()
  .min(8, 'At least 8 characters.')
  .max(128)
  .regex(/[A-Za-z]/, 'Must contain a letter.')
  .regex(/\d/, 'Must contain a number.');

export const registerSchema = z.object({
  fullName: z.string().trim().min(2).max(120),
  phone: egyptianPhone,
  email: z.string().trim().email().optional(),
  password,
  confirmPassword: z.string().optional(),
  cityId: z.string().trim().min(1),
  acceptedTerms: z.literal(true),
});

/**
 * `idToken` comes from Google Identity in the app; the server verifies its
 * signature, audience and expiry before trusting the email inside it.
 */
export const googleSignInSchema = z.object({
  idToken: z.string().trim().min(100, 'Missing Google credential.'),
  accountTypeHint: z.enum(['FREELANCER', 'RESTAURANT', 'SUPPLIER']).optional(),
});

export const loginSchema = z.object({
  identifier: z.string().trim().min(3),
  password: z.string().min(1),
  // ADMIN is accepted so the standalone admin app gets a real 403 mismatch
  // instead of a 422 validation error when a partner account tries to sign in.
  accountTypeHint: z.enum(['FREELANCER', 'RESTAURANT', 'SUPPLIER', 'ADMIN']).optional(),
  device: z
    .object({
      deviceKey: z.string().min(8),
      platform: z.enum(['android', 'ios']),
      model: z.string().optional(),
      appVersion: z.string().optional(),
      fcmToken: z.string().optional(),
    })
    .optional(),
});

export const resendOtpSchema = z.object({ verificationId: z.string().min(3) });

export const verifyOtpSchema = z.object({
  verificationId: z.string().min(3),
  code: z.string().regex(/^\d{6}$/, 'Enter the 6-digit code.'),
});

export const refreshSchema = z.object({ refreshToken: z.string().min(20) });

export const activationVerifySchema = z.object({ token: z.string().min(20) });

export const setPasswordSchema = z.object({
  activationSessionId: z.string().min(20),
  password,
});

export const forgotPasswordSchema = z.object({ identifier: z.string().trim().min(3) });

export const changePasswordSchema = z.object({
  currentPassword: z.string().min(1),
  newPassword: password,
});

export const updateMeSchema = z
  .object({
    fullName: z.string().trim().min(2).max(120).optional(),
    phone: egyptianPhone.optional(),
    locale: z.enum(['ar', 'en']).optional(),
  })
  .strict(); // unknown fields (e.g. accountType) are a 422, not a silent ignore

/**
 * Creates a business AND its owner login in one step with a password the admin
 * can hand over. Unlike `createAccountSchema` there is no SMS activation round
 * trip, so the credentials are usable immediately.
 */
export const provisionAccountSchema = z.object({
  accountType: z.enum(['RESTAURANT', 'SUPPLIER']),
  /** CAFE is stored as a RESTAURANT business tagged as a café. */
  businessCategory: z.enum(['RESTAURANT', 'CAFE', 'SUPPLIER']),
  tradeName: z.string().trim().min(2).max(120),
  legalName: z.string().trim().min(2).max(160).optional(),
  cityId: z.string().trim().min(1),
  address: z.string().trim().max(200).optional(),
  businessPhone: z.string().trim().max(20).optional(),
  owner: z.object({
    fullName: z.string().trim().min(2).max(120),
    phone: egyptianPhone,
    email: z.string().trim().email(),
    password,
  }),
});

export const createAccountSchema = z.object({
  accountType: z.enum(['RESTAURANT', 'SUPPLIER']),
  businessId: z.string().min(3),
  memberRole: z.enum(['OWNER', 'MANAGER', 'RECRUITER', 'EDITOR', 'VIEWER']),
  fullName: z.string().trim().min(2).max(120),
  phone: egyptianPhone,
  email: z.string().trim().email().optional(),
  activationMode: z.enum(['SMS_LINK', 'SMS_CODE']).default('SMS_LINK'),
});
