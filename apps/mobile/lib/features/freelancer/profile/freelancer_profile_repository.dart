import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

class CvDocument {
  const CvDocument({
    required this.id,
    required this.filename,
    required this.mimeType,
    required this.sizeBytes,
    required this.uploadedAt,
    required this.downloadPath,
    this.viewUrl,
    this.downloadUrl,
  });

  factory CvDocument.fromJson(Map<String, dynamic> json) => CvDocument(
        id: json['id'] as String,
        filename: json['filename'] as String? ?? '',
        mimeType: json['mimeType'] as String? ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        uploadedAt: DateTime.tryParse(json['uploadedAt'] as String? ?? '') ?? DateTime.now(),
        downloadPath: json['downloadPath'] as String? ?? '',
        viewUrl: json['viewUrl'] as String?,
        downloadUrl: json['downloadUrl'] as String?,
      );

  final String id;
  final String filename;
  final String mimeType;
  final int sizeBytes;
  final DateTime uploadedAt;
  final String downloadPath;

  /// Signed links that open in the device browser — the only viewer on a phone.
  final String? viewUrl;
  final String? downloadUrl;
}

class FreelancerProfile {
  const FreelancerProfile({
    required this.fullName,
    required this.phone,
    required this.email,
    required this.headline,
    required this.bio,
    required this.cityId,
    required this.skills,
    required this.experienceYears,
    required this.expectedSalaryMinor,
    required this.availability,
    required this.employmentTypes,
    required this.completenessPct,
    required this.cv,
    this.avatarUpdatedAt,
    this.missing = const [],
  });

  factory FreelancerProfile.fromJson(Map<String, dynamic> json) => FreelancerProfile(
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String?,
        headline: json['headline'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
        cityId: json['cityId'] as String? ?? 'cty_tanta',
        skills: (json['skills'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
        experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
        expectedSalaryMinor: (json['expectedSalaryMinor'] as num?)?.toInt(),
        availability: json['availability'] as String? ?? 'IMMEDIATE',
        employmentTypes:
            (json['employmentTypes'] as List<dynamic>? ?? const []).whereType<String>().toList(growable: false),
        completenessPct: (json['completenessPct'] as num?)?.toInt() ?? 0,
        cv: json['cv'] is Map<String, dynamic> ? CvDocument.fromJson(json['cv'] as Map<String, dynamic>) : null,
        avatarUpdatedAt: (json['avatar'] as Map<String, dynamic>?)?['updatedAt'] as String?,
        missing: (json['missing'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(growable: false),
      );

  final String fullName;
  final String phone;
  final String? email;
  final String headline;
  final String bio;
  final String cityId;
  final List<String> skills;
  final int experienceYears;
  final int? expectedSalaryMinor;
  final String availability;
  final List<String> employmentTypes;
  final int completenessPct;
  final CvDocument? cv;
  /// Null when no photo has been uploaded; also the cache key for its bytes.
  final String? avatarUpdatedAt;

  bool get hasAvatar => avatarUpdatedAt != null;

  /// Backend-ordered list, so "what to fix next" is not guessed in the UI.
  final List<String> missing;

  bool get isReadyToApply => hasAvatar && cv != null && completenessPct >= 60;
}

class FreelancerProfileRepository {
  FreelancerProfileRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<FreelancerProfile> load() async {
    final token = await _store.accessToken;
    return FreelancerProfile.fromJson(await _api.get('/freelancer/profile', token: token));
  }

  Future<FreelancerProfile> save(Map<String, dynamic> patch) async {
    final token = await _store.accessToken;
    return FreelancerProfile.fromJson(await _api.patch('/freelancer/profile', token: token, body: patch));
  }

  /// base64 body keeps one code path for web and mobile (see the API contract).
  Future<FreelancerProfile> uploadCv({
    required String filename,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final token = await _store.accessToken;
    await _api.post(
      '/freelancer/documents',
      token: token,
      body: {
        'kind': 'CV',
        'filename': filename,
        'mimeType': mimeType,
        'contentBase64': base64Encode(bytes),
      },
    );
    return load();
  }

  Future<String> deleteCv(String documentId) async {
    final token = await _store.accessToken;
    await _api.delete('/freelancer/documents/$documentId', token: token);
    return documentId;
  }

  Future<List<int>> download(String path) async {
    final token = await _store.accessToken;
    return _api.bytes(path.replaceFirst('/v1', ''), token: token);
  }

  Future<FreelancerProfile> uploadAvatar({
    required String filename,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final token = await _store.accessToken;
    await _api.post(
      '/users/me/avatar',
      token: token,
      body: {
        'filename': filename,
        'mimeType': mimeType,
        'contentBase64': base64Encode(bytes),
      },
    );
    return load();
  }

  Future<void> deleteAvatar() async {
    final token = await _store.accessToken;
    await _api.delete('/users/me/avatar', token: token);
  }

  Future<List<int>> avatarBytes() async {
    final token = await _store.accessToken;
    return _api.bytes('/users/me/avatar', token: token);
  }
}

final freelancerProfileRepositoryProvider = Provider<FreelancerProfileRepository>(
  (ref) => FreelancerProfileRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final freelancerProfileProvider = FutureProvider.autoDispose<FreelancerProfile>(
  (ref) => ref.watch(freelancerProfileRepositoryProvider).load(),
);

/// Keyed on the profile revision so a new upload replaces the cached photo.
///
/// Returns one [Uint8List] instance per revision: rebuilding the widget must not
/// create a new byte list, otherwise Flutter's image cache never hits and the
/// photo is decoded again on every frame (the profile tab froze on large
/// photos because of exactly that).
final avatarBytesProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, updatedAt) async {
    final bytes = await ref.watch(freelancerProfileRepositoryProvider).avatarBytes();
    return Uint8List.fromList(bytes);
  },
);
