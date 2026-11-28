// Renders each new screen with fixture data so the UI layer is verified without
// depending on a browser or a live API.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:marketplace_mobile/features/freelancer/applications/applications_screen.dart';
import 'package:marketplace_mobile/features/freelancer/jobs/job_detail_screen.dart';
import 'package:marketplace_mobile/features/freelancer/jobs/jobs_repository.dart';
import 'package:marketplace_mobile/features/freelancer/jobs/jobs_screen.dart';
import 'package:marketplace_mobile/features/freelancer/profile/freelancer_profile_repository.dart';
import 'package:marketplace_mobile/features/freelancer/profile/freelancer_profile_screen.dart';
import 'package:marketplace_mobile/features/restaurant/applicants/applicant_detail_screen.dart';
import 'package:marketplace_mobile/features/restaurant/applicants/applicants_repository.dart';
import 'package:marketplace_mobile/features/restaurant/applicants/applicants_screen.dart';
import 'package:marketplace_mobile/l10n/generated/app_localizations.dart';

const _job = JobSummary(
  id: 'job_1',
  title: 'باريستا',
  categoryId: 'jcat_fnb',
  categoryLabel: 'مطاعم ومقاهي',
  businessName: 'كافيه الأصيل',
  businessVerified: true,
  cityLabel: 'طنطا',
  employmentType: 'FULL_TIME',
  salaryMinMinor: 600000,
  salaryMaxMinor: 800000,
  salaryNegotiable: false,
  hasApplied: false,
);

Widget _app(Widget child, List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );

void main() {
  testWidgets('jobs screen lists jobs and categories', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const JobsScreen(), [
        jobsFeedProvider.overrideWith(
          (ref, query) async => const JobFeed(
            jobs: [_job],
            categories: [
              JobCategory(id: 'jcat_fnb', nameAr: 'مطاعم ومقاهي', nameEn: 'F&B'),
              JobCategory(id: 'jcat_kitchen', nameAr: 'مطبخ', nameEn: 'Kitchen'),
            ],
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('باريستا'), findsOneWidget);
    expect(find.text('مطاعم ومقاهي'), findsWidgets);
    expect(find.text('مطبخ'), findsOneWidget);
  });

  testWidgets('job detail shows info and the apply button', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const JobDetailScreen(jobId: 'job_1'), [
        jobDetailProvider.overrideWith(
          (ref, id) async => JobDetail(
            job: _job,
            description: 'نبحث عن باريستا محترف.',
            vacancies: 2,
            deadline: DateTime(2026, 12, 1),
            eligibility: const JobEligibility(hasCv: true, completenessPct: 85, minCompleteness: 60),
            applicationStatus: null,
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('باريستا'), findsOneWidget);
    expect(find.text('نبحث عن باريستا محترف.'), findsOneWidget);
    expect(find.text('تقديم على العمل'), findsOneWidget);
  });

  testWidgets('job detail blocks applying without a CV', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const JobDetailScreen(jobId: 'job_1'), [
        jobDetailProvider.overrideWith(
          (ref, id) async => JobDetail(
            job: _job,
            description: 'وصف',
            vacancies: 1,
            deadline: DateTime(2026, 12, 1),
            eligibility: const JobEligibility(hasCv: false, completenessPct: 45, minCompleteness: 60),
            applicationStatus: null,
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('ارفع سيرتك الذاتية أولاً لتتمكن من التقديم.'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull, reason: 'Apply must be disabled without a CV');
  });

  testWidgets('applying job shows the applied state instead of the button', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const JobDetailScreen(jobId: 'job_1'), [
        jobDetailProvider.overrideWith(
          (ref, id) async => JobDetail(
            job: _job,
            description: 'وصف',
            vacancies: 1,
            deadline: DateTime(2026, 12, 1),
            eligibility: const JobEligibility(hasCv: true, completenessPct: 85, minCompleteness: 60),
            applicationStatus: 'SUBMITTED',
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('تم التقديم على هذه الوظيفة'), findsOneWidget);
    expect(find.text('تقديم على العمل'), findsNothing);
  });

  testWidgets('my applications lists statuses', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const ApplicationsScreen(), [
        myApplicationsProvider.overrideWith(
          (ref) async => [
            MyApplication(
              id: 'app_1',
              status: 'SHORTLISTED',
              createdAt: DateTime(2026, 11, 1),
              jobTitle: 'باريستا',
              businessName: 'كافيه الأصيل',
            ),
          ],
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('باريستا'), findsOneWidget);
    expect(find.text('القائمة المختصرة'), findsOneWidget);
  });

  testWidgets('freelancer profile shows completeness and the CV prompt', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const FreelancerProfileScreen(), [
        freelancerProfileProvider.overrideWith(
          (ref) async => const FreelancerProfile(
            fullName: 'أحمد محمود',
            phone: '01000000001',
            email: 'ahmed@example.com',
            headline: 'باريستا',
            bio: '',
            cityId: 'cty_tanta',
            skills: ['تحضير القهوة'],
            experienceYears: 1,
            expectedSalaryMinor: null,
            availability: 'IMMEDIATE',
            employmentTypes: ['FULL_TIME'],
            completenessPct: 45,
            cv: null,
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('45%'), findsOneWidget);
    expect(find.text('رفع السيرة الذاتية'), findsOneWidget);
    expect(find.textContaining('لم ترفع سيرتك الذاتية'), findsOneWidget);
  });

  testWidgets('restaurant applicants screen lists the applicant', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const ApplicantsScreen(), [
        applicantsProvider.overrideWith(
          (ref) async => [
            ApplicantSummary(
              id: 'app_1',
              status: 'SUBMITTED',
              createdAt: DateTime(2026, 11, 1),
              fullName: 'أحمد محمود',
              headline: 'باريستا',
              experienceYears: 1,
              skills: const ['تحضير القهوة'],
              jobTitle: 'باريستا',
            ),
          ],
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحمد محمود'), findsOneWidget);
    expect(find.text('تم الإرسال'), findsOneWidget);
  });

  testWidgets('applicant detail exposes the CV action', (tester) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const ApplicantDetailScreen(applicationId: 'app_1'), [
        applicantDetailProvider.overrideWith(
          (ref, id) async => ApplicantDetail(
            id: 'app_1',
            status: 'SUBMITTED',
            coverNote: 'خبرة سنة في الباريستا.',
            createdAt: DateTime(2026, 11, 1),
            fullName: 'أحمد محمود',
            phone: '01000000001',
            email: 'ahmed@example.com',
            headline: 'باريستا',
            bio: 'شاب طموح.',
            skills: const ['تحضير القهوة'],
            experienceYears: 1,
            jobTitle: 'باريستا',
            cvPath: '/v1/restaurant/applications/app_1/cv',
          ),
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحمد محمود'), findsOneWidget);
    expect(find.text('فتح السيرة الذاتية'), findsOneWidget);
    expect(find.text('خبرة سنة في الباريستا.'), findsOneWidget);
  });
}
