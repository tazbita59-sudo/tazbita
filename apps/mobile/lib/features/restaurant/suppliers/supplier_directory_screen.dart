import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/formatting.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'supplier_directory_repository.dart';

/// Restaurant → supplier directory (spec §4). Browsing is a directory, not a
/// shop: no cart, no checkout — the restaurant calls or messages the supplier.
class SupplierDirectoryScreen extends ConsumerStatefulWidget {
  const SupplierDirectoryScreen({super.key});

  @override
  ConsumerState<SupplierDirectoryScreen> createState() => _SupplierDirectoryScreenState();
}

class _SupplierDirectoryScreenState extends ConsumerState<SupplierDirectoryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _categoryId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final query = (q: _query, categoryId: _categoryId, languageCode: languageCode);
    final feed = ref.watch(supplierDirectoryProvider(query));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.suppliersTitle)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(supplierDirectoryProvider(query)),
        child: feed.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StateMessage(
            icon: Icons.wifi_off_outlined,
            title: l10n.errorGeneric,
            body: error is ApiException
                ? error.messageFor(languageCode)
                : l10n.errorNetwork,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(supplierDirectoryProvider(query)),
          ),
          data: (data) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: [
                _SearchField(
                  controller: _searchController,
                  hint: l10n.searchSuppliersHint,
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (data.categories.isNotEmpty)
                  _CategoryStrip(
                    categories: data.categories,
                    selectedId: _categoryId,
                    allLabel: l10n.allCategories,
                    onSelected: (id) => setState(() => _categoryId = id),
                  ),
                const SizedBox(height: AppSpacing.md),
                if (data.suppliers.isEmpty)
                  StateMessage(
                    icon: Icons.storefront_outlined,
                    title: l10n.suppliersEmpty,
                    body: l10n.suppliersBody,
                  )
                else ...[
                  Text(
                    data.suppliers.length == 1
                        ? l10n.supplierUnitOne
                        : '${formatCount(data.suppliers.length)} ${l10n.suppliersUnit}',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: context.palette.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final supplier in data.suppliers) ...[
                    _SupplierCard(supplier: supplier),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.hint, required this.onChanged});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_outlined, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_outlined, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
      ),
    );
  }
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({
    required this.categories,
    required this.selectedId,
    required this.allLabel,
    required this.onSelected,
  });

  final List<({String id, String name})> categories;
  final String? selectedId;
  final String allLabel;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final isAll = index == 0;
          final category = isAll ? null : categories[index - 1];
          final selected = isAll ? selectedId == null : selectedId == category!.id;
          return ChoiceChip(
            label: Text(isAll ? allLabel : category!.name),
            selected: selected,
            onSelected: (_) => onSelected(isAll ? null : category!.id),
          );
        },
      ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.supplier});

  final SupplierCardData supplier;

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
              _Avatar(name: supplier.name),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(supplier.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    if (supplier.verified)
                      _VerifiedLine(label: l10n.verifiedBadge)
                    else
                      Text(
                        l10n.pendingVerificationBadge,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: context.palette.textTertiary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (supplier.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              supplier.description,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: context.palette.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final name in supplier.categoryNames.take(3))
                Chip(
                  label: Text(name, style: theme.textTheme.bodySmall),
                  backgroundColor: context.palette.surfaceSunken,
                  side: BorderSide(color: context.palette.border),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${supplier.productCount == 1 ? l10n.productCountUnitOne : '${formatCount(supplier.productCount)} ${l10n.productCountUnit}'}'
            '${supplier.cityName.isEmpty ? '' : ' · ${supplier.cityName}'}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => context.push('/restaurant/suppliers/${supplier.id}'),
              child: Text(l10n.viewSupplier),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      width: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.palette.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: context.palette.border),
      ),
      child: Text(
        name.characters.first,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}

class _VerifiedLine extends StatelessWidget {
  const _VerifiedLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.verified_outlined, size: 14, color: AppColors.success),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: AppColors.success),
        ),
      ],
    );
  }
}
