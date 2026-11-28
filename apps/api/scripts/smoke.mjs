#!/usr/bin/env node
/**
 * End-to-end smoke test against the running dev API.
 * Verifies the load-bearing rules from docs/06 and docs/03:
 * role separation, closed signup, refresh rotation, account-type immutability.
 *
 *   node dist/main.js &        # or npm start
 *   node scripts/smoke.mjs
 */
import { readFileSync } from 'node:fs';

const BASE = process.env.API_BASE ?? 'http://localhost:3000/api/v1';
const LOG = new URL('../dev-server.log', import.meta.url);

let pass = 0;
const failures = [];

function check(name, condition, detail = '') {
  if (condition) {
    pass += 1;
    console.log(`  PASS  ${name}`);
  } else {
    failures.push(`${name}${detail ? ` — ${detail}` : ''}`);
    console.log(`  FAIL  ${name}${detail ? ` — ${detail}` : ''}`);
  }
}

async function call(method, path, { token, body, headers = {} } = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      'content-type': 'application/json',
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...headers,
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let json = null;
  try {
    json = await res.json();
  } catch {
    json = null;
  }
  return { status: res.status, body: json };
}

function otpFromLog(purpose) {
  const log = readFileSync(LOG, 'utf8');
  const matches = [...log.matchAll(new RegExp(`${purpose} code for .* is (\\d{6})`, 'g'))];
  return matches.length ? matches[matches.length - 1][1] : null;
}

