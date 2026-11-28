enum AccountType {
  freelancer,
  restaurant,
  supplier,
  admin;

  static AccountType? fromApi(Object? value) => switch (value) {
        'FREELANCER' => AccountType.freelancer,
        'RESTAURANT' => AccountType.restaurant,
        'SUPPLIER' => AccountType.supplier,
        'ADMIN' => AccountType.admin,
        _ => null,
      };

  /// The role prefix used by the router for this account type.
  String get routePrefix => '/$name';
}

class SessionUser {
  const SessionUser({
    required this.id,
    required this.accountType,
    required this.status,
    required this.fullName,
    required this.phoneMasked,
    required this.locale,
  });

  factory SessionUser.fromJson(Map<String, dynamic> json) => SessionUser(
        id: json['id'] as String,
        accountType: AccountType.fromApi(json['accountType']) ?? AccountType.freelancer,
        status: json['status'] as String? ?? 'ACTIVE',
        fullName: json['fullName'] as String? ?? '',
        phoneMasked: json['phoneMasked'] as String? ?? '',
        locale: json['locale'] as String? ?? 'ar',
      );

  final String id;
  final AccountType accountType;
  final String status;
  final String fullName;
  final String phoneMasked;
  final String locale;
}

class SessionBusiness {
  const SessionBusiness({
    required this.id,
    required this.kind,
    required this.name,
    required this.verificationStatus,
    required this.memberRole,
    this.logoUrl,
  });

  factory SessionBusiness.fromJson(Map<String, dynamic> json) => SessionBusiness(
        id: json['id'] as String,
        kind: json['kind'] as String? ?? '',
        name: json['name'] as String? ?? '',
        verificationStatus: json['verificationStatus'] as String? ?? 'UNVERIFIED',
        memberRole: json['memberRole'] as String? ?? 'VIEWER',
        logoUrl: json['logoUrl'] as String?,
      );

  final String id;
  final String kind;
  final String name;
  final String verificationStatus;
  final String memberRole;
  final String? logoUrl;

  bool get isVerified => verificationStatus == 'VERIFIED';
}

class SessionSubscription {
  const SessionSubscription({
    required this.planCode,
    required this.planName,
    required this.status,
    required this.expiresAt,
    required this.daysRemaining,
  });

  factory SessionSubscription.fromJson(Map<String, dynamic> json) => SessionSubscription(
        planCode: json['planCode'] as String? ?? '',
        planName: json['planName'] as String? ?? '',
        status: json['status'] as String? ?? '',
        expiresAt: json['expiresAt'] as String? ?? '',
        daysRemaining: (json['daysRemaining'] as num?)?.toInt() ?? 0,
      );

  final String planCode;
  final String planName;
  final String status;
  final String expiresAt;
  final int daysRemaining;

  bool get isExpired => status == 'EXPIRED';
}

/// The client's only source of truth for what it may do (docs/08 §10 of doc 03).
class SessionPayload {
  const SessionPayload({
    required this.user,
    required this.capabilities,
    required this.limits,
    this.business,
    this.subscription,
  });

  factory SessionPayload.fromJson(Map<String, dynamic> json) {
    final businessJson = json['business'];
    final subscriptionJson = json['subscription'];
    return SessionPayload(
      user: SessionUser.fromJson(json['user'] as Map<String, dynamic>),
      capabilities: (json['capabilities'] as List<dynamic>? ?? const [])
          .map((value) => value.toString())
          .toList(growable: false),
      limits: (json['limits'] as Map<String, dynamic>?) ?? const {},
      business: businessJson is Map<String, dynamic> ? SessionBusiness.fromJson(businessJson) : null,
      subscription:
          subscriptionJson is Map<String, dynamic> ? SessionSubscription.fromJson(subscriptionJson) : null,
    );
  }

  final SessionUser user;
  final List<String> capabilities;
  final Map<String, dynamic> limits;
  final SessionBusiness? business;
  final SessionSubscription? subscription;

  bool can(String capability) => capabilities.contains(capability);

  int? limitMax(String key) {
    final entry = limits[key];
    if (entry is! Map) return null;
    final max = entry['max'];
    return max is num ? max.toInt() : null;
  }

  int? limitUsed(String key) {
    final entry = limits[key];
    if (entry is! Map) return null;
    final used = entry['used'];
    return used is num ? used.toInt() : null;
  }
}

class ActivationPreview {
  const ActivationPreview({
    required this.activationSessionId,
    required this.accountType,
    required this.fullName,
    this.businessName,
  });

  factory ActivationPreview.fromJson(Map<String, dynamic> json) => ActivationPreview(
        activationSessionId: json['activationSessionId'] as String,
        accountType: AccountType.fromApi(json['accountType']) ?? AccountType.restaurant,
        fullName: json['fullName'] as String? ?? '',
        businessName: json['businessName'] as String?,
      );

  final String activationSessionId;
  final AccountType accountType;
  final String fullName;
  final String? businessName;
}
