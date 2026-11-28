# 07 — Database Schema (تفصيلي)

> **Status:** authoritative schema for v1. It supersedes the field names and status vocabulary used in earlier drafts of docs 02 / 06 / 08 wherever they differ (see §12 *Delta*). If a table, column or constraint is not here, it does not exist.

## 0. How to read this document

Every table lists **every column** with its SQL type, nullability, default and the rule it enforces. Types are PostgreSQL 16. Anything marked `-- DB rule` is enforced by a constraint, trigger or index, not by application code — service bugs cannot corrupt it.

---

## 1. Conventions

| Topic | Rule |
|---|---|
| Engine | PostgreSQL 16. `citext` and `pg_trgm` extensions enabled. |
| Primary keys | `uuid` **UUIDv7**, generated in the DB (`gen_uuid_v7()`). API serialises with a prefix (`usr_`, `job_`, `app_`, `prd_`…) but the DB column is always `id`. |
| Timestamps | `timestamptz` in UTC. `created_at DEFAULT now()`, `updated_at` maintained by trigger `trg_set_updated_at`. |
| Deletion | User-facing content is **archived** (`status = 'ARCHIVED'` or `deleted_at`), never `DELETE`. Financial and audit rows have no delete grant. |
| Money | Integer **minor units** (`*_minor bigint`, `currency char(3) DEFAULT 'EGP'`). No floats. `1,250.00 EGP` = `125000`. |
| Enums | Native Postgres enums for closed sets (statuses). Admin-editable sets (categories, cities, skills) are lookup tables with `is_active`, never enums. |
| Tenant scoping | Tenant rows carry **exactly one** of `restaurant_id` / `supplier_id`, enforced by `CHECK ((restaurant_id IS NULL) <> (supplier_id IS NULL))`. |
| Uniqueness | Business keys use `citext` when case-insensitive (email), `CHECK` + `UNIQUE` for normalised phone (`+2010…`). |
| JSONB | Only for free-form documents (`working_hours`, `raw_row`, `metadata`, `profile_snapshot`). Anything queried or filtered gets a real column. |
| Search | `pg_trgm` GIN indexes on `title` / `name`; no Arabic stemmer in v1 (see §9). |

---

## 2. ERD — identity, freelancers, businesses

```mermaid
erDiagram
  USERS ||--o| FREELANCER_PROFILES : "1:1 if FREELANCER"
  USERS ||--o{ USER_IDENTITIES : "google / apple"
  USERS ||--o{ USER_SESSIONS : opens
  USER_SESSIONS ||--o{ REFRESH_TOKENS : rotates
  USERS ||--o{ DEVICES : registers
  USERS ||--o{ AUDIT_LOGS : acts_in

  FREELANCER_PROFILES ||--o{ FREELANCER_SKILLS : has
  SKILLS ||--o{ FREELANCER_SKILLS : referenced
  FREELANCER_PROFILES ||--o{ FREELANCER_EXPERIENCES : has
  FREELANCER_PROFILES ||--o{ FREELANCER_EDUCATION : has
  FREELANCER_PROFILES ||--o{ FREELANCER_DOCUMENTS : uploads
  FREELANCER_PROFILES ||--o{ JOB_APPLICATIONS : submits
  FREELANCER_PROFILES ||--o{ SAVED_JOBS : saves

  USERS ||--o{ RESTAURANTS : owns
  USERS ||--o{ SUPPLIERS : owns
  RESTAURANTS ||--o{ RESTAURANT_BRANCHES : has
  RESTAURANTS ||--o{ JOB_POSTS : publishes
  SUPPLIERS }o--|| SUPPLIER_CATEGORIES : "primary category"
  SUPPLIERS ||--o{ SUPPLIER_CATEGORY_LINKS : "extra categories"
  SUPPLIERS ||--o{ SUPPLIER_COVERAGE_AREAS : delivers_to
  SUPPLIERS ||--o{ PRODUCTS : lists
  SUPPLIERS ||--o{ PRODUCT_IMPORT_BATCHES : uploads

  GOVERNORATES ||--o{ CITIES : contains
  CITIES ||--o{ RESTAURANTS : located_in
  CITIES ||--o{ SUPPLIERS : located_in
  CITIES ||--o{ JOB_POSTS : located_in
```

## 3. ERD — recruitment, catalogue, billing, platform

```mermaid
erDiagram
  JOB_POSTS ||--o{ JOB_POST_SKILLS : requires
  JOB_POSTS ||--o{ JOB_APPLICATIONS : receives
  JOB_APPLICATIONS ||--o{ APPLICATION_STATUS_HISTORY : logs
  JOB_APPLICATIONS ||--o{ APPLICANT_NOTES : annotated
  RESTAURANTS ||--o{ JOB_APPLICATIONS : "scoped to"

  PRODUCT_CATEGORIES ||--o{ PRODUCTS : classifies
  PRODUCTS ||--o{ PRODUCT_IMAGES : has
  PRODUCTS ||--o{ PRODUCT_PRICE_HISTORY : audits
  PRODUCT_IMPORT_BATCHES ||--o{ PRODUCT_IMPORT_ROWS : contains
  PRODUCT_IMPORT_ROWS }o--o| PRODUCTS : "creates / updates"

  SUBSCRIPTION_PLANS ||--o{ PLAN_FEATURES : defines
  SUBSCRIPTION_PLANS ||--o{ SUBSCRIPTIONS : sold_as
  RESTAURANTS ||--o{ SUBSCRIPTIONS : holds
  SUPPLIERS ||--o{ SUBSCRIPTIONS : holds
  SUBSCRIPTIONS ||--o{ PAYMENT_REQUESTS : paid_by
  PAYMENT_REQUESTS ||--o{ PAYMENT_REQUEST_EVENTS : trail
  PAYMENT_REQUESTS ||--o{ PAYMENT_PROOFS : proof

  USERS ||--o{ NOTIFICATIONS : receives
  USERS ||--o{ AUDIT_LOGS : acts_in
  USERS ||--o{ MEDIA_ASSETS : uploads
  USERS ||--o{ ANALYTICS_EVENTS : "actor (nullable)"
```

