"""End-to-end check of the restaurant recruitment API against a running dev server."""
import base64
import json
import urllib.error
import urllib.request

BASE = 'http://localhost:3000/api/v1'
FAILS = []


def call(method, path, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header('content-type', 'application/json')
    if token:
        req.add_header('authorization', f'Bearer {token}')
    try:
        with urllib.request.urlopen(req) as res:
            return res.status, json.loads(res.read().decode() or '{}')
    except urllib.error.HTTPError as err:
        return err.code, json.loads(err.read().decode() or '{}')


def check(label, ok, detail=''):
    print(('PASS ' if ok else 'FAIL ') + label + ((' -> ' + str(detail)) if detail and not ok else ''))
    if not ok:
        FAILS.append(label)


def login(identifier, password):
    status, body = call('POST', '/auth/login', body={'identifier': identifier, 'password': password})
    assert status == 200, (status, body)
    return body['accessToken']


restaurant = login('01000000002', 'Passw0rd2')
freelancer = login('01000000001', 'Passw0rd1')

# ── My Jobs ───────────────────────────────────────────────────────────────
status, listing = call('GET', '/restaurant/jobs', restaurant)
check('GET /restaurant/jobs', status == 200 and 'counts' in listing, status)
check('seed jobs are published', listing['counts']['published'] >= 1, listing.get('counts'))

# ── validation: fixed salary without a lower bound is rejected ────────────
status, body = call('POST', '/restaurant/jobs', restaurant, {
    'title': 'باريستا ليلي',
    'description': 'نبحث عن باريستا لديه خبرة سنة على الأقل في تحضير القهوة المختصة والتعامل مع العملاء.',
    'requirements': 'خبرة سنة، لباقة، التزام بالمواعيد',
    'workType': 'SHIFT_BASED',
    'salaryType': 'FIXED',
    'vacancies': 1,
    'workLocation': 'طنطا - شارع البحر',
    'governorateId': 'gov_gharbia',
    'cityId': 'cty_tanta',
})
check('fixed salary requires salaryMinMinor', status == 422, status)

# ── draft then publish ────────────────────────────────────────────────────
payload = {
    'title': 'باريستا ليلي',
    'description': 'نبحث عن باريستا لديه خبرة سنة على الأقل في تحضير القهوة المختصة والتعامل مع العملاء.',
    'requirements': 'خبرة سنة\nلباقة\nالتزام بالمواعيد',
    'workType': 'SHIFT_BASED',
    'shiftDetails': 'وردية 6 م – 2 ص',
    'workingHours': '8 ساعات',
    'minExperienceYears': 1,
    'minAge': 18,
    'maxAge': 35,
    'salaryType': 'FIXED',
    'salaryMinMinor': 600000,
    'salaryMaxMinor': 800000,
    'vacancies': 2,
    'skills': ['تحضير القهوة', 'التعامل مع العملاء'],
    'workLocation': 'طنطا - شارع البحر',
    'governorateId': 'gov_gharbia',
    'cityId': 'cty_tanta',
    'categoryId': 'jcat_fnb',
    'status': 'DRAFT',
}
status, job = call('POST', '/restaurant/jobs', restaurant, payload)
check('POST /restaurant/jobs (draft)', status == 201 and job['status'] == 'DRAFT', status)
job_id = job.get('id')

status, published = call('POST', f'/restaurant/jobs/{job_id}/publish', restaurant)
check('PATCH publish', status == 200 and published['status'] == 'PUBLISHED', status)

status, edit_ok = call('PATCH', f'/restaurant/jobs/{job_id}', restaurant, {'workingHours': '9 ساعات'})
check('edit allowed before applicants', status == 200 and edit_ok['workingHours'] == '9 ساعات', status)

# ── it reaches the freelancer feed ────────────────────────────────────────
status, feed = call('GET', '/jobs?limit=50', freelancer)
check('published job is in the feed', status == 200 and any(j['id'] == job_id for j in feed['data']), status)
feed_item = next((j for j in feed['data'] if j['id'] == job_id), {})
check('feed item carries the new fields',
      feed_item.get('workType') == 'SHIFT_BASED' and feed_item.get('workLocation') == 'طنطا - شارع البحر',
      feed_item.get('workType'))

status, detail = call('GET', f'/jobs/{job_id}', freelancer)
check('job detail exposes requirements as a list',
      status == 200 and detail.get('requirements') == ['خبرة سنة', 'لباقة', 'التزام بالمواعيد'], detail.get('requirements'))

# ── freelancer applies ────────────────────────────────────────────────────
png = base64.b64encode(bytes.fromhex(
    '89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000a49444154789c6360000002000154a24f5f0000000049454e44ae426082'
)).decode()
status, body = call('POST', '/users/me/avatar', freelancer,
                    {'contentBase64': png, 'mimeType': 'image/png', 'filename': 'avatar.png'})
check('avatar uploaded', status in (200, 201), (status, body))
pdf = base64.b64encode(b'%PDF-1.4 test cv').decode()
status, body = call('POST', '/freelancer/documents', freelancer,
                    {'kind': 'CV', 'filename': 'cv.pdf', 'mimeType': 'application/pdf', 'contentBase64': pdf})
check('cv uploaded', status in (200, 201), (status, body))

status, application = call('POST', f'/jobs/{job_id}/apply', freelancer, {'coverNote': 'مهتم بالوظيفة'})
check('apply creates a NEW application', status in (200, 201) and application.get('status') == 'NEW', (status, application))
app_id = application.get('id')

status, dup = call('POST', f'/jobs/{job_id}/apply', freelancer, {})
check('applying twice is refused', status == 409, status)

# ── edit lock ─────────────────────────────────────────────────────────────
status, body = call('PATCH', f'/restaurant/jobs/{job_id}', restaurant, {'title': 'باريستا ليلي (معدل)'})
check('title locked after an application', status == 409 and body['error']['code'] == 'JOB_LOCKED_AFTER_APPLICATIONS', (status, body))
status, body = call('PATCH', f'/restaurant/jobs/{job_id}', restaurant, {'contactNumber': '0403333333'})
check('free fields still editable', status == 200, (status, body))

# ── applicants inbox ──────────────────────────────────────────────────────
status, inbox = call('GET', f'/restaurant/jobs/{job_id}/applicants', restaurant)
first = inbox['data'][0] if status == 200 and inbox.get('data') else {}
check('applicants list for a job', status == 200 and first.get('applicant', {}).get('fullName') == 'أحمد محمود', (status, first))
check('applicant card shows age + education',
      first.get('applicant', {}).get('age') is not None and first.get('applicant', {}).get('educationLevel') == 'بكالوريوس',
      first.get('applicant'))
check('new applicant counted', inbox.get('counts', {}).get('NEW') == 1, inbox.get('counts'))

status, person = call('GET', f'/restaurant/applicants/{app_id}', restaurant)
check('applicant detail has snapshot + current',
      status == 200 and person['snapshot']['fullName'] == 'أحمد محمود' and 'current' in person, status)

# ── status machine ────────────────────────────────────────────────────────
status, body = call('PATCH', f'/restaurant/applicants/{app_id}/status', restaurant, {'status': 'CONTACTED'})
check('NEW -> CONTACTED', status == 200 and body['status'] == 'CONTACTED', (status, body))
status, body = call('PATCH', f'/restaurant/applicants/{app_id}/status', restaurant, {'status': 'NEW'})
check('backwards transition refused', status == 422 or status == 409, status)
status, body = call('PATCH', f'/restaurant/applicants/{app_id}/status', restaurant, {'status': 'ACCEPTED', 'reason': 'تم الاتفاق'})
check('CONTACTED -> ACCEPTED', status == 200 and body['status'] == 'ACCEPTED', (status, body))
status, body = call('PATCH', f'/restaurant/applicants/{app_id}/status', restaurant, {'status': 'REJECTED'})
check('ACCEPTED is terminal', status == 409, status)

# ── freelancer sees the decision ──────────────────────────────────────────
status, mine = call('GET', '/freelancer/applications', freelancer)
row = next((a for a in mine.get('data', []) if a['id'] == app_id), {})
check('freelancer sees ACCEPTED', row.get('status') == 'ACCEPTED', row)

# ── duplicate / close / archive ───────────────────────────────────────────
status, copy = call('POST', f'/restaurant/jobs/{job_id}/duplicate', restaurant)
check('duplicate makes a fresh draft', status == 201 and copy['status'] == 'DRAFT' and copy['id'] != job_id, status)
status, closed = call('POST', f'/restaurant/jobs/{job_id}/close', restaurant)
check('close job', status == 200 and closed['status'] == 'CLOSED', status)
status, archived = call('DELETE', f'/restaurant/jobs/{job_id}', restaurant)
check('delete archives instead of removing', status == 200 and archived['status'] == 'ARCHIVED', status)
status, after = call('GET', f'/restaurant/jobs/{job_id}', restaurant)
check('archived job keeps its record + applicants',
      status == 200 and after['status'] == 'ARCHIVED' and after['applicantsCount'] == 1, (status, after.get('applicantsCount')))

# ── tenant isolation ──────────────────────────────────────────────────────
status, body = call('GET', f'/restaurant/jobs/{copy["id"]}', freelancer)
check('freelancer cannot open restaurant job endpoints', status == 403, status)

print('\n' + ('ALL CHECKS PASSED' if not FAILS else f'{len(FAILS)} FAILED: {FAILS}'))
