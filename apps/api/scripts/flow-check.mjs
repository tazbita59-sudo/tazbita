/**
 * End-to-end check of the freelancer → job → apply → restaurant inbox flow.
 * Run against a live server: node scripts/flow-check.mjs
 */
const BASE = process.env.API_BASE ?? 'http://localhost:3000/api/v1';

let passed = 0;
let failed = 0;

function check(name, condition, detail = '') {
  if (condition) {
    passed += 1;
    console.log(`  PASS  ${name}`);
  } else {
    failed += 1;
    console.log(`  FAIL  ${name}${detail ? ` — ${detail}` : ''}`);
  }
}

async function call(method, path, { token, body, raw = false } = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      'content-type': 'application/json',
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  if (raw) return { status: res.status, headers: res.headers, buffer: Buffer.from(await res.arrayBuffer()) };
  const text = await res.text();
  let json;
  try {
    json = text ? JSON.parse(text) : {};
  } catch {
    json = { raw: text };
  }
  return { status: res.status, json };
}

async function login(identifier, password, accountTypeHint) {
  const res = await call('POST', '/auth/login', { body: { identifier, password, accountTypeHint } });
  if (res.status !== 200) throw new Error(`login failed for ${identifier}: ${JSON.stringify(res.json)}`);
  return res.json.accessToken;
}