---

## 4. Enums

```sql
CREATE TYPE account_type    AS ENUM ('FREELANCER','RESTAURANT','SUPPLIER','ADMIN');
CREATE TYPE account_status  AS ENUM ('PENDING','ACTIVE','SUSPENDED','DISABLED');
CREATE TYPE admin_role      AS ENUM ('SUPER_ADMIN','ADMIN','SUPPORT');
CREATE TYPE auth_provider   AS ENUM ('GOOGLE','APPLE','PHONE');

CREATE TYPE work_type       AS ENUM ('FULL_TIME','PART_TIME','SHIFT_BASED');
CREATE TYPE salary_type     AS ENUM ('FIXED','NEGOTIABLE','BASED_ON_EXPERIENCE');
CREATE TYPE salary_period   AS ENUM ('MONTHLY','DAILY','HOURLY');
CREATE TYPE job_status      AS ENUM ('DRAFT','PUBLISHED','CLOSED','EXPIRED','ARCHIVED');

CREATE TYPE application_status AS ENUM
  ('NEW','UNDER_REVIEW','CONTACTED','ACCEPTED','REJECTED','WITHDRAWN');

CREATE TYPE price_unit      AS ENUM ('KG','GRAM','LITER','ML','PIECE','PACK','BOX','CARTON','SACK','DOZEN');
CREATE TYPE availability    AS ENUM ('AVAILABLE','OUT_OF_STOCK','DISCONTINUED');
CREATE TYPE product_status  AS ENUM ('ACTIVE','HIDDEN','ARCHIVED');

CREATE TYPE import_status   AS ENUM ('UPLOADED','PARSED','CONFIRMED','FAILED','CANCELLED');
CREATE TYPE import_action   AS ENUM ('INSERT','UPDATE','SKIP');

CREATE TYPE subscription_status AS ENUM ('TRIAL','ACTIVE','GRACE','EXPIRED','CANCELLED','SUSPENDED');
CREATE TYPE payment_status      AS ENUM ('PENDING','UNDER_REVIEW','APPROVED','REJECTED','EXPIRED','CANCELLED');
CREATE TYPE payment_method      AS ENUM ('BANK_TRANSFER','VODAFONE_CASH','INSTAPAY','OTHER');
CREATE TYPE media_purpose       AS ENUM ('AVATAR','LOGO','CV','CERTIFICATE','PRODUCT_IMAGE','BUSINESS_DOC','PAYMENT_PROOF','ATTACHMENT');
```

---

## 5. Identity & access

### 5.1 `users`

One row per human, whatever their account type. Restaurants and suppliers with several staff get one `users` row each and are tied to the business through `restaurant_id` / `supplier_id`.

| Column | Type | Null | Default | Notes |
|---|---|---|---|---|
| `id` | uuid | no | `gen_uuid_v7()` | PK |
| `account_type` | `account_type` | no | — | `-- DB rule` immutable once the profile row exists (`trg_users_type_immutable`) |
| `admin_role` | `admin_role` | yes | null | `CHECK (account_type='ADMIN') = (admin_role IS NOT NULL)` |
| `status` | `account_status` | no | `'ACTIVE'` | Admin creates RESTAURANT/SUPPLIER as `PENDING`, activates on creation-complete |
| `full_name` | text | no | — | `CHECK (length(btrim(full_name)) BETWEEN 2 AND 120)` |
| `phone` | text | yes | null | E.164 normalised, `UNIQUE WHERE phone IS NOT NULL` |
| `phone_verified_at` | timestamptz | yes | null | |
| `email` | citext | yes | null | `UNIQUE WHERE email IS NOT NULL`; required when a Google identity exists |
| `email_verified_at` | timestamptz | yes | null | Set by Google verification or email flow |
| `password_hash` | text | yes | null | argon2id; null for Google-only accounts until they set one |
| `password_set_at` | timestamptz | yes | null | |
| `must_change_password` | bool | no | `false` | true for admin-created restaurant/supplier accounts |
| `session_epoch` | int | no | `0` | Increment to revoke every access token instantly |
| `locale` | text | no | `'ar'` | `CHECK (locale IN ('ar','en'))` |
| `avatar_media_id` | uuid | yes | null | → `media_assets` |
| `restaurant_id` | uuid | yes | null | → `restaurants`; set only for RESTAURANT staff |
| `supplier_id` | uuid | yes | null | → `suppliers`; set only for SUPPLIER staff |
| `terms_accepted_at` | timestamptz | yes | null | Required for self-serve freelancer signup |
| `terms_version` | text | yes | null | |
| `last_login_at` | timestamptz | yes | null | |
| `created_by_admin_id` | uuid | yes | null | → `users` (who created the account) |
| `created_at` / `updated_at` | timestamptz | no | `now()` | |

```sql
-- A RESTAURANT login may be inserted before its restaurant row is linked,
-- so the constraint forbids the *wrong* tenant column rather than requiring one.
ALTER TABLE users ADD CONSTRAINT users_tenant_shape CHECK (
  (account_type = 'SUPPLIER' AND restaurant_id IS NULL)
  OR (account_type = 'RESTAURANT' AND supplier_id IS NULL)
  OR (account_type IN ('FREELANCER','ADMIN') AND restaurant_id IS NULL AND supplier_id IS NULL)
);
CREATE UNIQUE INDEX users_phone_uq ON users (phone) WHERE phone IS NOT NULL;
CREATE UNIQUE INDEX users_email_uq ON users (email) WHERE email IS NOT NULL;
CREATE INDEX users_type_status_idx ON users (account_type, status);
```

