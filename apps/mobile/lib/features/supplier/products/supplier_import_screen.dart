import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'supplier_products_repository.dart';

/// Bulk product import from the platform's Excel template.
///
/// The sheet shape is fixed server-side; this screen explains the columns, hands
/// out the template and shows the per-row report that comes back.
class SupplierImportScreen extends ConsumerStatefulWidget {
  const SupplierImportScreen({super.key});

  @override
  ConsumerState<SupplierImportScreen> createState() => _SupplierImportScreenState();
}

class _SupplierImportScreenState extends ConsumerState<SupplierImportScreen> {
  bool _uploading = false;
  String? _error;
  ProductImportReport? _report;

  Future<void> _downloadTemplate() async {
    final uri = Uri.parse(absoluteApiUrl('/api/v1/public/product-import-template'));
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _pickAndUpload() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;

    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'xls', 'csv'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return;
    if (bytes.length > 4 * 1024 * 1024) {
      setState(() => _error = l10n.importFileTooLarge);
      return;
    }

    setState(() {
      _uploading = true;
      _error = null;
      _report = null;
    });
    try {
      final report = await ref.read(supplierProductsRepositoryProvider).importSheet(
            filename: file.name,
            contentBase64: base64Encode(bytes),
          );
      ref.invalidate(supplierProductsProvider);
      if (!mounted) return;
      setState(() => _report = report);
      messenger.showSnackBar(
        SnackBar(content: Text('${l10n.importDone}: ${report.imported}')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(languageCode));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final columns = <({String title, String hint})>[
      (title: l10n.importColumnName, hint: l10n.importColumnNameHint),
      (title: l10n.importColumnCategory, hint: l10n.importColumnCategoryHint),
      (title: l10n.importColumnUnit, hint: l10n.importColumnUnitHint),
      (title: l10n.importColumnPrice, hint: l10n.importColumnPriceHint),
      (title: l10n.importColumnMinOrder, hint: l10n.importColumnMinOrderHint),
      (title: l10n.importColumnAvailability, hint: l10n.importColumnAvailabilityHint),
      (title: l10n.importColumnDescription, hint: l10n.importColumnDescriptionHint),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.importTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.importIntro, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _downloadTemplate,
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: Text(l10n.downloadTemplate),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.importTemplateNote,
                  style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.importColumnsTitle, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                for (final column in columns) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(column.title, style: theme.textTheme.bodyMedium),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 3,
                        child: Text(
                          column.hint,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: context.palette.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_error != null) ...[
            SectionCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(_error!, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (_report != null) ...[
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.importResultTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l10n.importedCount}: ${_report!.imported}',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: AppColors.success),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${l10n.failedCount}: ${_report!.failed}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _report!.failed == 0
                                ? context.palette.textSecondary
                                : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_report!.errors.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    for (final error in _report!.errors)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Text(
                          '${l10n.rowLabel} ${error.row}: ${error.message}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: context.palette.textSecondary),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          PrimaryButton(
            label: _uploading ? l10n.importUploading : l10n.chooseFile,
            loading: _uploading,
            onPressed: _uploading ? null : _pickAndUpload,
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}
