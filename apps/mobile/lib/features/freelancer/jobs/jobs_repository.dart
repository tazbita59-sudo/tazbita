import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

class JobCategory {
  const JobCategory({required this.id, required this.nameAr, required this.nameEn});

  factory JobCategory.fromJson(Map<String, dynamic> json) => JobCategory(
        id: json['id'] as String,
        nameAr: json['nameAr'] as String? ?? '',
        nameEn: json['nameEn'] as String? ?? '',
      );

  final String id;
  final String nameAr;
  final String nameEn;

  String label(bool isArabic) => isArabic ? nameAr : nameEn;
}

class JobSummary {
  const JobSummary({
    required this.id,
    required this.title,
    required this.categoryLabel,
    required this.categoryId,
    required this.businessName,
    required this.businessVerified,
    required this.cityLabel,
    required this.employmentType,
    required this.salaryMinMinor,
    required this.salaryMaxMinor,
    required this.salaryNegotiable,
    required this.hasApplied,
  });

  factory JobSummary.fromJson(Map<String, dynamic> json, {bool isArabic = true}) {
    final business = json['business'] as Map<String, dynamic>? ?? const {};
    final salary = json['salary'] as Map<String, dynamic>? ?? const {};
    final category = json['category'] as Map<String, dynamic>? ?? const {};
    final city = json['city'] as Map<String, dynamic>? ?? const {};
    return JobSummary(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      categoryId: category['id'] as String? ?? '',
      categoryLabel: (isArabic ? category['nameAr'] : category['nameEn']) as String? ?? '',
      businessName: business['name'] as String? ?? '',
      businessVerified: business['verified'] as bool? ?? false,
      cityLabel: (isArabic ? city['nameAr'] : city['nameEn']) as String? ?? '',
      employmentType: json['employmentType'] as String? ?? '',
      salaryMinMinor: (salary['amountMinor'] as num?)?.toInt() ?? 0,
      salaryMaxMinor: (salary['maxMinor'] as num?)?.toInt() ?? 0,
      salaryNegotiable: salary['negotiable'] as bool? ?? false,
      hasApplied: json['hasApplied'] as bool? ?? false,
    );
  }

  final String id;
  final String title;
  final String categoryId;
  final String categoryLabel;
  final String businessName;
  final bool businessVerified;
  final String cityLabel;
  final String employmentType;
  final int salaryMinMinor;
  final int salaryMaxMinor;
  final bool salaryNegotiable;
  final bool hasApplied;
}

class JobFeed {
  const JobFeed({required this.jobs, required this.categories});

  final List<JobSummary> jobs;
  final List<JobCategory> categories;
}

class JobEligibility {
  const JobEligibility({
    required this.hasCv,
    required this.completenessPct,
    required this.minCompleteness,
    this.hasAvatar = false,
  });

  factory JobEligibility.fromJson(Map<String, dynamic> json) => JobEligibility(
        hasCv: json['hasCv'] as bool? ?? false,
        hasAvatar: json['hasAvatar'] as bool? ?? false,
        completenessPct: (json['completenessPct'] as num?)?.toInt() ?? 0,
        minCompleteness: (json['minCompleteness'] as num?)?.toInt() ?? 60,
      );

  final bool hasCv;

  /// A photo is mandatory server-side too, so the button stays disabled here.
  final bool hasAvatar;
  final int completenessPct;
  final int minCompleteness;

  bool get canApply => hasCv && hasAvatar && completenessPct >= minCompleteness;
}

class JobDetail {
  const JobDetail({
    required this.job,
    required this.description,
    required this.vacancies,
    required this.deadline,
    required this.eligibility,
    required this.applicationStatus,
  });

