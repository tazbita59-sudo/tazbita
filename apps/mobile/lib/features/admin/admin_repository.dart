import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session_controller.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/token_store.dart';

/// Counters the platform admin sees first (docs/06, admin area).
class AdminStats {
  const AdminStats({
    required this.accountsTotal,
    required this.freelancers,
    required this.restaurants,
    required this.suppliers,
    required this.suspended,
    required this.invited,
    required this.businessRestaurants,
    required this.businessSuppliers,
    required this.verifiedBusinesses,
    required this.pendingVerification,
    required this.jobsTotal,
    required this.jobsPublished,
    required this.productsTotal,
    required this.productsPublished,
    required this.applications,
    required this.activeSubscriptions,
    required this.expiringSoon,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    final accounts = (json['accounts'] as Map<String, dynamic>?) ?? const {};
    final businesses = (json['businesses'] as Map<String, dynamic>?) ?? const {};
    final jobs = (json['jobs'] as Map<String, dynamic>?) ?? const {};
    final products = (json['products'] as Map<String, dynamic>?) ?? const {};
    final applications = (json['applications'] as Map<String, dynamic>?) ?? const {};
    final subscriptions = (json['subscriptions'] as Map<String, dynamic>?) ?? const {};
    int n(Map<String, dynamic> source, String key) => (source[key] as num?)?.toInt() ?? 0;

    return AdminStats(
      accountsTotal: n(accounts, 'total'),
      freelancers: n(accounts, 'freelancers'),
      restaurants: n(accounts, 'restaurants'),
      suppliers: n(accounts, 'suppliers'),
      suspended: n(accounts, 'suspended'),
      invited: n(accounts, 'invited'),
      businessRestaurants: n(businesses, 'restaurants'),
      businessSuppliers: n(businesses, 'suppliers'),
      verifiedBusinesses: n(businesses, 'verified'),
      pendingVerification: n(businesses, 'pending'),
      jobsTotal: n(jobs, 'total'),
      jobsPublished: n(jobs, 'published'),
      productsTotal: n(products, 'total'),
      productsPublished: n(products, 'published'),
      applications: n(applications, 'total'),
      activeSubscriptions: n(subscriptions, 'active'),
      expiringSoon: n(subscriptions, 'expiringSoon'),
    );
  }

  final int accountsTotal;
  final int freelancers;
  final int restaurants;
  final int suppliers;
  final int suspended;
  final int invited;
  final int businessRestaurants;
  final int businessSuppliers;
  final int verifiedBusinesses;
  final int pendingVerification;
  final int jobsTotal;
  final int jobsPublished;
  final int productsTotal;
  final int productsPublished;
  final int applications;
  final int activeSubscriptions;
  final int expiringSoon;
}

/// Any login the platform issues that is not an administrator.
class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.accountType,
    required this.status,
    required this.fullName,
    required this.phone,
    this.email,
    this.businessName,
    this.memberRole,
  });

  factory AdminAccount.fromJson(Map<String, dynamic> json) => AdminAccount(
        id: json['id'] as String? ?? '',
        accountType: json['accountType'] as String? ?? '',
        status: json['status'] as String? ?? '',
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String?,
        businessName: json['businessName'] as String?,
        memberRole: json['memberRole'] as String?,
      );

  final String id;
  final String accountType;
  final String status;
  final String fullName;
  final String phone;
  final String? email;
  final String? businessName;
  final String? memberRole;

  bool get isSuspended => status == 'SUSPENDED';
}

class AdminBusiness {
  const AdminBusiness({
    required this.id,
    required this.kind,
    required this.tradeName,
    required this.legalName,
    required this.phone,
    required this.cityId,
    required this.verificationStatus,
    this.ownerName,
  });

  factory AdminBusiness.fromJson(Map<String, dynamic> json) => AdminBusiness(
        id: json['id'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
        tradeName: json['tradeName'] as String? ?? '',
        legalName: json['legalName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        cityId: json['cityId'] as String? ?? '',
        verificationStatus: json['verificationStatus'] as String? ?? 'UNVERIFIED',
        ownerName: json['ownerName'] as String?,
      );

  final String id;
  final String kind;
  final String tradeName;
  final String legalName;
  final String phone;
  final String cityId;
  final String verificationStatus;
  final String? ownerName;

  bool get isVerified => verificationStatus == 'VERIFIED';
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.actorType,
    required this.action,
    required this.subjectType,
    required this.subjectId,
    required this.occurredAt,
    this.actorId,
  });

  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) => AdminAuditEntry(
        actorType: json['actorType'] as String? ?? '',
        actorId: json['actorId'] as String?,
        action: json['action'] as String? ?? '',
        subjectType: json['subjectType'] as String? ?? '',
        subjectId: json['subjectId'] as String? ?? '',
        occurredAt: DateTime.tryParse(json['occurredAt'] as String? ?? '') ?? DateTime.now(),
      );

  final String actorType;
  final String? actorId;
  final String action;
  final String subjectType;
  final String subjectId;
  final DateTime occurredAt;
}

/// Query keys are value types so a changed filter always resolves to a new
/// provider instance (and an unchanged one reuses the cached future).
class AdminAccountsQuery {
  const AdminAccountsQuery({this.q = '', this.type, this.status});

  final String q;
  final String? type;
  final String? status;

  AdminAccountsQuery copyWith({String? q, String? type, bool clearType = false, String? status, bool clearStatus = false}) =>
      AdminAccountsQuery(
        q: q ?? this.q,
        type: clearType ? null : (type ?? this.type),
        status: clearStatus ? null : (status ?? this.status),
      );

  @override
  bool operator ==(Object other) =>
      other is AdminAccountsQuery && other.q == q && other.type == type && other.status == status;