### 5.2 `user_identities` — Google / Apple login

Keeps the "ربط الحساب بإيميل جوجل" contract explicit: an identity is unique per provider uid, and a verified provider email is attached to exactly one user.

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `user_id` | uuid | no | → `users` `ON DELETE CASCADE` |
| `provider` | `auth_provider` | no | |
| `provider_uid` | text | no | Google `sub` — `UNIQUE (provider, provider_uid)` `-- DB rule` |
| `email` | citext | yes | Email as returned by the provider |
| `email_verified` | bool | no | From the ID token |
| `linked_at` | timestamptz | no | |
| `last_used_at` | timestamptz | yes | |

Linking rule (service + DB): look up by `provider_uid`; if absent, look up `users.email` and link; only otherwise create a new FREELANCER. Two users can never hold the same verified Google email — `UNIQUE (provider, email) WHERE email IS NOT NULL`.

### 5.3 Sessions & devices

| `user_sessions` | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK; a session = one login |
| `user_id` | uuid | no | → `users` |
| `device_id` | uuid | yes | → `devices` |
| `ip` | inet | yes | |
| `user_agent` | text | yes | |
| `started_at` | timestamptz | no | |
| `last_seen_at` | timestamptz | no | |
| `revoked_at` | timestamptz | yes | |
| `revoked_reason` | text | yes | `LOGOUT`, `ADMIN`, `TOKEN_REUSE`, `PASSWORD_CHANGE` |

| `refresh_tokens` | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `session_id` | uuid | no | → `user_sessions` |
| `token_hash` | bytea | no | `UNIQUE`; SHA-256 of the raw token |
| `family_id` | uuid | no | Rotation family |
| `issued_at` / `expires_at` | timestamptz | no | 30-day absolute, rotated every use |
| `used_at` | timestamptz | yes | Reuse ⇒ revoke whole `family_id` |
| `revoked_at` | timestamptz | yes | |

| `devices` | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `user_id` | uuid | no | → `users` |
| `device_key` | text | no | Client UUID; `UNIQUE (user_id, device_key)` |
| `platform` | text | no | `android` / `ios` / `web` |
| `model` / `app_version` | text | yes | |
| `push_token` | text | yes | FCM token, rotated in place |
| `last_seen_at` | timestamptz | no | |
| `revoked_at` | timestamptz | yes | |

### 5.4 `password_resets`

`id`, `user_id`, `token_hash bytea UNIQUE`, `expires_at` (30 min), `consumed_at`, `requested_ip inet`, `created_at`. Index on `(user_id, created_at DESC)`.

### 5.5 `audit_logs` (activity log — §7 of the spec)

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | bigserial | no | PK, monotonic |
| `actor_user_id` | uuid | yes | null for system jobs |
| `actor_type` | text | no | `USER`, `ADMIN`, `SYSTEM` |
| `action` | text | no | e.g. `job.update`, `product.price_change`, `application.status_change`, `account.activate`, `supplier.category_change` |
| `subject_type` | text | no | `JOB`, `PRODUCT`, `APPLICATION`, `USER`, `SUPPLIER`, `RESTAURANT`, `SUBSCRIPTION` |
| `subject_id` | uuid | yes | |
| `tenant_kind` | text | yes | `RESTAURANT` / `SUPPLIER` |
| `tenant_id` | uuid | yes | |
| `diff` | jsonb | yes | `{"before":{…},"after":{…}}` for edited fields |
| `ip` | inet | yes | |
| `request_id` | text | yes | Correlation id from the API |
| `occurred_at` | timestamptz | no | `now()` |

No `UPDATE`/`DELETE` grants; a monthly partition by `occurred_at` keeps it cheap. Index `(subject_type, subject_id, occurred_at DESC)` and `(tenant_kind, tenant_id, occurred_at DESC)`.

---

## 6. Freelancer (self-registered)

### 6.1 `freelancer_profiles`

Created automatically with the account; the app fills it in (My Profile).

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `user_id` | uuid | no | `UNIQUE` → `users` |
| `full_name` | text | no | Snapshot taken from `users.full_name` at apply time if edited here |
| `phone` | text | no | Mirrors `users.phone` |
| `email` | citext | yes | Mirrors `users.email` |
| `date_of_birth` | date | yes | |
| `age` | — | computed | Not stored: `age()` is STABLE, so the API returns `date_part('year', age(date_of_birth))` in the DTO and the restaurant always sees a correct age |
| `governorate_id` | uuid | yes | → `governorates` |
| `city_id` | uuid | yes | → `cities` |
| `address_line` | text | yes | محل الإقامة |
| `education_level` | text | yes | مؤهل دراسي |
| `education_field` | text | yes | |
| `years_experience` | numeric(4,1) | yes | `CHECK (years_experience >= 0)` |
| `skills_text` | text | yes | Free-text skills for the printable profile |
| `bio` | text | yes | خبرات سابقة مختصرة |
| `expected_salary_minor` | bigint | yes | |
| `preferred_work_types` | `work_type[]` | yes | |
| `availability` | text | yes | `IMMEDIATE`, `TWO_WEEKS`, `MONTH` |
| `contactable_on_apply` | bool | no | `false` → phone stays masked until `CONTACTED` |
| `cv_media_id` | uuid | yes | Latest CV → `media_assets` |
| `completeness_pct` | int | no | 0–100, recomputed on write |
| `created_at` / `updated_at` | timestamptz | no | |