  factory JobDetail.fromJson(Map<String, dynamic> json, {bool isArabic = true}) {
    final application = json['application'] as Map<String, dynamic>?;
    return JobDetail(
      job: JobSummary.fromJson(json, isArabic: isArabic),
      description: json['description'] as String? ?? '',
      vacancies: (json['vacancies'] as num?)?.toInt() ?? 1,
      deadline: DateTime.tryParse(json['deadline'] as String? ?? '') ?? DateTime.now(),
      eligibility: JobEligibility.fromJson(
        json['eligibility'] as Map<String, dynamic>? ?? const {},
      ),
      applicationStatus: application?['status'] as String?,
    );
  }

  final JobSummary job;
  final String description;
  final int vacancies;
  final DateTime deadline;
  final JobEligibility eligibility;
  final String? applicationStatus;
}

class MyApplication {
  const MyApplication({
    required this.id,
    required this.status,
    required this.createdAt,
    required this.jobTitle,
    required this.businessName,
  });

  factory MyApplication.fromJson(Map<String, dynamic> json) {
    final job = json['job'] as Map<String, dynamic>? ?? const {};
    return MyApplication(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'SUBMITTED',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      jobTitle: job['title'] as String? ?? '',
      businessName: job['businessName'] as String? ?? '',
    );
  }

  final String id;
  final String status;
  final DateTime createdAt;
  final String jobTitle;
  final String businessName;
}

class JobsRepository {
  JobsRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<JobFeed> feed({String? categoryId, String? query, bool isArabic = true}) async {
    final token = await _store.accessToken;
    final json = await _api.get(
      '/jobs',
      token: token,
      query: {
        'limit': 30,
        if (categoryId != null && categoryId.isNotEmpty) 'categoryId': categoryId,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final data = json['data'] as List<dynamic>? ?? const [];
    final categories = json['categories'] as List<dynamic>? ?? const [];
    return JobFeed(
      jobs: data
          .whereType<Map<String, dynamic>>()
          .map((item) => JobSummary.fromJson(item, isArabic: isArabic))
          .toList(growable: false),
      categories: categories
          .whereType<Map<String, dynamic>>()
          .map(JobCategory.fromJson)
          .toList(growable: false),
    );
  }

  Future<JobDetail> detail(String id, {bool isArabic = true}) async {
    final token = await _store.accessToken;
    return JobDetail.fromJson(await _api.get('/jobs/$id', token: token), isArabic: isArabic);
  }

  Future<void> apply(String jobId, {String? coverNote}) async {
    final token = await _store.accessToken;
    await _api.post(
      '/jobs/$jobId/apply',
      token: token,
      body: {if (coverNote != null && coverNote.trim().isNotEmpty) 'coverNote': coverNote.trim()},
    );
  }

  Future<List<MyApplication>> myApplications() async {
    final token = await _store.accessToken;
    final json = await _api.get('/freelancer/applications', token: token);
    final data = json['data'] as List<dynamic>? ?? const [];
    return data.whereType<Map<String, dynamic>>().map(MyApplication.fromJson).toList(growable: false);
  }

  Future<void> withdraw(String applicationId) async {
    final token = await _store.accessToken;
    await _api.post('/freelancer/applications/$applicationId/withdraw', token: token);
  }
}

final jobsRepositoryProvider = Provider<JobsRepository>(
  (ref) => JobsRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

/// Category and search travel together as one record key, so Riverpod caches
/// each combination separately instead of one provider holding mutable filters.
typedef JobFeedQuery = ({String categoryId, String query});

final jobsFeedProvider = FutureProvider.autoDispose.family<JobFeed, JobFeedQuery>(
  (ref, query) => ref.watch(jobsRepositoryProvider).feed(categoryId: query.categoryId, query: query.query),
);

final jobDetailProvider = FutureProvider.autoDispose.family<JobDetail, String>(
  (ref, id) => ref.watch(jobsRepositoryProvider).detail(id),
);

final myApplicationsProvider = FutureProvider.autoDispose<List<MyApplication>>(
  (ref) => ref.watch(jobsRepositoryProvider).myApplications(),
);
