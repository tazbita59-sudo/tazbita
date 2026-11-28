import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

/// One row of "وظائفي" — the restaurant's own view of a job post.
class RestaurantJob {
  const RestaurantJob({
    required this.id,
    required this.title,
    required this.status,
    required this.applicantsCount,
    required this.newApplicantsCount,
    required this.vacancies,
    required this.workType,
    required this.salaryType,
    required this.salaryMinMinor,
    required this.salaryMaxMinor,
    required this.publishedAt,
    required this.updatedAt,
    required this.canEdit,
    required this.canPublish,
    required this.canClose,
    required this.canArchive,
    required this.lockedFields,
  });

  factory RestaurantJob.fromJson(Map<String, dynamic> json) {
    final salary = json['salary'] as Map<String, dynamic>? ?? const {};
    return RestaurantJob(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      status: json['status'] as String? ?? 'DRAFT',
      applicantsCount: (json['applicantsCount'] as num?)?.toInt() ?? 0,
      newApplicantsCount: (json['newApplicantsCount'] as num?)?.toInt() ?? 0,
      vacancies: (json['vacancies'] as num?)?.toInt() ?? 1,
      workType: json['workType'] as String? ?? 'FULL_TIME',
      salaryType: salary['type'] as String? ?? 'FIXED',
      salaryMinMinor: (salary['amountMinor'] as num?)?.toInt(),
      salaryMaxMinor: (salary['maxMinor'] as num?)?.toInt(),
      publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      canEdit: json['canEdit'] as bool? ?? false,
      canPublish: json['canPublish'] as bool? ?? false,
      canClose: json['canClose'] as bool? ?? false,
      canArchive: json['canArchive'] as bool? ?? false,
      lockedFields: (json['lockedFields'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
    );
  }

  final String id;
  final String title;
  final String status;
  final int applicantsCount;
  final int newApplicantsCount;
  final int vacancies;
  final String workType;
  final String salaryType;
  final int? salaryMinMinor;
  final int? salaryMaxMinor;
  final DateTime? publishedAt;
  final DateTime updatedAt;
  final bool canEdit;
  final bool canPublish;
  final bool canClose;
  final bool canArchive;
  final List<String> lockedFields;

  bool get isLocked => lockedFields.isNotEmpty;
}

class JobCounts {
  const JobCounts({
    required this.total,
    required this.published,
    required this.draft,
    required this.closed,
    required this.archived,
    required this.applicants,
    required this.newApplicants,
  });

  factory JobCounts.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const {};
    return JobCounts(
      total: (data['total'] as num?)?.toInt() ?? 0,
      published: (data['published'] as num?)?.toInt() ?? 0,
      draft: (data['draft'] as num?)?.toInt() ?? 0,
      closed: (data['closed'] as num?)?.toInt() ?? 0,
      archived: (data['archived'] as num?)?.toInt() ?? 0,
      applicants: (data['applicants'] as num?)?.toInt() ?? 0,
      newApplicants: (data['newApplicants'] as num?)?.toInt() ?? 0,
    );
  }

  final int total;
  final int published;
  final int draft;
  final int closed;
  final int archived;
  final int applicants;
  final int newApplicants;
}

class RestaurantJobFeed {
  const RestaurantJobFeed({required this.jobs, required this.counts});

  final List<RestaurantJob> jobs;
  final JobCounts counts;
}

/// A row in a single job's applicant list.
class JobApplicant {
  const JobApplicant({
    required this.id,
    required this.status,
    required this.fullName,
    required this.phone,
    required this.age,
    required this.educationLevel,
    required this.cityId,
    required this.experienceYears,
    required this.skills,
    required this.createdAt,
    required this.allowedTransitions,
  });

  factory JobApplicant.fromJson(Map<String, dynamic> json) {
    final applicant = json['applicant'] as Map<String, dynamic>? ?? const {};
    return JobApplicant(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'NEW',
      fullName: applicant['fullName'] as String? ?? '',
      phone: applicant['phone'] as String? ?? '',
      age: (applicant['age'] as num?)?.toInt(),
      educationLevel: applicant['educationLevel'] as String?,
      cityId: applicant['cityId'] as String?,
      experienceYears: (applicant['experienceYears'] as num?)?.toInt() ?? 0,
      skills: (applicant['skills'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      allowedTransitions:
          (json['allowedTransitions'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
    );
  }

  final String id;
  final String status;
  final String fullName;
  final String phone;
  final int? age;
  final String? educationLevel;
  final String? cityId;
  final int experienceYears;
  final List<String> skills;
  final DateTime createdAt;
  final List<String> allowedTransitions;
}

class RestaurantJobsRepository {
  RestaurantJobsRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<RestaurantJobFeed> list({String? status, String? q}) async {
    final token = await _store.accessToken;
    final json = await _api.get(
      '/restaurant/jobs',
      token: token,
      query: {
        if (status != null && status != 'ALL') 'status': status,
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      },
    );
    final data = json['data'] as List<dynamic>? ?? const [];
    return RestaurantJobFeed(
      jobs: data.whereType<Map<String, dynamic>>().map(RestaurantJob.fromJson).toList(growable: false),
      counts: JobCounts.fromJson(json['counts'] as Map<String, dynamic>?),
    );
  }

  Future<RestaurantJob> create(Map<String, dynamic> body, {required bool publish}) async {
    final token = await _store.accessToken;
    return RestaurantJob.fromJson(
      await _api.post('/restaurant/jobs', token: token, body: {...body, 'status': publish ? 'PUBLISHED' : 'DRAFT'}),
    );
  }

  Future<void> publish(String id) async {
    final token = await _store.accessToken;
    await _api.post('/restaurant/jobs/$id/publish', token: token);
  }

  Future<void> close(String id) async {
    final token = await _store.accessToken;
    await _api.post('/restaurant/jobs/$id/close', token: token);
  }

  Future<void> archive(String id) async {
    final token = await _store.accessToken;
    await _api.delete('/restaurant/jobs/$id', token: token);
  }

  Future<void> duplicate(String id) async {
    final token = await _store.accessToken;
    await _api.post('/restaurant/jobs/$id/duplicate', token: token);
  }

  Future<List<JobApplicant>> applicants(String jobId, {String? status}) async {
    final token = await _store.accessToken;
    final json = await _api.get(
      '/restaurant/jobs/$jobId/applicants',
      token: token,
      query: {if (status != null && status != 'ALL') 'status': status},
    );
    final data = json['data'] as List<dynamic>? ?? const [];
    return data.whereType<Map<String, dynamic>>().map(JobApplicant.fromJson).toList(growable: false);
  }

  Future<void> setApplicantStatus(String applicationId, String status, {String? reason}) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/restaurant/applicants/$applicationId/status',
      token: token,
      body: {'status': status, if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()},
    );
  }
}

final restaurantJobsRepositoryProvider = Provider<RestaurantJobsRepository>(
  (ref) => RestaurantJobsRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

/// The active filter lives here so pull-to-refresh and the chips stay in sync.
final jobFilterProvider = StateProvider.autoDispose<String>((ref) => 'ALL');

final restaurantJobsProvider = FutureProvider.autoDispose<RestaurantJobFeed>((ref) {
  final status = ref.watch(jobFilterProvider);
  return ref.watch(restaurantJobsRepositoryProvider).list(status: status);
});

final jobApplicantsProvider = FutureProvider.autoDispose.family<List<JobApplicant>, String>((ref, jobId) {
  return ref.watch(restaurantJobsRepositoryProvider).applicants(jobId);
});