async function main() {
  console.log('\n== freelancer profile & CV ==');
  const freelancer = await login('ahmed@example.com', 'Passw0rd1', 'FREELANCER');
  const restaurant = await login('mona@example.com', 'Passw0rd2', 'RESTAURANT');
  const supplier = await login('karim@example.com', 'Passw0rd3', 'SUPPLIER');

  const profile0 = await call('GET', '/freelancer/profile', { token: freelancer });
  check('profile is readable', profile0.status === 200);
  check('profile reports completeness', typeof profile0.json.completenessPct === 'number', JSON.stringify(profile0.json.completenessPct));
  check('seeded freelancer has no CV yet', profile0.json.cv === null);

  const feed0 = await call('GET', '/jobs', { token: freelancer });
  check('job feed carries categories', Array.isArray(feed0.json.categories) && feed0.json.categories.length === 3);
  check('job feed items carry category names', Boolean(feed0.json.data?.[0]?.category?.nameAr));
  check('job feed items carry city names', Boolean(feed0.json.data?.[0]?.city?.nameAr));

  const jobId = feed0.json.data.find((job) => job.hasApplied === false)?.id;
  check('an un-applied job exists', Boolean(jobId));

  const noCv = await call('POST', `/jobs/${jobId}/apply`, { token: freelancer, body: {} });
  check('apply without a CV is rejected (CV_REQUIRED)', noCv.status === 409 && noCv.json.error?.code === 'CV_REQUIRED', JSON.stringify(noCv.json.error));

  const pdf = Buffer.from('%PDF-1.4\n% test cv\n').toString('base64');
  const uploaded = await call('POST', '/freelancer/documents', {
    token: freelancer,
    body: { kind: 'CV', filename: 'cv-ahmed.pdf', mimeType: 'application/pdf', contentBase64: pdf },
  });
  check('CV upload succeeds', uploaded.status === 201 || uploaded.status === 200, JSON.stringify(uploaded.json));
  check('CV upload raises completeness', uploaded.json.completenessPct >= 60, JSON.stringify(uploaded.json.completenessPct));

  const profile1 = await call('GET', '/freelancer/profile', { token: freelancer });
  check('profile now lists the CV', profile1.json.cv?.filename === 'cv-ahmed.pdf');

  // downloadPath is absolute (/v1/...); BASE already carries the /v1 prefix.
  const download = await call('GET', profile1.json.cv.downloadPath.replace(/^\/v1/, ''), {
    token: freelancer,
    raw: true,
  });
  check('CV download works', download.status === 200 && download.buffer.length > 0);
  check('CV download is not cacheable', download.headers.get('cache-control') === 'private, no-store');

  console.log('\n== profile photo (mandatory) ==');
  const noAvatar = await call('POST', `/jobs/${jobId}/apply`, { token: freelancer, body: {} });
  check(
    'apply without a photo is rejected (AVATAR_REQUIRED)',
    noAvatar.status === 409 && noAvatar.json.error?.code === 'AVATAR_REQUIRED',
    JSON.stringify(noAvatar.json.error),
  );

  const beforeAvatar = await call('GET', '/freelancer/profile', { token: freelancer });
  check('profile reports the photo as missing', beforeAvatar.json.missing?.includes('avatar') === true);

  const png = Buffer.from('89504e470d0a1a0a0000000d49484452', 'hex').toString('base64');
  const avatar = await call('POST', '/users/me/avatar', {
    token: freelancer,
    body: { filename: 'me.png', mimeType: 'image/png', contentBase64: png },
  });
  check('photo upload succeeds', avatar.status === 201 || avatar.status === 200, JSON.stringify(avatar.json));

  const avatarBytes = await call('GET', '/users/me/avatar', { token: freelancer, raw: true });
  check('photo can be read back', avatarBytes.status === 200 && avatarBytes.buffer.length > 0);

  const afterAvatar = await call('GET', '/freelancer/profile', { token: freelancer });
  check('profile now has a photo', afterAvatar.json.avatar !== null);
  check('photo raises completeness', afterAvatar.json.completenessPct > beforeAvatar.json.completenessPct);

  const wrongMime = await call('POST', '/users/me/avatar', {
    token: freelancer,
    body: { filename: 'x.gif', mimeType: 'image/gif', contentBase64: png },
  });
  check('non-image photo is rejected (422)', wrongMime.status === 422, String(wrongMime.status));

  console.log('\n== apply ==');
  const applied = await call('POST', `/jobs/${jobId}/apply`, {
    token: freelancer,
    body: { coverNote: 'لدي خبرة سنة في الباريستا.' },
  });
  check('apply succeeds', applied.status === 201 || applied.status === 200, JSON.stringify(applied.json));
  check('application starts as SUBMITTED', applied.json.status === 'SUBMITTED');

  const duplicate = await call('POST', `/jobs/${jobId}/apply`, { token: freelancer, body: {} });
  check('duplicate apply is rejected (ALREADY_APPLIED)', duplicate.status === 409 && duplicate.json.error?.code === 'ALREADY_APPLIED');

  const feed1 = await call('GET', '/jobs', { token: freelancer });
  check('feed marks the job as applied', feed1.json.data.find((job) => job.id === jobId)?.hasApplied === true);

  const jobDetail = await call('GET', `/jobs/${jobId}`, { token: freelancer });
  check('job detail exposes the application', jobDetail.json.application?.status === 'SUBMITTED');
  check('job detail explains eligibility', jobDetail.json.eligibility?.hasCv === true);

  const mine = await call('GET', '/freelancer/applications', { token: freelancer });
  check('freelancer sees the application', mine.json.data?.length === 1 && mine.json.data[0].status === 'SUBMITTED');

  console.log('\n== restaurant inbox ==');
  const inbox = await call('GET', '/restaurant/applications', { token: restaurant });
  check('restaurant receives the application', inbox.json.data?.length === 1, JSON.stringify(inbox.json.data));
  check('inbox shows the applicant name', inbox.json.data?.[0]?.applicant?.fullName === 'أحمد محمود');
  check('inbox counts new applications', inbox.json.counts?.new === 1);

  const applicationId = inbox.json.data?.[0]?.id;
  const detail = await call('GET', `/restaurant/applications/${applicationId}`, { token: restaurant });
  check('restaurant sees the applicant profile', detail.json.applicant?.headline === 'باريستا');
  check('restaurant sees the applicant photo', detail.json.avatar !== null);

  const applicantAvatar = await call('GET', `/restaurant/applications/${applicationId}/avatar`, {
    token: restaurant,
    raw: true,
  });
  check('restaurant can load the applicant photo', applicantAvatar.status === 200);
  check('restaurant sees the cover note', detail.json.coverNote?.includes('باريستا') === true);

  const cv = await call('GET', `/restaurant/applications/${applicationId}/cv`, { token: restaurant, raw: true });
  check('restaurant can download the CV', cv.status === 200 && cv.buffer.length > 0);

  const dashboard = await call('GET', '/restaurant/dashboard', { token: restaurant });
  check('dashboard counts the applicant', dashboard.json.kpi?.totalApplicants === 1, JSON.stringify(dashboard.json.kpi));
  check('dashboard counts new applicants', dashboard.json.kpi?.newApplicants === 1);

  console.log('\n== isolation ==');
  const supplierInbox = await call('GET', '/restaurant/applications', { token: supplier });
  check('supplier is fenced out of the inbox (403)', supplierInbox.status === 403, String(supplierInbox.status));

  const freelancerInbox = await call('GET', '/restaurant/applications', { token: freelancer });
  check('freelancer is fenced out of the inbox (403)', freelancerInbox.status === 403, String(freelancerInbox.status));

  const supplierApply = await call('POST', `/jobs/${jobId}/apply`, { token: supplier, body: {} });
  check('supplier cannot apply (403)', supplierApply.status === 403, String(supplierApply.status));

  const otherCv = await call('GET', `/restaurant/applications/${applicationId}/cv`, { token: freelancer, raw: true });
  check('freelancer cannot use the restaurant CV route (403)', otherCv.status === 403, String(otherCv.status));

  console.log('\n== schema strictness ==');
  const badField = await call('PATCH', '/freelancer/profile', {
    token: freelancer,
    body: { accountType: 'RESTAURANT' },
  });
  check('profile rejects unknown fields (422)', badField.status === 422, String(badField.status));

  const tooBig = await call('POST', '/freelancer/documents', {
    token: freelancer,
    body: {
      kind: 'CV',
      filename: 'big.pdf',
      mimeType: 'application/pdf',
      contentBase64: Buffer.alloc(6 * 1024 * 1024, 1).toString('base64'),
    },
  });
  check('oversized CV is rejected (413)', tooBig.status === 413, String(tooBig.status));

  const wrongType = await call('POST', '/freelancer/documents', {
    token: freelancer,
    body: { kind: 'CV', filename: 'x.exe', mimeType: 'application/x-msdownload', contentBase64: pdf },
  });
  check('non-document file is rejected (422)', wrongType.status === 422, String(wrongType.status));

  console.log(`\n${passed} passed, ${failed} failed\n`);
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
