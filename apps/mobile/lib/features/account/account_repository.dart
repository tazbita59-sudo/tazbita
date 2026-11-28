import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session_controller.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/token_store.dart';

/// The business profile the account owns (restaurant / supplier only).
class AccountProfile {
  const AccountProfile({
    required this.businessId,
    required this.kind,
    required this.name,
    required this.phone,
    required this.description,
    required this.memberRole,
    required this.ownerName,
    required this.ownerPhone,
    required this.hasCover,
    required this.coverUpdatedAt,
    required this.hasAvatar,
    required this.avatarUpdatedAt,
  });

  factory AccountProfile.fromJson(Map<String, dynamic> business, Map<String, dynamic> me) {
    final cover = business['cover'];
    final avatar = me['avatar'];
    return AccountProfile(
      businessId: business['id'] as String? ?? '',
      kind: business['kind'] as String? ?? '',
      name: business['name'] as String? ?? '',
      phone: business['phone'] as String? ?? '',
      description: business['description'] as String? ?? '',
      memberRole: business['memberRole'] as String? ?? '',
      ownerName: me['fullName'] as String? ?? '',
      ownerPhone: me['phone'] as String? ?? '',
      hasCover: cover is Map<String, dynamic>,
      coverUpdatedAt: cover is Map<String, dynamic> ? cover['updatedAt'] as String? : null,
      hasAvatar: avatar is Map<String, dynamic>,
      avatarUpdatedAt: avatar is Map<String, dynamic> ? avatar['updatedAt'] as String? : null,
    );
  }

  final String businessId;
  final String kind;
  final String name;
  final String phone;
  final String description;
  final String memberRole;
  final String ownerName;
  final String ownerPhone;
  final bool hasCover;
  final String? coverUpdatedAt;
  final bool hasAvatar;
  final String? avatarUpdatedAt;

  bool get canEdit => memberRole == 'OWNER' || memberRole == 'MANAGER';

  AccountProfile copyWith({
    String? name,
    String? phone,
    String? ownerName,
    String? ownerPhone,
    bool? hasCover,
    String? coverUpdatedAt,
    bool? hasAvatar,
    String? avatarUpdatedAt,
  }) =>
      AccountProfile(
        businessId: businessId,
        kind: kind,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        description: description,
        memberRole: memberRole,
        ownerName: ownerName ?? this.ownerName,
        ownerPhone: ownerPhone ?? this.ownerPhone,
        hasCover: hasCover ?? this.hasCover,
        coverUpdatedAt: coverUpdatedAt ?? this.coverUpdatedAt,
        hasAvatar: hasAvatar ?? this.hasAvatar,
        avatarUpdatedAt: avatarUpdatedAt ?? this.avatarUpdatedAt,
      );
}

class AccountRepository {
  AccountRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<AccountProfile> load() async {
    final token = await _store.accessToken;
    final business = await _api.get('/business/me', token: token);
    final me = await _api.get('/users/me', token: token);
    return AccountProfile.fromJson(business, me);
  }

  /// Business name / contact number shown in the app and the directory.
  Future<void> saveBusiness({String? name, String? phone, String? description}) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/business/me',
      token: token,
      body: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
        if (description != null) 'description': description,
      },
    );
  }

  /// The signed-in person's own name and login number.
  Future<void> saveUser({String? fullName, String? phone}) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/users/me',
      token: token,
      body: {
        if (fullName != null) 'fullName': fullName,
        if (phone != null) 'phone': phone,
      },
    );
  }

  Future<void> uploadAvatar({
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
  }

  Future<void> uploadCover({
    required String filename,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final token = await _store.accessToken;
    await _api.post(
      '/business/me/cover',
      token: token,
      body: {
        'filename': filename,
        'mimeType': mimeType,
        'contentBase64': base64Encode(bytes),
      },
    );
  }

  Future<List<int>> avatarBytes() async {
    final token = await _store.accessToken;
    return _api.bytes('/users/me/avatar', token: token);
  }

  Future<List<int>> coverBytes() async {
    final token = await _store.accessToken;
    return _api.bytes('/business/me/cover', token: token);
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final accountProfileProvider = FutureProvider.autoDispose<AccountProfile>(
  (ref) => ref.watch(accountRepositoryProvider).load(),
);

/// Photo and cover are keyed on their upload timestamp so a new image replaces
/// the cached one; one [Uint8List] per revision keeps Flutter's image cache warm.
final accountAvatarProvider = FutureProvider.autoDispose.family<Uint8List?, String?>(
  (ref, revision) async {
    try {
      final bytes = await ref.watch(accountRepositoryProvider).avatarBytes();
      return Uint8List.fromList(bytes);
    } on ApiException {
      return null;
    }
  },
);

final accountCoverProvider = FutureProvider.autoDispose.family<Uint8List?, String?>(
  (ref, revision) async {
    try {
      final bytes = await ref.watch(accountRepositoryProvider).coverBytes();
      return Uint8List.fromList(bytes);
    } on ApiException {
      return null;
    }
  },
);
