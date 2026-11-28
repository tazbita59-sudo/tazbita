import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

class ApplicantSummary {
  const ApplicantSummary({
    required this.id,
    required this.status,
    required this.createdAt,
    required this.fullName,
    required this.headline,
    required this.experienceYears,
    required this.skills,
    required this.jobTitle,
    this.avatarPath,
  });

  factory ApplicantSummary.fromJson(Map<String, dynamic> json) {
    final applicant = json['applicant'] as Map<String, dynamic>? ?? const {};
    final job = json['job'] as Map<String, dynamic>? ?? const {};
    final avatar = json['avatar'] as Map<String, dynamic>?;
    return ApplicantSummary(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'SUBMITTED',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      fullName: applicant['fullName'] as String? ?? '',
      headline: applicant['headline'] as String? ?? '',
      experienceYears: (applicant['experienceYears'] as num?)?.toInt() ?? 0,
      skills: (applicant['skills'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
      jobTitle: job['title'] as String? ?? '',
      avatarPath: avatar?['url'] as String?,
    );
  }

  final String id;
  final String status;
  final DateTime createdAt;
  final String fullName;
  final String headline;
  final int experienceYears;
  final List<String> skills;
  final String jobTitle;
  final String? avatarPath;
}

class ApplicantDetail {
  const ApplicantDetail({
    required this.id,
    required this.status,
    required this.coverNote,
    required this.createdAt,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.headline,
    required this.bio,
    required this.skills,
    required this.experienceYears,
    required this.jobTitle,
    required this.cvPath,
    this.cvViewUrl,
    this.cvDownloadUrl,
    this.avatarPath,
  });

  factory ApplicantDetail.fromJson(Map<String, dynamic> json) {
    final applicant = json['applicant'] as Map<String, dynamic>? ?? const {};
    final job = json['job'] as Map<String, dynamic>? ?? const {};
    final cv = json['cv'] as Map<String, dynamic>? ?? const {};
    final avatar = json['avatar'] as Map<String, dynamic>?;
    return ApplicantDetail(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'SUBMITTED',
      coverNote: json['coverNote'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      fullName: applicant['fullName'] as String? ?? '',
      phone: applicant['phone'] as String? ?? '',
      email: applicant['email'] as String?,
      headline: applicant['headline'] as String? ?? '',
      bio: applicant['bio'] as String? ?? '',
      skills: (applicant['skills'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
      experienceYears: (applicant['experienceYears'] as num?)?.toInt() ?? 0,
      jobTitle: job['title'] as String? ?? '',
      cvPath: cv['url'] as String?,
      cvViewUrl: cv['viewUrl'] as String?,
      cvDownloadUrl: cv['downloadUrl'] as String?,
      avatarPath: avatar?['url'] as String?,
    );
  }

  final String id;
  final String status;
  final String coverNote;
  final DateTime createdAt;
  final String fullName;
  final String phone;
  final String? email;
  final String headline;
  final String bio;
  final List<String> skills;
  final int experienceYears;
  final String jobTitle;
  final String? cvPath;

  /// Signed links: they open in the device browser, which is the only viewer
  /// available on a phone. `viewUrl` renders, `downloadUrl` saves.
  final String? cvViewUrl;
  final String? cvDownloadUrl;
  final String? avatarPath;
}

class ApplicantsRepository {
  ApplicantsRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<List<ApplicantSummary>> list() async {
    final token = await _store.accessToken;
    final json = await _api.get('/restaurant/applications', token: token);
    final data = json['data'] as List<dynamic>? ?? const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(ApplicantSummary.fromJson)
        .toList(growable: false);
  }

  Future<ApplicantDetail> detail(String id) async {
    final token = await _store.accessToken;
    return ApplicantDetail.fromJson(await _api.get('/restaurant/applications/$id', token: token));
  }

  /// The applicant's photo is private to this restaurant, so it is fetched with
  /// the session token rather than exposed as a public URL.
  Future<List<int>> avatar(String applicationId) async {
    final token = await _store.accessToken;
    return _api.bytes('/restaurant/applications/$applicationId/avatar', token: token);
  }
}

final applicantsRepositoryProvider = Provider<ApplicantsRepository>(
  (ref) => ApplicantsRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final applicantsProvider = FutureProvider.autoDispose<List<ApplicantSummary>>(
  (ref) => ref.watch(applicantsRepositoryProvider).list(),
);

final applicantDetailProvider = FutureProvider.autoDispose.family<ApplicantDetail, String>(
  (ref, id) => ref.watch(applicantsRepositoryProvider).detail(id),
);

/// Empty when the applicant never uploaded a photo; the screens fall back to
/// their initial-letter avatar.
final applicantAvatarProvider = FutureProvider.autoDispose.family<List<int>, String>((ref, id) async {
  try {
    return await ref.watch(applicantsRepositoryProvider).avatar(id);
  } on ApiException {
    return const <int>[];
  }
});