### 6.2 Child tables

| Table | Columns | Rules |
|---|---|---|
| `freelancer_skills` | `id`, `freelancer_id`, `skill_id`, `level smallint?` (1–5) | `UNIQUE (freelancer_id, skill_id)` |
| `skills` | `id`, `name_ar`, `name_en`, `slug UNIQUE`, `category`, `is_active`, `sort_order` | Admin-editable lookup |
| `freelancer_experiences` | `id`, `freelancer_id`, `company`, `title`, `start_date`, `end_date?`, `is_current bool`, `description` | `CHECK (end_date IS NULL OR end_date >= start_date)`; one `is_current` per freelancer (partial unique index) |
| `freelancer_education` | `id`, `freelancer_id`, `level`, `institution`, `field_of_study`, `graduation_year` | `CHECK (graduation_year BETWEEN 1950 AND 2100)` |
| `freelancer_documents` | `id`, `freelancer_id`, `kind` (`CV`/`CERTIFICATE`/`ID`/`OTHER`), `media_id`, `label`, `is_default_cv bool` | `UNIQUE (freelancer_id) WHERE is_default_cv` |

---

## 7. Businesses

### 7.1 `restaurants`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `owner_user_id` | uuid | yes | → `users` (the login Admin created) |
| `trade_name` | text | no | الاسم التجاري |
| `legal_name` | text | yes | |
| `slug` | citext | no | `UNIQUE` |
| `description` | text | yes | |
| `logo_media_id` | uuid | yes | |
| `business_category_id` | uuid | yes | → `business_categories` (مطعم/كافيه/…) |
| `phone` | text | no | Public contact |
| `email` | citext | yes | |
| `address_line` | text | yes | |
| `governorate_id` / `city_id` | uuid | yes | |
| `geo` | point | yes | lat/lng for "nearby" later |
| `working_hours` | jsonb | yes | `{"sat":[["09:00","23:00"]], …}` |
| `verified_at` | timestamptz | yes | |
| `status` | `account_status` | no | Mirrors the owner account so the directory can hide suspended tenants |
| `created_by_admin_id` | uuid | yes | |
| `created_at` / `updated_at` | timestamptz | no | |

| `restaurant_branches` | Type | Notes |
|---|---|---|
| `id`, `restaurant_id`, `name`, `phone`, `address_line`, `city_id`, `geo`, `working_hours jsonb`, `is_primary bool`, `is_active bool` | | One `is_primary` per restaurant (partial unique index) |

### 7.2 `suppliers`

Supplier fields follow the spec's *My Profile* screen exactly.

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `owner_user_id` | uuid | yes | → `users` |
| `legal_name` / `trade_name` | text | no | اسم الشركة / الاسم التجاري |
| `contact_name` | text | no | اسم المسؤول |
| `slug` | citext | no | `UNIQUE` |
| `description` | text | yes | |
| `logo_media_id` | uuid | yes | شعار النشاط |
| `primary_category_id` | uuid | no | → `supplier_categories` — **Admin only** (`trg_supplier_category_admin_only`) |
| `supply_field` | text | yes | وصف حر لمجال التوريد |
| `phone` | text | no | رقم أساسي |
| `phone_secondary` | text | yes | رقم إضافي |
| `whatsapp` | text | yes | يُستخدم في زر واتساب داخل دليل الموردين |
| `email` | citext | yes | |
| `address_line` | text | yes | |
| `governorate_id` / `city_id` | uuid | yes | المحافظة / المنطقة |
| `geo` | point | yes | |
| `working_hours` | jsonb | yes | مواعيد العمل |
| `is_featured` | bool | no | `false` |
| `status` | `account_status` | no | Admin activates/suspends |
| `verified_at` | timestamptz | yes | |
| `created_by_admin_id` | uuid | yes | |
| `created_at` / `updated_at` | timestamptz | no | |

| Table | Columns | Rules |
|---|---|---|
| `supplier_category_links` | `supplier_id`, `supplier_category_id` | `PRIMARY KEY (supplier_id, supplier_category_id)`; secondary categories beyond `primary_category_id` |
| `supplier_coverage_areas` | `supplier_id`, `city_id` | `PRIMARY KEY (supplier_id, city_id)` — مناطق التوصيل |

### 7.3 Lookups

| `supplier_categories` | Type | Notes |
|---|---|---|
| `id`, `name_ar`, `name_en`, `slug UNIQUE`, `description`, `icon`, `image_media_id`, `sort_order`, `is_active` | | Seeded with الورقيات / مواد الحلويات والمخبوزات / المواد الغذائية / مواد المشروبات; admin adds new ones without a deploy (spec: "القرار الأهم") |

`business_categories` — same shape with `audience` (`RESTAURANT`), used by `restaurants.business_category_id`.

`job_categories` — `id`, `name_ar`, `name_en`, `slug UNIQUE`, `icon`, `sort_order`, `is_active`; admin-editable so a new job type needs no release.

`governorates` (`id`, `name_ar`, `name_en`, `slug UNIQUE`, `is_active`) → `cities` (`id`, `governorate_id`, `name_ar`, `name_en`, `slug`, `lat`, `lng`, `is_active`), `UNIQUE (governorate_id, slug)`.

---

## 8. Recruitment

