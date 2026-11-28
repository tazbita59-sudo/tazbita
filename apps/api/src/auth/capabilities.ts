import { AccountType, MemberRole, Plan } from '../store/store.service';

/**
 * docs/06-permissions-matrix.md §2–§4.
 * The client never owns this table: it receives the resolved list in GET /auth/session.
 */

export const FREELANCER_CAPS = [
  'jobs.browse',
  'jobs.save',
  'jobs.apply',
  'jobs.withdraw',
  'jobs.report',
  'profile.edit',
  'documents.manage',
  'support.tickets',
] as const;

type RestaurantRole = Exclude<MemberRole, 'EDITOR'>;
type SupplierRole = Exclude<MemberRole, 'RECRUITER'>;

const RESTAURANT_ROLE_CAPS: Record<RestaurantRole, string[]> = {
  OWNER: [
    'business.profile.edit',
    'business.branches.manage',
    'jobs.create',
    'jobs.publish',
    'jobs.manage',
    'applicants.view',
    'applicants.decide',
    'applicants.interview',
    'applicants.notes',
    'applicants.contact',
    'applicants.filters.advanced',
    'applicants.cv.download',
    'directory.browse',
    'analytics.restaurant.view',
    'analytics.advanced',
    'subscription.view',
    'subscription.payment.submit',
  ],
  MANAGER: [
    'business.profile.edit',
    'business.branches.manage',
    'jobs.create',
    'jobs.publish',
    'jobs.manage',
    'applicants.view',
    'applicants.decide',
    'applicants.interview',
    'applicants.notes',
    'applicants.contact',
    'applicants.filters.advanced',
    'applicants.cv.download',
    'directory.browse',
    'analytics.restaurant.view',
    'analytics.advanced',
    'subscription.view',
  ],
  RECRUITER: [
    'jobs.create',
    'jobs.publish',
    'jobs.manage',
    'applicants.view',
    'applicants.decide',
    'applicants.interview',
    'applicants.notes',
    'applicants.contact',
    'applicants.filters.advanced',
    'applicants.cv.download',
    'directory.browse',
    'analytics.restaurant.view',
    'analytics.advanced',
  ],
  VIEWER: [
    'applicants.view',
    'applicants.filters.advanced',
    'applicants.cv.download',
    'directory.browse',
    'analytics.restaurant.view',
    'analytics.advanced',
    'subscription.view',
  ],
};

const SUPPLIER_ROLE_CAPS: Record<SupplierRole, string[]> = {
  OWNER: [
    'supplier.profile.edit',
    'supplier.coverage.manage',
    'products.manage',
    'products.publish',
    'products.images.extra',
    'products.featured',
    'analytics.supplier.view',
    'analytics.advanced',
    'supplier.promotion',
    'subscription.view',
    'subscription.payment.submit',
  ],
  MANAGER: [
    'supplier.profile.edit',
    'supplier.coverage.manage',
    'products.manage',
    'products.publish',
    'products.images.extra',
    'products.featured',
    'analytics.supplier.view',
    'analytics.advanced',
    'subscription.view',
  ],
  EDITOR: [
    'products.manage',
    'products.publish',
    'products.images.extra',
    'analytics.supplier.view',
    'analytics.advanced',
  ],
  VIEWER: ['analytics.supplier.view', 'analytics.advanced', 'subscription.view'],
};

export const ADMIN_CAPS = [
  'admin.accounts.create',
  'admin.accounts.manage',
  'admin.payments.review',
  'admin.plans.manage',
  'admin.moderation',
  'admin.audit.read',
];

/** Capability keys whose presence depends on the tenant's plan (docs/09 §1). */
const PLAN_FEATURE_FOR_CAP: Record<string, string> = {
  'applicants.filters.advanced': 'applicants.filters.advanced',
  'analytics.advanced': 'analytics.advanced',
  'products.images.extra': 'products.images.extra',
  'supplier.promotion': 'supplier.promotion',
  'featured.jobs': 'featured.jobs',
};

export interface CapabilityInput {
  accountType: AccountType;
  memberRole?: MemberRole;
  plan?: Plan;
  subscriptionStatus?: 'TRIAL' | 'ACTIVE' | 'GRACE' | 'EXPIRED' | 'CANCELLED' | 'SUSPENDED';
}

export function resolveCapabilities(input: CapabilityInput): string[] {
  if (input.accountType === 'FREELANCER') return [...FREELANCER_CAPS];
  if (input.accountType === 'ADMIN') return [...ADMIN_CAPS];
  if (!input.memberRole) return [];

  const base =
    input.accountType === 'RESTAURANT'
      ? ((RESTAURANT_ROLE_CAPS as Partial<Record<MemberRole, string[]>>)[input.memberRole] ?? [])
      : ((SUPPLIER_ROLE_CAPS as Partial<Record<MemberRole, string[]>>)[input.memberRole] ?? []);

  const planUsable = ['TRIAL', 'ACTIVE', 'GRACE'].includes(input.subscriptionStatus ?? '');

  return base.filter((cap) => {
    const featureKey = PLAN_FEATURE_FOR_CAP[cap];
    if (!featureKey) return true;
    if (!planUsable) return false;
    const value = input.plan?.features[featureKey];
    if (typeof value === 'boolean') return value;
    if (typeof value === 'number') return value > 0;
    return false;
  });
}
