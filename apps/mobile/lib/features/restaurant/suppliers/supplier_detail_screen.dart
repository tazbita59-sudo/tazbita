import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'supplier_directory_repository.dart';

/// Public supplier profile shown to restaurants (spec §4 Supplier Details).
class SupplierDetailScreen extends ConsumerWidget {
  const SupplierDetailScreen({super.key, required this.supplierId});

  final String supplierId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final args = (id: supplierId, languageCode: languageCode);
    final profile = ref.watch(supplierProfileProvider(args));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supplierProfile)),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.storefront_outlined,
          title: l10n.supplierNotFound,
          body: error is ApiException ? error.messageFor(languageCode) : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(supplierProfileProvider(args)),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            _Header(profile: data),
            const SizedBox(height: AppSpacing.md),
            _ContactCard(profile: data),
            if (data.description.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.aboutSupplier, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      data.description,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: context.palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.productsAndEquipment,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        formatCount(data.products.length),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: context.palette.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (data.products.isEmpty)
                    Text(
                      l10n.suppliersEmpty,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: context.palette.textSecondary),
                    )
                  else
                    for (final product in data.products) ...[
                      _ProductRow(
                        product: product,
                        onTap: () => _openProduct(context, ref, product, languageCode),
                      ),
                      if (product != data.products.last)
                        Divider(height: AppSpacing.lg, color: context.palette.border),
                    ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }

  Future<void> _openProduct(
    BuildContext context,
    WidgetRef ref,
    PublicProduct product,
    String languageCode,
  ) async {
    final args = (id: product.id, languageCode: languageCode);
    final detail = await ref.read(publicProductProvider(args).future);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ProductSheet(product: detail),
    );
    ref.invalidate(publicProductProvider(args));
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});

  final SupplierPublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 52,
                width: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.palette.surfaceSunken,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: context.palette.border),
                ),
                child: Text(
                  profile.name.characters.first,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.name, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          profile.verified ? Icons.verified_outlined : Icons.pending_outlined,
                          size: 14,
                          color: profile.verified ? AppColors.success : AppColors.warning,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          profile.verified ? l10n.verifiedBadge : l10n.pendingVerificationBadge,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: profile.verified ? AppColors.success : AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (profile.categoryNames.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final name in profile.categoryNames)
                  Chip(
                    label: Text(name, style: theme.textTheme.bodySmall),
                    backgroundColor: context.palette.surfaceSunken,
                    side: BorderSide(color: context.palette.border),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            (profile.address != null && profile.address!.isNotEmpty)
                ? profile.address!
                : profile.cityName,
            style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
          ),
          if (profile.businessHours != null && profile.businessHours!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${l10n.businessHoursLabel}: ${profile.businessHours}',
              style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.profile});

  final SupplierPublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = profile.phone.trim();
    final whatsapp = (profile.whatsapp.trim().isEmpty ? phone : profile.whatsapp.trim());
    final waNumber = whatsapp.startsWith('0') ? '2$whatsapp' : whatsapp;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.contactSupplier, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            phone,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: phone.isEmpty
                      ? null
                      : () => launchUrl(Uri(scheme: 'tel', path: phone)),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: Text(l10n.callNow),
                ),
              ),
              if (whatsapp.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse('https://wa.me/$waNumber'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: Text(l10n.whatsapp),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.onTap});

  final PublicProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final priceLabel = product.contactForPrice || product.priceMinor == null
        ? l10n.contactForPrice
        : formatMoney(product.priceMinor!);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (product.imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.input),
                child: Image.network(
                  absoluteApiUrl(product.imageUrl!),
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (context, _, __) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    [
                      if (product.categoryName.isNotEmpty) product.categoryName,
                      unitLabel(l10n, product.unit),
                      if (product.condition != null) conditionLabel(l10n, product.condition!),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: context.palette.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(priceLabel, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  product.available ? l10n.available : l10n.outOfStockLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: product.available ? AppColors.success : AppColors.danger,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductSheet extends StatelessWidget {
  const _ProductSheet({required this.product});

  final PublicProduct product;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final priceLabel = product.contactForPrice || product.priceMinor == null
        ? l10n.contactForPrice
        : formatMoney(product.priceMinor!);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            if (product.imageUrl != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  child: Image.network(
                    absoluteApiUrl(product.imageUrl!),
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, _, __) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Text(product.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              product.categoryName,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: context.palette.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            if (product.description.isNotEmpty) ...[
              Text(product.description, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
            ],
            _DetailLine(label: l10n.priceLabel, value: priceLabel),
            _DetailLine(
              label: l10n.minOrderLabel,
              value: '${formatCount(product.minOrderQuantity)} ${unitLabel(l10n, product.unit)}',
            ),
            _DetailLine(
              label: l10n.transactionTypeLabel,
              value: transactionLabel(l10n, product.transactionType),
            ),
            if (product.condition != null)
              _DetailLine(label: l10n.conditionFieldLabel, value: conditionLabel(l10n, product.condition!)),
            if (product.brand != null && product.brand!.isNotEmpty)
              _DetailLine(label: l10n.brandLabel, value: product.brand!),
            if (product.model != null && product.model!.isNotEmpty)
              _DetailLine(label: l10n.modelLabel, value: product.model!),
            _DetailLine(label: l10n.viewsLabel, value: formatCount(product.viewsCount)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              product.available ? l10n.available : l10n.outOfStockLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: product.available ? AppColors.success : AppColors.danger,
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: context.palette.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(value, style: theme.textTheme.bodyMedium, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

String unitLabel(AppLocalizations l10n, String unit) {
  switch (unit) {
    case 'KG':
      return l10n.unitKg;
    case 'CARTON':
      return l10n.unitCarton;
    case 'LITER':
      return l10n.unitLiter;
    case 'BOX':
      return l10n.unitBox;
    default:
      return l10n.unitPiece;
  }
}

String transactionLabel(AppLocalizations l10n, String type) {
  switch (type) {
    case 'RENT':
      return l10n.forRent;
    case 'SALE_AND_RENT':
      return l10n.saleAndRent;
    case 'NEGOTIABLE':
      return l10n.negotiableLabel;
    default:
      return l10n.forSale;
  }
}

String conditionLabel(AppLocalizations l10n, String condition) {
  switch (condition) {
    case 'USED':
      return l10n.conditionUsed;
    case 'REFURBISHED':
      return l10n.conditionRefurbished;
    default:
      return l10n.conditionNew;
  }
}