### 8.1 `job_posts`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `restaurant_id` | uuid | no | → `restaurants`, tenant scope for every query |
| `branch_id` | uuid | yes | → `restaurant_branches` |
| `category_id` | uuid | yes | → `job_categories` |
| `title` | text | no | **إجباري**; `CHECK (length(btrim(title)) >= 3)` |
| `description` | text | no | **إجباري** |
| `requirements` | text | no | **إجباري** — متطلبات الوظيفة |
| `responsibilities` | text | yes | |
| `work_type` | `work_type` | no | **إجباري** — Full Time / Part Time / Shift Based |
| `shift_details` | text | yes | Only meaningful for `SHIFT_BASED` |
| `working_hours` | text | yes | ساعات العمل (نص حر: "10 ص – 6 م") |
| `min_experience_years` | numeric(4,1) | yes | سنوات الخبرة |
| `min_age` / `max_age` | smallint | yes | `CHECK (min_age BETWEEN 16 AND 70)`, `CHECK (max_age >= min_age)` |
| `salary_type` | `salary_type` | no | Fixed / Negotiable / Based on experience |
| `salary_min_minor` / `salary_max_minor` | bigint | yes | `CHECK (salary_max_minor >= salary_min_minor)`; required when `salary_type='FIXED'` (see CHECK below) |
| `salary_period` | `salary_period` | no | `'MONTHLY'` |
| `currency` | char(3) | no | `'EGP'` |
| `vacancies` | smallint | no | **إجباري**; `CHECK (vacancies > 0)` |
| `contact_number` | text | yes | رقم التواصل (اختياري) |
| `governorate_id` / `city_id` | uuid | no/yes | `governorate_id` إجباري، `city_id` أدق |
| `work_location` | text | no | **إجباري** — مكان العمل كما يكتبه المطعم |
| `geo` | point | yes | |
| `required_documents` | text[] | yes | For the freelancer profile checklist |
| `status` | `job_status` | no | `'DRAFT'` |
| `applications_count` | int | no | `0` — maintained by trigger, denormalised for lists |
| `published_at` | timestamptz | yes | Set on first publish |
| `closed_at` | timestamptz | yes | |
| `archived_at` | timestamptz | yes | "Delete" = archive |
| `expires_at` | timestamptz | yes | Optional auto-expiry |
| `views_count` | int | no | `0` |
| `created_by_user_id` | uuid | no | |
| `created_at` / `updated_at` | timestamptz | no | |

```sql
-- Salary coherence: a fixed salary must have at least a lower bound.
ALTER TABLE job_posts ADD CONSTRAINT job_salary_shape CHECK (
  (salary_type = 'FIXED'         AND salary_min_minor IS NOT NULL)
  OR (salary_type IN ('NEGOTIABLE','BASED_ON_EXPERIENCE')
       AND salary_min_minor IS NULL AND salary_max_minor IS NULL)
);
-- Published jobs must be complete.
ALTER TABLE job_posts ADD CONSTRAINT job_publish_complete CHECK (
  status <> 'PUBLISHED' OR (published_at IS NOT NULL AND vacancies > 0)
);
```

**Edit lock (spec §"قواعد تعديل الوظائف").** Once the first application arrives, the fields that applicants were shown become immutable; status/close/archive stay allowed.

```sql
CREATE OR REPLACE FUNCTION job_posts_guard_update() RETURNS trigger AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM job_applications WHERE job_post_id = NEW.id) THEN
    IF (NEW.title, NEW.description, NEW.requirements, NEW.work_type,
        NEW.salary_type, NEW.salary_min_minor, NEW.salary_max_minor,
        NEW.min_age, NEW.max_age, NEW.min_experience_years,
        NEW.vacancies, NEW.work_location, NEW.governorate_id)
       IS DISTINCT FROM
       (OLD.title, OLD.description, OLD.requirements, OLD.work_type,
        OLD.salary_type, OLD.salary_min_minor, OLD.salary_max_minor,
        OLD.min_age, OLD.max_age, OLD.min_experience_years,
        OLD.vacancies, OLD.work_location, OLD.governorate_id)
    THEN
      RAISE EXCEPTION 'JOB_LOCKED_AFTER_APPLICATIONS' USING ERRCODE = 'P0001';
    END IF;
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;

CREATE TRIGGER trg_job_posts_guard BEFORE UPDATE ON job_posts
  FOR EACH ROW EXECUTE FUNCTION job_posts_guard_update();
```

Trigger `trg_job_posts_applications_count` keeps `applications_count` in sync (insert/delete on `job_applications`). Allowed transitions are enforced by `trg_job_status_transition`:

```
DRAFT → PUBLISHED | ARCHIVED
PUBLISHED → CLOSED | EXPIRED | ARCHIVED
CLOSED → PUBLISHED (re-open) | ARCHIVED
EXPIRED → PUBLISHED | ARCHIVED
ARCHIVED → (terminal)
```

### 8.2 `job_post_skills`

`job_post_id`, `skill_id`, `is_required bool DEFAULT true`; `PRIMARY KEY (job_post_id, skill_id)`.

### 8.3 `job_applications`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `job_post_id` | uuid | no | → `job_posts` |
| `restaurant_id` | uuid | no | Denormalised tenant scope; `-- DB rule` trigger asserts it equals `job_posts.restaurant_id` |
| `freelancer_id` | uuid | no | → `freelancer_profiles` |
| `status` | `application_status` | no | `'NEW'` |
| `cover_note` | text | yes | |
| `cv_media_id` | uuid | yes | CV at apply time |
| `profile_snapshot` | jsonb | no | Name, phone, age, city, education, experience, skills **as shown when applying** — later profile edits never rewrite history |
| `applied_at` | timestamptz | no | `now()` |
| `status_changed_at` | timestamptz | no | |
| `status_changed_by` | uuid | yes | → `users` (restaurant staff or admin) |
| `rejection_reason` | text | yes | |
| `withdrawn_at` | timestamptz | yes | |
| `idempotency_key` | text | yes | `UNIQUE (freelancer_id, idempotency_key)` |

