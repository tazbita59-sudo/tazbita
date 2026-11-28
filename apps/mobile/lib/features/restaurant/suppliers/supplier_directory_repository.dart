import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

/// Pick the localized name of a lookup entry (categories, cities).
String localizedName(Map<String, dynamic>? json, String languageCode) {
  if (json == null) return '';
  final ar = json['nameAr'] as String?;
  final en = json['nameEn'] as String?;
  return languageCode == 'ar' ? (ar ?? en ?? '') : (en ?? ar ?? '');
}

class SupplierCardData {
  const SupplierCardData({
    required this.id,
    required this.name,
    required this.description,
    required this.logoUrl,
    required this.verified,
    required this.cityName,
    required this.categoryNames,
    required this.productCount,
  });

  factory SupplierCardData.fromJson(Map<String, dynamic> json, String languageCode) {
    final categories = json['categories'] as List<dynamic>? ?? const [];
    return SupplierCardData(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      logoUrl: json['logoUrl'] as String?,
      verified: json['verified'] as bool? ?? false,
      cityName: localizedName(json['city'] as Map<String, dynamic>?, languageCode),
      categoryNames: categories
          .whereType<Map<String, dynamic>>()
          .map((category) => localizedName(category, languageCode))
          .where((name) => name.isNotEmpty)
          .toList(growable: false),
      productCount: (json['productCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final String description;
  final String? logoUrl;
  final bool verified;
  final String cityName;
  final List<String> categoryNames;
  final int productCount;
}

class PublicProduct {
  const PublicProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryName,
    required this.priceMinor,
    required this.contactForPrice,
    required this.unit,
    required this.minOrderQuantity,
    required this.available,
    required this.transactionType,
    required this.condition,
    required this.brand,
    required this.model,
    required this.viewsCount,
    this.imageUrl,
  });

  factory PublicProduct.fromJson(Map<String, dynamic> json, String languageCode) {
    final price = json['price'] as Map<String, dynamic>? ?? const {};
    return PublicProduct(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      categoryName: localizedName(json['category'] as Map<String, dynamic>?, languageCode),
      priceMinor: (price['amountMinor'] as num?)?.toInt(),
      contactForPrice: price['contactForPrice'] as bool? ?? false,
      unit: price['unit'] as String? ?? 'PIECE',
      minOrderQuantity: (price['minOrderQuantity'] as num?)?.toInt() ?? 1,
      available: (json['availability'] as String? ?? 'AVAILABLE') != 'OUT_OF_STOCK',
      transactionType: json['transactionType'] as String? ?? 'SALE',
      condition: json['condition'] as String?,
      brand: json['brand'] as String?,
      model: json['model'] as String?,
      viewsCount: (json['viewsCount'] as num?)?.toInt() ?? 0,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  final String id;
  final String name;
  final String description;
  final String categoryName;
  final int? priceMinor;
  final bool contactForPrice;
  final String unit;
  final int minOrderQuantity;
  final bool available;
  final String transactionType;
  final String? condition;
  final String? brand;
  final String? model;
  final int viewsCount;
  final String? imageUrl;
}

class SupplierPublicProfile {
  const SupplierPublicProfile({
    required this.id,
    required this.name,
    required this.description,
    required this.verified,
    required this.cityName,
    required this.address,
    required this.businessHours,
    required this.phone,
    required this.whatsapp,
    required this.categoryNames,
    required this.products,
    required this.profileViews,
  });

  factory SupplierPublicProfile.fromJson(Map<String, dynamic> json, String languageCode) {
    final categories = json['categories'] as List<dynamic>? ?? const [];
    final products = json['products'] as List<dynamic>? ?? const [];
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    return SupplierPublicProfile(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      verified: json['verified'] as bool? ?? false,
      cityName: localizedName(json['city'] as Map<String, dynamic>?, languageCode),
      address: json['address'] as String?,
      businessHours: json['businessHours'] as String?,
      phone: json['phone'] as String? ?? '',
      whatsapp: json['whatsapp'] as String? ?? '',
      categoryNames: categories
          .whereType<Map<String, dynamic>>()
          .map((category) => localizedName(category, languageCode))
          .where((name) => name.isNotEmpty)
          .toList(growable: false),
      products: products
          .whereType<Map<String, dynamic>>()
          .map((product) => PublicProduct.fromJson(product, languageCode))
          .toList(growable: false),
      profileViews: (stats['profileViews'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final String description;
  final bool verified;
  final String cityName;
  final String? address;
  final String? businessHours;
  final String phone;
  final String whatsapp;
  final List<String> categoryNames;
  final List<PublicProduct> products;
  final int profileViews;
}

class SupplierDirectoryFeed {
  const SupplierDirectoryFeed({required this.suppliers, required this.categories});

  final List<SupplierCardData> suppliers;
  final List<({String id, String name})> categories;
}

class SupplierDirectoryRepository {
  SupplierDirectoryRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<SupplierDirectoryFeed> list({
    required String languageCode,
    String? q,
    String? categoryId,
  }) async {
    final token = await _store.accessToken;
    final json = await _api.get(
      '/restaurant/suppliers',
      token: token,
      query: {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (categoryId != null) 'categoryId': categoryId,
      },
    );
    final data = json['data'] as List<dynamic>? ?? const [];
    final categories = json['categories'] as List<dynamic>? ?? const [];
    return SupplierDirectoryFeed(
      suppliers: data
          .whereType<Map<String, dynamic>>()
          .map((supplier) => SupplierCardData.fromJson(supplier, languageCode))
          .toList(growable: false),
      categories: categories
          .whereType<Map<String, dynamic>>()
          .map((category) => (id: category['id'] as String, name: localizedName(category, languageCode)))
          .toList(growable: false),
    );
  }

  Future<SupplierPublicProfile> profile(String id, String languageCode) async {
    final token = await _store.accessToken;
    final json = await _api.get('/restaurant/suppliers/$id', token: token);
    return SupplierPublicProfile.fromJson(json, languageCode);
  }

  Future<PublicProduct> product(String id, String languageCode) async {
    final token = await _store.accessToken;
    final json = await _api.get('/restaurant/products/$id', token: token);
    return PublicProduct.fromJson(json, languageCode);
  }
}

final supplierDirectoryRepositoryProvider = Provider<SupplierDirectoryRepository>(
  (ref) => SupplierDirectoryRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

typedef SupplierDirectoryQuery = ({String q, String? categoryId, String languageCode});

final supplierDirectoryProvider =
    FutureProvider.autoDispose.family<SupplierDirectoryFeed, SupplierDirectoryQuery>((ref, query) {
  return ref.watch(supplierDirectoryRepositoryProvider).list(
        languageCode: query.languageCode,
        q: query.q,
        categoryId: query.categoryId,
      );
});

final supplierProfileProvider =
    FutureProvider.autoDispose.family<SupplierPublicProfile, ({String id, String languageCode})>(
  (ref, args) => ref.watch(supplierDirectoryRepositoryProvider).profile(args.id, args.languageCode),
);

final publicProductProvider =
    FutureProvider.autoDispose.family<PublicProduct, ({String id, String languageCode})>(
  (ref, args) => ref.watch(supplierDirectoryRepositoryProvider).product(args.id, args.languageCode),
);