  @override
  int get hashCode => Object.hash(q, type, status);
}

class AdminBusinessesQuery {
  const AdminBusinessesQuery({this.q = '', this.kind, this.verification});

  final String q;
  final String? kind;
  final String? verification;

  AdminBusinessesQuery copyWith({
    String? q,
    String? kind,
    bool clearKind = false,
    String? verification,
    bool clearVerification = false,
  }) =>
      AdminBusinessesQuery(
        q: q ?? this.q,
        kind: clearKind ? null : (kind ?? this.kind),
        verification: clearVerification ? null : (verification ?? this.verification),
      );

  @override
  bool operator ==(Object other) =>
      other is AdminBusinessesQuery && other.q == q && other.kind == kind && other.verification == verification;

  @override
  int get hashCode => Object.hash(q, kind, verification);
}

/// The login the admin just handed over: business + owner + credentials.
class AdminProvisionedAccount {
  const AdminProvisionedAccount({
    required this.userId,
    required this.businessId,
    required this.accountType,
    required this.businessCategory,
    required this.tradeName,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.cityId,
    required this.status,
    this.createdAt,
  });

  factory AdminProvisionedAccount.fromJson(Map<String, dynamic> json) => AdminProvisionedAccount(
        userId: json['userId'] as String? ?? '',
        businessId: json['businessId'] as String? ?? '',
        accountType: json['accountType'] as String? ?? '',
        businessCategory: json['businessCategory'] as String? ?? '',
        tradeName: json['tradeName'] as String? ?? '',
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        cityId: json['cityId'] as String? ?? '',
        status: json['status'] as String? ?? 'ACTIVE',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );

  final String userId;
  final String businessId;
  final String accountType;
  final String businessCategory;
  final String tradeName;
  final String fullName;
  final String phone;
  final String email;
  final String cityId;
  final String status;
  final DateTime? createdAt;
}

class AdminRepository {
  AdminRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<Map<String, dynamic>> _authorized(String path, {Map<String, dynamic>? query}) async {
    final token = await _store.accessToken;
    return _api.get(path, token: token, query: query);
  }

  Future<AdminStats> stats() async {
    final json = await _authorized('/admin/stats');
    return AdminStats.fromJson((json['data'] as Map<String, dynamic>?) ?? const {});
  }

  Future<List<AdminAccount>> accounts(AdminAccountsQuery query) async {
    final json = await _authorized('/admin/accounts', query: {
      if (query.q.trim().isNotEmpty) 'q': query.q.trim(),
      if (query.type != null) 'type': query.type,
      if (query.status != null) 'status': query.status,
    });
    return ((json['data'] as List<dynamic>?) ?? const [])
        .map((value) => AdminAccount.fromJson(value as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<AdminBusiness>> businesses(AdminBusinessesQuery query) async {
    final json = await _authorized('/admin/businesses', query: {
      if (query.q.trim().isNotEmpty) 'q': query.q.trim(),
      if (query.kind != null) 'kind': query.kind,
      if (query.verification != null) 'verification': query.verification,
    });
    return ((json['data'] as List<dynamic>?) ?? const [])
        .map((value) => AdminBusiness.fromJson(value as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<AdminAuditEntry>> logs({int limit = 60}) async {
    final json = await _authorized('/admin/audit-logs', query: {'limit': limit});
    return ((json['data'] as List<dynamic>?) ?? const [])
        .map((value) => AdminAuditEntry.fromJson(value as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Creates the business and its owner login in one request and returns the
  /// account the admin can hand over immediately (no SMS activation step).
  Future<AdminProvisionedAccount> provisionAccount({
    required String accountType,
    required String businessCategory,
    required String tradeName,
    required String cityId,
    required String ownerFullName,
    required String ownerPhone,
    required String ownerEmail,
    required String password,
    String? legalName,
    String? address,
  }) async {
    final token = await _store.accessToken;
    final json = await _api.post(
      '/admin/accounts/provision',
      token: token,
      body: {
        'accountType': accountType,
        'businessCategory': businessCategory,
        'tradeName': tradeName,
        'cityId': cityId,
        if (legalName != null && legalName.trim().isNotEmpty) 'legalName': legalName.trim(),
        if (address != null && address.trim().isNotEmpty) 'address': address.trim(),
        'owner': {
          'fullName': ownerFullName,
          'phone': ownerPhone,
          'email': ownerEmail,
          'password': password,
        },
      },
    );
    return AdminProvisionedAccount.fromJson(json);
  }

  Future<void> setAccountStatus(String id, {required bool suspend}) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/admin/accounts/$id/status',
      token: token,
      body: {'status': suspend ? 'SUSPENDED' : 'ACTIVE'},
    );
  }

  Future<void> setVerification(String id, String verificationStatus) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/admin/businesses/$id/verification',
      token: token,
      body: {'verificationStatus': verificationStatus},
    );
  }
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>(
  (ref) => ref.watch(adminRepositoryProvider).stats(),
);

final adminRecentAuditsProvider = FutureProvider.autoDispose<List<AdminAuditEntry>>(
  (ref) => ref.watch(adminRepositoryProvider).logs(limit: 8),
);

final adminAccountsProvider = FutureProvider.autoDispose.family<List<AdminAccount>, AdminAccountsQuery>(
  (ref, query) => ref.watch(adminRepositoryProvider).accounts(query),
);

final adminBusinessesProvider =
    FutureProvider.autoDispose.family<List<AdminBusiness>, AdminBusinessesQuery>(
  (ref, query) => ref.watch(adminRepositoryProvider).businesses(query),
);

final adminAuditLogProvider = FutureProvider.autoDispose.family<List<AdminAuditEntry>, int>(
  (ref, limit) => ref.watch(adminRepositoryProvider).logs(limit: limit),
);