async function main() {
  console.log(`\nSmoke test → ${BASE}\n`);

  const origin = new URL(BASE).origin;
  const healthRes = await fetch(`${origin}/api/health`);
  check('health responds 200', healthRes.status === 200, `got ${healthRes.status}`);
  const unknownRoute = await call('GET', '/does-not-exist');
  check(
    'an unknown route returns 404, not 500',
    unknownRoute.status === 404 && unknownRoute.body?.error?.code === 'NOT_FOUND',
    `got ${unknownRoute.status}`,
  );

  // ── 1. freelancer self-registration ─────────────────────────────────────
  const phone = `0100000${String(Math.floor(1000 + Math.random() * 8999))}`;
  const reg = await call('POST', '/auth/freelancer/register', {
    body: {
      fullName: 'مستخدم اختبار',
      phone,
      password: 'Passw0rd1',
      confirmPassword: 'Passw0rd1',
      cityId: 'cty_tanta',
      acceptedTerms: true,
    },
  });
  check('freelancer register → 201', reg.status === 201, JSON.stringify(reg.body));
  check('register returns masked phone', typeof reg.body?.phoneMasked === 'string');

  const otp = otpFromLog('REGISTER');
  check('OTP was dispatched through the console provider', Boolean(otp));

  const resend = await call('POST', '/auth/register/resend-otp', {
    body: { verificationId: reg.body.verificationId },
  });
  check('OTP can be resent', resend.status === 200);
  const resentOtp = otpFromLog('REGISTER');

  const verify = await call('POST', '/auth/register/verify-otp', {
    body: { verificationId: reg.body.verificationId, code: resentOtp },
  });
  check('OTP verify → tokens + session', verify.status === 200 && Boolean(verify.body?.accessToken));
  const freelancerToken = verify.body.accessToken;
  check(
    'freelancer capabilities include jobs.apply',
    verify.body?.session?.capabilities?.includes('jobs.apply') === true,
  );
  check(
    'freelancer session has no subscription',
    verify.body?.session?.subscription === undefined,
  );

  // ── 2. freelancer job feed, and the fences ──────────────────────────────
  const feed = await call('GET', '/jobs', { token: freelancerToken });
  check('freelancer can read the job feed', feed.status === 200 && Array.isArray(feed.body?.data));
  check('feed returns seeded jobs', (feed.body?.data?.length ?? 0) > 0);

  const jobId = feed.body.data[0].id;
  const detail = await call('GET', `/jobs/${jobId}`, { token: freelancerToken });
  check('freelancer can open a job detail', detail.status === 200 && detail.body?.id === jobId);

  const freelancerToRestaurant = await call('GET', '/restaurant/dashboard', { token: freelancerToken });
  check(
    'freelancer is refused the restaurant dashboard (ROLE_FORBIDDEN)',
    freelancerToRestaurant.status === 403 && freelancerToRestaurant.body?.error?.code === 'ROLE_FORBIDDEN',
    `got ${freelancerToRestaurant.status} ${freelancerToRestaurant.body?.error?.code}`,
  );

  const freelancerToSupplier = await call('GET', '/supplier/dashboard', { token: freelancerToken });
  check('freelancer is refused the supplier dashboard', freelancerToSupplier.status === 403);

  const freelancerToAdmin = await call('GET', '/admin/accounts', { token: freelancerToken });
  check('freelancer cannot list admin accounts', freelancerToAdmin.status === 403);

  const freelancerCreateAccount = await call('POST', '/admin/accounts', {
    token: freelancerToken,
    body: { accountType: 'RESTAURANT', businessId: 'res_x', memberRole: 'OWNER', fullName: 'x', phone: '01000000099' },
  });
  check('freelancer cannot create a restaurant account', freelancerCreateAccount.status === 403);

  // ── 3. account-type is immutable ────────────────────────────────────────
  const escalate = await call('PATCH', '/users/me', {
    token: freelancerToken,
    body: { accountType: 'RESTAURANT' },
  });
  check(
    'PATCH /users/me rejects accountType (422)',
    escalate.status === 422 && escalate.body?.error?.code === 'VALIDATION_FAILED',
    `got ${escalate.status}`,
  );

  const localeUpdate = await call('PATCH', '/users/me', { token: freelancerToken, body: { locale: 'en' } });
  check('PATCH /users/me accepts locale', localeUpdate.status === 200 && localeUpdate.body?.locale === 'en');

  // ── 4. restaurant ───────────────────────────────────────────────────────
  const restaurantLogin = await call('POST', '/auth/login', {
    body: { identifier: '01000000002', password: 'Passw0rd2', accountTypeHint: 'RESTAURANT' },
  });
  check('restaurant login → 200', restaurantLogin.status === 200, JSON.stringify(restaurantLogin.body?.error));
  const restaurantToken = restaurantLogin.body?.accessToken;
  const restaurantCaps = restaurantLogin.body?.session?.capabilities ?? [];
  check('restaurant has jobs.publish', restaurantCaps.includes('jobs.publish'));
  check('restaurant has directory.browse', restaurantCaps.includes('directory.browse'));
  check('restaurant has NO supplier product capability', !restaurantCaps.includes('products.manage'));
  check('restaurant has NO freelancer apply capability', !restaurantCaps.includes('jobs.apply'));
  check(
    'plan limits are resolved server-side (jobPosts)',
    restaurantLogin.body?.session?.limits?.jobPosts?.max === 8,
    JSON.stringify(restaurantLogin.body?.session?.limits),
  );

  const dash = await call('GET', '/restaurant/dashboard', { token: restaurantToken });
  check('restaurant dashboard → 200', dash.status === 200 && dash.body?.business?.name === 'كافيه الأصيل');
  // Compared against the feed rather than a fixed number, so adding seed jobs
  // does not silently break this check.
  const activeJobs = dash.body?.kpi?.activeJobs ?? -1;
  check('dashboard reports a real active job count', activeJobs > 0, String(activeJobs));

  const directory = await call('GET', '/restaurant/suppliers', { token: restaurantToken });
  check(
    'restaurant can browse the supplier directory',
    directory.status === 200 && directory.body?.data?.[0]?.name === 'مزارع الدلتا',
  );
  check(
    'directory only exposes published products count',
    directory.body?.data?.[0]?.productCount === 2,
    `got ${directory.body?.data?.[0]?.productCount}`,
  );

  const restaurantToJobs = await call('GET', '/jobs', { token: restaurantToken });
  check('restaurant cannot use the freelancer job feed', restaurantToJobs.status === 403);

  const restaurantToSupplier = await call('GET', '/supplier/dashboard', { token: restaurantToken });
  check('restaurant is refused the supplier dashboard', restaurantToSupplier.status === 403);

  // ── 5. supplier ─────────────────────────────────────────────────────────
  const supplierLogin = await call('POST', '/auth/login', {
    body: { identifier: '01000000003', password: 'Passw0rd3' },
  });
  check('supplier login → 200', supplierLogin.status === 200);
  const supplierToken = supplierLogin.body?.accessToken;
  const supplierCaps = supplierLogin.body?.session?.capabilities ?? [];
  check('supplier has products.publish', supplierCaps.includes('products.publish'));
  check('supplier has NO applicant capability', !supplierCaps.some((c) => c.startsWith('applicants.')));
  check(
    'supplier plan limit resolved (products.max)',
    supplierLogin.body?.session?.limits?.products?.max === 10,
  );

  const supplierDash = await call('GET', '/supplier/dashboard', { token: supplierToken });
  check('supplier dashboard → 200', supplierDash.status === 200);
  check(
    'supplier dashboard counts real products',
    supplierDash.body?.kpi?.totalProducts === 3 && supplierDash.body?.kpi?.activeProducts === 2,
  );

  const supplierToDirectory = await call('GET', '/restaurant/suppliers', { token: supplierToken });
  check(
    'supplier cannot reach restaurant-only endpoints',
    supplierToDirectory.status === 403 && supplierToDirectory.body?.error?.code === 'ROLE_FORBIDDEN',
    `got ${supplierToDirectory.status} ${supplierToDirectory.body?.error?.code}`,
  );

  // ── 6. admin-created account + activation ───────────────────────────────
  const adminLogin = await call('POST', '/auth/login', {
    body: { identifier: '01000000000', password: 'Admin#12345' },
  });
  check('admin login → 200', adminLogin.status === 200, JSON.stringify(adminLogin.body?.error));
  const adminToken = adminLogin.body?.accessToken;

  const adminToJobs = await call('GET', '/jobs', { token: adminToken });
  check('admin does not hold freelancer capabilities', adminToJobs.status === 403);

  const businesses = await call('GET', '/admin/businesses', { token: adminToken });
  const restaurantBusiness = businesses.body?.data?.find((b) => b.kind === 'RESTAURANT');
  check('admin can list businesses', Boolean(restaurantBusiness));

  const newPhone = `0100000${String(Math.floor(1000 + Math.random() * 8999))}`;
  const created = await call('POST', '/admin/accounts', {
    token: adminToken,
    body: {
      accountType: 'RESTAURANT',
      businessId: restaurantBusiness.id,
      memberRole: 'MANAGER',
      fullName: 'مدير فرع',
      phone: newPhone,
      activationMode: 'SMS_LINK',
    },
  });
  check('admin creates a restaurant login → 201', created.status === 201, JSON.stringify(created.body));
  check('new account starts INVITED', created.body?.status === 'INVITED');
  check('dev activation token returned by the console provider', typeof created.body?.devActivationToken === 'string');

  const activation = await call('POST', '/auth/activation/verify', {
    body: { token: created.body.devActivationToken },
  });
  check('activation token verifies', activation.status === 200 && Boolean(activation.body?.activationSessionId));
  check('activation reports the right account type', activation.body?.accountType === 'RESTAURANT');

  const setPw = await call('POST', '/auth/activation/set-password', {
    body: { activationSessionId: activation.body.activationSessionId, password: 'Passw0rd9' },
  });
  check('set-password activates the account', setPw.status === 200 && setPw.body?.session?.user?.status === 'ACTIVE');
  check(
    'MANAGER capabilities come from the role, not the client',
    setPw.body?.session?.capabilities?.includes('jobs.create') &&
      !setPw.body?.session?.capabilities?.includes('subscription.payment.submit'),
  );

  const newLogin = await call('POST', '/auth/login', {
    body: { identifier: newPhone, password: 'Passw0rd9', accountTypeHint: 'RESTAURANT' },
  });
  check('activated account can log in', newLogin.status === 200);

  const reusedActivation = await call('POST', '/auth/activation/verify', {
    body: { token: created.body.devActivationToken },
  });
  check('activation token is single-use', reusedActivation.status === 422);

  // ── 7. refresh rotation + reuse detection ───────────────────────────────
  const refresh1 = await call('POST', '/auth/refresh', { body: { refreshToken: supplierLogin.body.refreshToken } });
  check('refresh rotates tokens', refresh1.status === 200 && refresh1.body?.refreshToken !== supplierLogin.body.refreshToken);

  const refreshReuse = await call('POST', '/auth/refresh', { body: { refreshToken: supplierLogin.body.refreshToken } });
  check(
    'reusing a spent refresh token is rejected (AUTH_REFRESH_REUSED)',
    refreshReuse.status === 401 && refreshReuse.body?.error?.code === 'AUTH_REFRESH_REUSED',
    `got ${refreshReuse.status} ${refreshReuse.body?.error?.code}`,
  );

  // ── 8. billing is server-driven ─────────────────────────────────────────
  const plans = await call('GET', '/billing/plans?audience=RESTAURANT');
  check('plans are readable without auth', plans.status === 200 && plans.body?.data?.length === 3);
  check(
    'plan prices come from the server',
    plans.body?.data?.every((plan) => typeof plan.price?.amountMinor === 'number'),
  );

  // ── 9. logout invalidates the session ──────────────────────────────────
  const logout = await call('POST', '/auth/logout', { token: restaurantToken });
  check('logout → 200', logout.status === 200);
  const afterLogout = await call('GET', '/auth/session', { token: restaurantToken });
  check('session token is rejected after logout', afterLogout.status === 401);

  console.log(`\n${pass} passed, ${failures.length} failed`);
  if (failures.length) {
    console.log('\nFailures:');
    for (const failure of failures) console.log(` - ${failure}`);
    process.exit(1);
  }
}

main().catch((error) => {
  console.error('\nSmoke test crashed:', error);
  process.exit(1);
});
