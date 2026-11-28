import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/token_store.dart';

// Supplier screens import `absoluteApiUrl` from here; it lives in the client now.
export '../../../core/network/api_client.dart' show absoluteApiUrl;

class SupplierProduct {
  const SupplierProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryId,
    required this.categoryNameAr,
    required this.unit,
    required this.priceMinor,
    required this.availability,
    required this.status,
    required this.updatedAt,
    this.imageUrl,
  });

  factory SupplierProduct.fromJson(Map<String, dynamic> json) {
    return SupplierProduct(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? 'pcat_other',
      categoryNameAr: json['categoryNameAr'] as String? ?? 'أخرى',
      unit: json['unit'] as String? ?? 'KG',
      priceMinor: (json['priceMinor'] as num?)?.toInt(),
      availability: json['availability'] as String? ?? 'AVAILABLE',
      status: json['status'] as String? ?? 'PUBLISHED',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      imageUrl: json['imageUrl'] as String?,
    );
  }

  final String id;
  final String name;
  final String description;
  final String categoryId;
  final String categoryNameAr;
  final String unit;
  final int? priceMinor;
  final String availability;
  final String status;
  final DateTime updatedAt;
  final String? imageUrl;

  bool get isAvailable => availability != 'OUT_OF_STOCK';
  bool get isHidden => status == 'HIDDEN';
}

class ProductCounts {
  const ProductCounts({required this.total, required this.published, required this.pending, required this.outOfStock});

  factory ProductCounts.fromJson(Map<String, dynamic>? json) {
    final data = json ?? const {};
    return ProductCounts(
      total: (data['total'] as num?)?.toInt() ?? 0,
      published: (data['published'] as num?)?.toInt() ?? 0,
      pending: (data['pending'] as num?)?.toInt() ?? 0,
      outOfStock: (data['outOfStock'] as num?)?.toInt() ?? 0,
    );
  }

  final int total;
  final int published;
  final int pending;
  final int outOfStock;
}

class SupplierProductFeed {
  const SupplierProductFeed({
    required this.products,
    required this.counts,
    required this.categories,
  });

  final List<SupplierProduct> products;
  final ProductCounts counts;
  final List<({String id, String name})> categories;
}

class SupplierProductsRepository {
  SupplierProductsRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<SupplierProductFeed> list({String? q, String? status}) async {
    final token = await _store.accessToken;
    final json = await _api.get(
      '/supplier/products',
      token: token,
      query: {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (status != null && status != 'ALL') 'status': status,
      },
    );
    final data = json['data'] as List<dynamic>? ?? const [];
    final categories = json['categories'] as List<dynamic>? ?? const [];
    return SupplierProductFeed(
      products: data.whereType<Map<String, dynamic>>().map(SupplierProduct.fromJson).toList(growable: false),
      counts: ProductCounts.fromJson(json['counts'] as Map<String, dynamic>?),
      categories: categories
          .whereType<Map<String, dynamic>>()
          .map((option) => (id: option['id'] as String, name: option['nameAr'] as String? ?? ''))
          .toList(growable: false),
    );
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final token = await _store.accessToken;
    return _api.post('/supplier/products', token: token, body: body);
  }

  /// Optional catalogue photo; the API stores it and serves it publicly.
  Future<void> uploadImage(
    String productId, {
    required String filename,
    required String mimeType,
    required String contentBase64,
  }) async {
    final token = await _store.accessToken;
    await _api.post(
      '/supplier/products/$productId/image',
      token: token,
      body: {'filename': filename, 'mimeType': mimeType, 'contentBase64': contentBase64},
    );
  }

  Future<void> removeImage(String productId) async {
    final token = await _store.accessToken;
    await _api.delete('/supplier/products/$productId/image', token: token);
  }

  /// Bulk import from an Excel/CSV sheet (spec: رفع شيت بمواصفات محددة).
  Future<ProductImportReport> importSheet({
    required String filename,
    required String contentBase64,
  }) async {
    final token = await _store.accessToken;
    final json = await _api.post(
      '/supplier/products/import',
      token: token,
      body: {'filename': filename, 'contentBase64': contentBase64},
    );
    final errors = json['errors'] as List<dynamic>? ?? const [];
    return ProductImportReport(
      imported: (json['imported'] as num?)?.toInt() ?? 0,
      failed: (json['failed'] as num?)?.toInt() ?? 0,
      errors: errors
          .whereType<Map<String, dynamic>>()
          .map((error) => (row: (error['row'] as num?)?.toInt() ?? 0, message: error['message'] as String? ?? ''))
          .toList(growable: false),
    );
  }

  Future<void> update(String id, Map<String, dynamic> body) async {
    final token = await _store.accessToken;
    await _api.patch('/supplier/products/$id', token: token, body: body);
  }

  Future<void> setAvailability(String id, bool available) async {
    final token = await _store.accessToken;
    await _api.patch(
      '/supplier/products/$id/availability',
      token: token,
      body: {'availability': available ? 'AVAILABLE' : 'OUT_OF_STOCK'},
    );
  }

  Future<void> hide(String id) async {
    final token = await _store.accessToken;
    await _api.delete('/supplier/products/$id', token: token);
  }

  Future<void> restore(String id) async {
    final token = await _store.accessToken;
    await _api.post('/supplier/products/$id/restore', token: token);
  }
}


class ProductImportReport {
  const ProductImportReport({required this.imported, required this.failed, required this.errors});

  final int imported;
  final int failed;
  final List<({int row, String message})> errors;
}

final supplierProductsRepositoryProvider = Provider<SupplierProductsRepository>(
  (ref) => SupplierProductsRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

final supplierProductsProvider = FutureProvider.autoDispose<SupplierProductFeed>(
  (ref) => ref.watch(supplierProductsRepositoryProvider).list(),
);