```sql
CREATE UNIQUE INDEX job_applications_once
  ON job_applications (job_post_id, freelancer_id);   -- applies once, ever
CREATE INDEX job_applications_job_status_idx
  ON job_applications (job_post_id, status, applied_at DESC);
CREATE INDEX job_applications_tenant_inbox_idx
  ON job_applications (restaurant_id, status, applied_at DESC);
CREATE INDEX job_applications_freelancer_idx
  ON job_applications (freelancer_id, applied_at DESC);
```

Transitions (`trg_application_status_transition`, which also writes `application_status_history`):

```
NEW → UNDER_REVIEW | CONTACTED | ACCEPTED | REJECTED
UNDER_REVIEW → CONTACTED | ACCEPTED | REJECTED
CONTACTED → ACCEPTED | REJECTED
NEW | UNDER_REVIEW | CONTACTED → WITHDRAWN   (freelancer only)
ACCEPTED | REJECTED | WITHDRAWN → terminal
```

Only restaurant staff of `restaurant_id` (or an admin) may change status; only the owning freelancer may withdraw.

### 8.4 `application_status_history`

`id`, `application_id`, `from_status`, `to_status`, `actor_user_id?`, `actor_type` (`FREELANCER`/`RESTAURANT`/`ADMIN`/`SYSTEM`), `reason`, `occurred_at`. Append-only, written by trigger so history can never lag the current status.

### 8.5 `applicant_notes` (internal)

`id`, `application_id`, `author_user_id`, `body`, `created_at`. Immutable; edits create a new note.

### 8.6 `saved_jobs`

`saved` (المحفوظة tab): `freelancer_id`, `job_post_id`, `saved_at`; `PRIMARY KEY (freelancer_id, job_post_id)`.

---

## 9. Supplier catalogue

### 9.1 `products`

| Column | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `supplier_id` | uuid | no | → `suppliers` |
| `category_id` | uuid | yes | → `product_categories` |
| `name` | text | no | اسم المنتج |
| `description` | text | yes | |
| `unit` | `price_unit` | no | وحدة البيع |
| `price_minor` | bigint | yes | `CHECK (price_minor > 0)` — "أسعار أرقام صحيحة موجبة" |
| `currency` | char(3) | no | `'EGP'` |
| `availability` | `availability` | no | `'AVAILABLE'` |
| `status` | `product_status` | no | `'ACTIVE'`; `HIDDEN` = إيقاف العرض |
| `source` | text | no | `'MANUAL'` / `'EXCEL'` — where the last write came from |
| `price_updated_at` | timestamptz | no | يُعرض للمطعم كـ"تاريخ آخر تحديث للأسعار" |
| `views_count` | int | no | `0` |
| `deleted_at` | timestamptz | yes | Soft delete keeps history |
| `created_at` / `updated_at` | timestamptz | no | |
| `search_doc` | tsvector | generated | `to_tsvector('simple', name || ' ' || coalesce(description,''))` |

```sql
CREATE INDEX products_search_trgm ON products USING gin (name gin_trgm_ops);
CREATE INDEX products_search_doc   ON products USING gin (search_doc);
CREATE INDEX products_supplier_idx ON products (supplier_id, status, updated_at DESC);
CREATE INDEX products_directory_idx ON products (status, category_id, price_minor)
  WHERE deleted_at IS NULL;
```

### 9.2 `product_categories`

`id`, `parent_id?`, `name_ar`, `name_en`, `slug UNIQUE`, `icon`, `sort_order`, `is_active`.

### 9.3 `product_images`

`id`, `product_id`, `media_id`, `sort_order`, `is_main bool`; one main image per product (partial unique index).

### 9.4 `product_price_history`

`id`, `product_id`, `old_price_minor`, `new_price_minor`, `changed_by_user_id`, `source` (`MANUAL`/`EXCEL`/`ADMIN`), `changed_at`. Written by trigger on price change — the "سجل التغييرات" the spec requires.

### 9.5 Excel import — `product_import_batches` / `product_import_rows`

Two phases so nothing is written before the supplier confirms (spec: "لا يتم تحديث البيانات قبل تأكيد المورد").

| `product_import_batches` | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `supplier_id` | uuid | no | → `suppliers` |
| `file_media_id` | uuid | no | → `media_assets` (xlsx, ≤ 5 MB, ≤ 2000 rows) |
| `file_name` | text | no | |
| `status` | `import_status` | no | `'UPLOADED'` |
| `total_rows` | int | no | `0` |
| `insert_count` / `update_count` / `error_count` | int | no | `0` — filled at `PARSED` |
| `parse_errors` | jsonb | yes | Batch-level failures (wrong headers, unreadable sheet) |
| `uploaded_by_user_id` | uuid | no | |
| `parsed_at` / `confirmed_at` | timestamptz | yes | |
| `created_at` | timestamptz | no | |

| `product_import_rows` | Type | Null | Notes |
|---|---|---|---|
| `id` | bigserial | no | PK |
| `batch_id` | uuid | no | → `product_import_batches` `ON DELETE CASCADE` |
| `row_number` | int | no | Excel row (header = row 1); `UNIQUE (batch_id, row_number)` |
| `raw_row` | jsonb | no | Exactly as read, so errors are reproducible |
| `action` | `import_action` | yes | `INSERT` / `UPDATE` / `SKIP` |
| `matched_product_id` | uuid | yes | → `products` (matched on `(supplier_id, lower(name), unit)`) |
| `parsed_name` / `parsed_description` | text | yes | |
| `parsed_category` | text | yes | Resolved to `product_categories.slug`; unknown ⇒ warning, product created uncategorised |
| `parsed_unit` | `price_unit` | yes | |
| `parsed_price_minor` | bigint | yes | |
| `parsed_availability` | `availability` | yes | |
| `errors` | jsonb | yes | `[{"field":"price","code":"PRICE_NOT_POSITIVE","message_ar":"…"}]` |
| `is_valid` | bool | generated | `errors IS NULL` |

