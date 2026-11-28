import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'supplier_products_repository.dart';

class SupplierProductsScreen extends ConsumerWidget {
  const SupplierProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final feed = ref.watch(supplierProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myProducts),
        actions: [
          IconButton(
            tooltip: l10n.importFromExcel,
            onPressed: () => context.push('/supplier/products/import'),
            icon: const Icon(Icons.upload_file_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductSheet(context, ref, null),
        icon: const Icon(Icons.add),
        label: Text(l10n.addProduct),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(supplierProductsProvider),
        child: feed.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException
                ? error.messageFor(Localizations.localeOf(context).languageCode)
                : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(supplierProductsProvider),
          ),
          data: (data) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.md, AppSpacing.gutter, 96),
              children: [
                Row(
                  children: [
                    KpiTile(value: formatCount(data.counts.published), label: l10n.productsActive),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(data.counts.total), label: l10n.productsTotal),
                    const SizedBox(width: AppSpacing.md),
                    KpiTile(value: formatCount(data.counts.outOfStock), label: l10n.outOfStock),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (data.products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: StateMessage(
                      icon: Icons.inventory_2_outlined,
                      title: l10n.noProducts,
                      body: l10n.noProductsBody,
                    ),
                  )
                else
                  for (final product in data.products) ...[
                    _ProductCard(product: product, categories: data.categories),
                    const SizedBox(height: AppSpacing.md),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProductCard extends ConsumerWidget {
  const _ProductCard({required this.product, required this.categories});

  final SupplierProduct product;
  final List<({String id, String name})> categories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (product.imageUrl != null) ...[
                _ProductThumb(url: absoluteApiUrl(product.imageUrl!)),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(child: Text(product.name, style: Theme.of(context).textTheme.titleMedium)),
              if (product.isHidden)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                  decoration: BoxDecoration(
                    color: context.palette.surfaceSunken,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(l10n.hideProduct, style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              product.categoryNameAr,
              _unitLabel(context, product.unit),
              if (product.priceMinor != null) formatMoney(product.priceMinor!),
            ].join(' · '),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${l10n.lastUpdated}: ${_date(product.updatedAt)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.palette.textTertiary),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Switch(
                      value: product.isAvailable,
                      onChanged: product.isHidden ? null : (value) => _toggle(context, ref, value),
                    ),
                    Text(
                      product.isAvailable ? l10n.available : l10n.outOfStock,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!product.isHidden)
                IconButton(
                  tooltip: l10n.editProduct,
                  onPressed: () => _openProductSheet(context, ref, product),
                  icon: const Icon(Icons.edit_outlined),
                ),
              IconButton(
                tooltip: product.isHidden ? l10n.restoreProduct : l10n.hideProduct,
                onPressed: () => _toggleVisibility(context, ref),
                icon: Icon(product.isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool available) async {
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    try {
      await ref.read(supplierProductsRepositoryProvider).setAvailability(product.id, available);
      ref.invalidate(supplierProductsProvider);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    }
  }

  Future<void> _toggleVisibility(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final repo = ref.read(supplierProductsRepositoryProvider);
    try {
      if (product.isHidden) {
        await repo.restore(product.id);
      } else {
        await repo.hide(product.id);
      }
      ref.invalidate(supplierProductsProvider);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
    }
  }

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _unitLabel(BuildContext context, String unit) => switch (unit) {
        'KG' => context.l10n.unitKg,
        'LITER' => context.l10n.unitLiter,
        'PIECE' => context.l10n.unitPiece,
        'PACK' => context.l10n.unitPack,
        'BOX' => context.l10n.unitBox,
        'CARTON' => context.l10n.unitCarton,
        'SACK' => context.l10n.unitSack,
        'DOZEN' => context.l10n.unitDozen,
        _ => unit,
      };
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.input),
      child: Image.network(
        url,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (context, _, __) => Container(
          width: 48,
          height: 48,
          color: context.palette.surfaceSunken,
          child: const Icon(Icons.image_not_supported_outlined, size: 18),
        ),
      ),
    );
  }
}

String? _imageMime(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  return null;
}

Future<void> _openProductSheet(BuildContext context, WidgetRef ref, SupplierProduct? product) async {
  final l10n = context.l10n;
  final name = TextEditingController(text: product?.name ?? '');
  final description = TextEditingController(text: product?.description ?? '');
  final price = TextEditingController(
    text: product?.priceMinor == null ? '' : (product!.priceMinor! / 100).toStringAsFixed(2),
  );
  final categories = ref.read(supplierProductsProvider).valueOrNull?.categories ?? const [];
  var categoryId = product?.categoryId ?? (categories.isEmpty ? 'pcat_other' : categories.first.id);
  var unit = product?.unit ?? 'KG';
  var saving = false;
  Uint8List? pickedImage;
  String? pickedImageName;
  String? pickedImageMime;
  var removeImage = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setState) {
        Future<void> submit() async {
          final priceMinor = ((double.tryParse(price.text.trim()) ?? 0) * 100).round();
          if (name.text.trim().length < 2 || priceMinor < 1) {
            ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
            return;
          }
          setState(() => saving = true);
          final messenger = ScaffoldMessenger.of(context);
          final languageCode = Localizations.localeOf(context).languageCode;
          try {
            final body = <String, dynamic>{
              'name': name.text.trim(),
              'description': description.text.trim(),
              'categoryId': categoryId,
              'unit': unit,
              'priceMinor': priceMinor,
            };
            final repo = ref.read(supplierProductsRepositoryProvider);
            final String productId;
            if (product == null) {
              final created = await repo.create(body);
              productId = created['id'] as String;
            } else {
              productId = product.id;
              await repo.update(productId, body);
            }

            // The photo is optional and must never lose the product itself.
            var imageWarning = false;
            try {
              if (pickedImage != null) {
                await repo.uploadImage(
                  productId,
                  filename: pickedImageName ?? 'product.png',
                  mimeType: pickedImageMime ?? 'image/png',
                  contentBase64: base64Encode(pickedImage!),
                );
              } else if (removeImage && product != null) {
                await repo.removeImage(productId);
              }
            } on ApiException {
              imageWarning = true;
            }

            ref.invalidate(supplierProductsProvider);
            if (sheetContext.mounted) Navigator.of(sheetContext).pop();
            messenger.showSnackBar(
              SnackBar(content: Text(imageWarning ? l10n.imageUploadFailed : l10n.productSaved)),
            );
          } on ApiException catch (error) {
            setState(() => saving = false);
            messenger.showSnackBar(SnackBar(content: Text(error.messageFor(languageCode))));
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.sm,
            AppSpacing.gutter,
            MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.gutter,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                product == null ? l10n.addProduct : l10n.editProduct,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(label: l10n.productName, controller: name),
              AppTextField(label: l10n.productDescription, controller: description),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Row(
                  children: [
                    if (pickedImage != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.input),
                        child: Image.memory(pickedImage!, width: 48, height: 48, fit: BoxFit.cover),
                      )
                    else if (!removeImage && product?.imageUrl != null)
                      _ProductThumb(url: absoluteApiUrl(product!.imageUrl!)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final messenger = ScaffoldMessenger.of(sheetContext);
                                final picked = await FilePicker.pickFiles(
                                  type: FileType.image,
                                  withData: true,
                                );
                                final file = picked?.files.firstOrNull;
                                if (file?.bytes == null) return;
                                final bytes = file!.bytes!;
                                final mime = _imageMime(file.name);
                                if (bytes.length > 2 * 1024 * 1024 || mime == null) {
                                  messenger.showSnackBar(
                                    SnackBar(content: Text(l10n.imageUnsupported)),
                                  );
                                  return;
                                }
                                if (!sheetContext.mounted) return;
                                setState(() {
                                  pickedImage = bytes;
                                  pickedImageName = file.name;
                                  pickedImageMime = mime;
                                  removeImage = false;
                                });
                              },
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: Text(l10n.chooseImage),
                      ),
                    ),
                    if (pickedImage != null || (!removeImage && product?.imageUrl != null))
                      IconButton(
                        tooltip: l10n.removeImage,
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                  pickedImage = null;
                                  pickedImageName = null;
                                  removeImage = true;
                                }),
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
              ),
              AppTextField(
                label: l10n.productPrice,
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: DropdownButtonFormField<String>(
                  initialValue: categoryId,
                  decoration: InputDecoration(labelText: l10n.productCategory),
                  items: [
                    for (final option in categories) DropdownMenuItem(value: option.id, child: Text(option.name)),
                  ],
                  onChanged: (value) => setState(() => categoryId = value ?? categoryId),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: DropdownButtonFormField<String>(
                  initialValue: unit,
                  decoration: InputDecoration(labelText: l10n.productUnit),
                  items: [
                    for (final option in ['KG', 'LITER', 'PIECE', 'PACK', 'BOX', 'CARTON', 'SACK', 'DOZEN'])
                      DropdownMenuItem(value: option, child: Text(option)),
                  ],
                  onChanged: (value) => setState(() => unit = value ?? unit),
                ),
              ),
              Text(
                l10n.productImage,
                style: Theme.of(sheetContext)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: sheetContext.palette.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(label: l10n.save, loading: saving, onPressed: submit),
            ],
          ),
        );
      },
    ),
  );
}