Confirm is one transaction: `BEGIN; SELECT … FROM product_import_rows WHERE batch_id = $1 FOR UPDATE;` insert/update products (writing `source='EXCEL'`, `price_updated_at=now()`), set batch `CONFIRMED`, commit. Rows with errors are skipped and reported; **products absent from the file are never deleted** (spec rule). A re-upload of the same file is a new batch, so the audit trail survives.

---

## 10. Billing

| `subscription_plans` | Type | Notes |
|---|---|---|
| `id`, `code UNIQUE`, `audience` (`RESTAURANT`/`SUPPLIER`), `name_ar`, `name_en`, `price_minor`, `currency`, `duration_days`, `is_active`, `sort_order`, `marketing_features jsonb` | | Admin edits price/duration; existing subscriptions keep their snapshot |

| `plan_features` | `plan_id`, `feature_key`, `value_json` | `UNIQUE (plan_id, feature_key)`; keys like `jobPosts.max`, `products.max`, `analytics.advanced` |

| `subscriptions` | Type | Null | Notes |
|---|---|---|---|
| `id` | uuid | no | PK |
| `restaurant_id` / `supplier_id` | uuid | yes | Exactly one (`CHECK`), the tenant |
| `plan_id` | uuid | no | |
| `status` | `subscription_status` | no | |
| `starts_at` / `expires_at` | timestamptz | no | |
| `price_minor_snapshot` | bigint | no | Price at purchase |
| `duration_days_snapshot` | int | no | |
| `cancelled_at` | timestamptz | yes | |
| `assigned_by_admin_id` | uuid | yes | |
| `created_at` / `updated_at` | timestamptz | no | |

```sql
-- One live subscription per tenant, enforced by the database.
CREATE UNIQUE INDEX subscriptions_one_live ON subscriptions
  ((COALESCE(restaurant_id, supplier_id)))
  WHERE status IN ('TRIAL','ACTIVE','GRACE');
```

| `payment_requests` | Type | Notes |
|---|---|---|
| `id`, tenant columns, `plan_id`, `amount_minor`, `currency`, `method`, `reference`, `status` (`PENDING`), `submitted_by_user_id`, `reviewed_by_admin_id?`, `reviewed_at?`, `decision_reason?`, `subscription_id?`, `idempotency_key`, timestamps | | Partial unique indexes `(restaurant_id, idempotency_key)` and `(supplier_id, idempotency_key)` where the key is not null |

`payment_request_events` — `id`, `payment_request_id`, `from_status`, `to_status`, `actor_user_id?`, `note`, `occurred_at` (append-only).
`payment_proofs` — `id`, `payment_request_id`, `media_id`, `uploaded_at` (private bucket).

Transitions: `PENDING → UNDER_REVIEW → APPROVED | REJECTED`, `PENDING → CANCELLED`, `PENDING → EXPIRED` after 14 days; approval creates/extends the subscription in the same transaction.

---

## 11. Platform

| `media_assets` | Type | Notes |
|---|---|---|
| `id`, `owner_user_id?`, `purpose` (`media_purpose`), `bucket` (`private`/`public`), `storage_key UNIQUE`, `content_type`, `size_bytes`, `checksum`, `scan_status`, `width`, `height`, `is_public`, `created_at` | | CVs, ID scans and payment proofs are `private` + short-lived signed URLs only |

| `notifications` | Type | Notes |
|---|---|---|
| `id`, `user_id`, `category` (`APPLICATION`/`JOB`/`PRODUCT`/`SUBSCRIPTION`/`SYSTEM`), `type`, `title_ar`, `title_en`, `body_ar`, `body_en`, `route_key`, `route_params jsonb`, `subject_type`, `subject_id`, `read_at`, `created_at` | | Fan-out is one row per user (spec's 5 notification triggers map to `type` values: `APPLICATION_NEW`, `APPLICATION_STATUS`, `JOB_PUBLISHED`, `PRODUCT_PRICE_CHANGED`, `SUBSCRIPTION_EXPIRING`) |

`notification_preferences` — `user_id`, `category`, `push_enabled`, `in_app_enabled`; `PRIMARY KEY (user_id, category)`.

`analytics_events` — `id bigserial`, `event_name`, `actor_user_id?`, `actor_type`, `restaurant_id?`, `supplier_id?`, `subject_type`, `subject_id`, `properties jsonb`, `dedupe_bucket`, `occurred_at`; index `(event_name, occurred_at DESC)`.

`analytics_daily_rollups` — `date`, `tenant_kind`, `tenant_id`, `subject_type`, `subject_id`, `metric`, `value`; `UNIQUE (date, tenant_kind, tenant_id, subject_type, subject_id, metric)`. Feeds the admin Reports screen (most-applied jobs, most-hiring restaurants, most-viewed products, growth, revenue).

`app_config` — `key UNIQUE`, `value_json`, `description`, `updated_by`, `updated_at` (module flags, Excel limits, payment instructions).

**Deliberately absent:** `carts`, `orders`, `order_items`, `payments_for_products`. The directory is a price catalogue; trade happens off-platform in v1.

---

## 12. Business rules → where they live

| Rule (from the spec) | Enforced by |
|---|---|
| إنشاء حساب المطعم / المورد: Admin فقط | `POST /admin/*` behind `admin_role`; no public signup route for those types |
| تسجيل Freelancer متاح من التطبيق | `POST /auth/freelancer/register` (ACTIVE immediately) |
| نشر الوظائف: المطعم فقط | `roles:job.write` + `job_posts.restaurant_id` RLS |
| التقديم: Freelancer فقط | `job_applications.freelancer_id` RLS + unique `(job_post_id, freelancer_id)` |
| تعديل الوظيفة بعد وجود متقدمين | trigger `job_posts_guard_update` → `JOB_LOCKED_AFTER_APPLICATIONS` |
| حذف الوظيفة = أرشفة | `job_status.ARCHIVED` + `archived_at`; no `DELETE` grant |
| تعديل أسعار المنتجات: المورد أو Admin | RLS on `products` + `product_price_history` |
| تعديل فئة المورد: Admin فقط | trigger `trg_supplier_category_admin_only` (checks `current_setting('app.actor_type')`) |
| عرض بيانات الموردين: المطاعم المسجلة | RLS policy `authenticated_restaurant` on `suppliers` / `products` |
| تحديث المنتجات يدويًا أو Excel | `products.source` + `product_import_batches` |
| حالة المتقدم مستقلة لكل وظيفة | status column lives on `job_applications`, not on the freelancer |
| منع التقديم مرتين | unique index `job_applications_once` |

### Delta vs earlier drafts

| Was | Now | Why |
|---|---|---|
| `SUBMITTED → UNDER_REVIEW → SHORTLISTED → INTERVIEW_SCHEDULED → ACCEPTED/REJECTED` | `NEW → UNDER_REVIEW → CONTACTED → ACCEPTED/REJECTED` (+`WITHDRAWN`) | The approved product spec defines exactly five states; "Contacted" replaces "shortlisted/interview" as one human step so the restaurant UI stays 5 buttons wide |
| `interview` table | removed from v1 | Not in the approved spec; can return as an additive table without touching `job_applications` |
| `business_members` | folded into `users.restaurant_id` / `users.supplier_id` | One login per business in v1; multi-staff is an additive `business_members` table later |
| `products.contact_for_price` | removed | `salary/salary_type`-style pricing on products is out of scope; every product has a numeric price |
| `invoices`, `payment_requests.plan_id` nullable | unchanged | Kept from the billing design |

Docs **02**, **06** and **08** were updated to this vocabulary (`NEW` / `CONTACTED`). The two interview examples left in 02 and 08 belong to the optional interview extension described above and are not part of v1.

---

## 13. Indexes for the queries that actually run

| Query | Index |
|---|---|
| Freelancer job feed (published, newest) | `job_posts (status, published_at DESC)` partial `WHERE status='PUBLISHED'` |
| Feed filtered by city / work type / salary | `job_posts (city_id, work_type, salary_min_minor)` partial `WHERE status='PUBLISHED'` |
| Job search by title | `gin (title gin_trgm_ops)` + `search_doc` tsvector |
| Restaurant's jobs (My Jobs) | `job_posts (restaurant_id, status, created_at DESC)` |
| Applicants of one job | `job_applications (job_post_id, status, applied_at DESC)` |
| Restaurant applicant inbox | `job_applications (restaurant_id, status, applied_at DESC)` |
| Freelancer's applications | `job_applications (freelancer_id, applied_at DESC)` |
| Directory: suppliers in category | `suppliers (primary_category_id, status)` |
| Supplier products management | `products (supplier_id, status, updated_at DESC)` |
| Product search + price sort | `products_search_trgm`, `products_directory_idx` |
| Import preview | `product_import_rows (batch_id, row_number)` |
| Admin payment queue | `payment_requests (status, created_at)` partial `WHERE status IN ('PENDING','UNDER_REVIEW')` |
| Subscription expiry job | `subscriptions (expires_at) WHERE status IN ('ACTIVE','TRIAL','GRACE')` |
| Notification inbox | `notifications (user_id, read_at, created_at DESC)` |
| Audit drill-down | `audit_logs (subject_type, subject_id, occurred_at DESC)` |

---

## 14. Row-Level Security

Enabled + forced on: `job_posts`, `job_applications`, `application_status_history`, `applicant_notes`, `saved_jobs`, `products`, `product_images`, `product_import_batches`, `product_import_rows`, `supplier_coverage_areas`, `subscriptions`, `payment_requests`, `notifications`, `media_assets`, `audit_logs` (read-only).

```sql
ALTER TABLE job_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE job_applications FORCE ROW LEVEL SECURITY;

CREATE POLICY app_restaurant_scope ON job_applications
  FOR ALL USING (restaurant_id = current_setting('app.restaurant_id', true)::uuid);

CREATE POLICY app_freelancer_own ON job_applications
  FOR SELECT USING (freelancer_id = current_setting('app.freelancer_id', true)::uuid);
```

The API sets `app.user_id`, `app.restaurant_id`, `app.supplier_id`, `app.actor_type` with `SET LOCAL` inside its transaction wrapper. The admin role is `BYPASSRLS`, used only by `modules/admin`, and every admin write also lands in `audit_logs`.

---

## 15. Seed data

- 27 governorates + cities, `Tanta` as the demo default.
- `supplier_categories`: الورقيات · مواد الحلويات والمخبوزات · المواد الغذائية · مواد المشروبات (+2 inactive samples to prove the "add a category without a deploy" claim).
- ~40 `product_categories`, ~40 `job_categories`, ~200 `skills`, restaurant `business_categories`.
- 3 plans per audience with feature rows matching [09-subscriptions-and-payments.md](09-subscriptions-and-payments.md).
- Demo: 1 admin per role, 2 restaurants (+branches), 2 suppliers (+30 products each, one imported via Excel), 6 freelancers, 20 job posts across statuses, 30 applications spanning all five statuses so every badge and filter has data.

Seeds are versioned code (`prisma/seed.ts` or SQL), never manual inserts.
