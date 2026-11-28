import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'restaurant_jobs_repository.dart';

/// Mirrors the mandatory/optional split in the spec (§2-C).
class PostJobScreen extends ConsumerStatefulWidget {
  const PostJobScreen({super.key});

  @override
  ConsumerState<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends ConsumerState<PostJobScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _requirements = TextEditingController();
  final _workLocation = TextEditingController(text: 'طنطا');
  final _workingHours = TextEditingController();
  final _shiftDetails = TextEditingController();
  final _minExperience = TextEditingController();
  final _minAge = TextEditingController();
  final _maxAge = TextEditingController();
  final _salaryFrom = TextEditingController();
  final _salaryTo = TextEditingController();
  final _vacancies = TextEditingController(text: '1');
  final _contactNumber = TextEditingController();
  final _skills = TextEditingController();

  String _workType = 'FULL_TIME';
  String _salaryType = 'FIXED';
  String _cityId = 'cty_tanta';
  String _categoryId = 'jcat_fnb';
  bool _saving = false;
  String? _error;

  static const _cities = [
    ('cty_tanta', 'طنطا'),
    ('cty_mahalla', 'المحلة الكبرى'),
  ];

  static const _categories = [
    ('jcat_fnb', 'مطاعم ومقاهي'),
    ('jcat_service', 'خدمة العملاء'),
    ('jcat_kitchen', 'مطبخ'),
  ];

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _requirements,
      _workLocation,
      _workingHours,
      _shiftDetails,
      _minExperience,
      _minAge,
      _maxAge,
      _salaryFrom,
      _salaryTo,
      _vacancies,
      _contactNumber,
      _skills,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _minor(TextEditingController controller) {
    final value = int.tryParse(controller.text.replaceAll(RegExp(r'[^0-9]'), ''));
    return value == null ? null : value * 100;
  }

  int? _int(TextEditingController controller) {
    final raw = controller.text.trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw);
  }

  Future<void> _submit({required bool publish}) async {
    final l10n = context.l10n;
    if (_title.text.trim().length < 3 || _description.text.trim().length < 20 || _requirements.text.trim().length < 10) {
      setState(() => _error = l10n.errorGeneric);
      return;
    }
    if (_salaryType == 'FIXED' && _minor(_salaryFrom) == null) {
      setState(() => _error = l10n.salaryFrom);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'requirements': _requirements.text.trim(),
      'workType': _workType,
      'workLocation': _workLocation.text.trim(),
      'governorateId': 'gov_gharbia',
      'cityId': _cityId,
      'categoryId': _categoryId,
      'salaryType': _salaryType,
      'salaryPeriod': 'MONTHLY',
      'vacancies': _int(_vacancies) ?? 1,
      'skills': _skills.text
          .split(',')
          .map((skill) => skill.trim())
          .where((skill) => skill.isNotEmpty)
          .toList(growable: false),
      if (_workingHours.text.trim().isNotEmpty) 'workingHours': _workingHours.text.trim(),
      if (_shiftDetails.text.trim().isNotEmpty) 'shiftDetails': _shiftDetails.text.trim(),
      if (_minExperience.text.trim().isNotEmpty) 'minExperienceYears': _int(_minExperience),
      if (_minAge.text.trim().isNotEmpty) 'minAge': _int(_minAge),
      if (_maxAge.text.trim().isNotEmpty) 'maxAge': _int(_maxAge),
      if (_contactNumber.text.trim().isNotEmpty) 'contactNumber': _contactNumber.text.trim(),
      if (_salaryType == 'FIXED') 'salaryMinMinor': _minor(_salaryFrom),
      if (_salaryType == 'FIXED' && _minor(_salaryTo) != null) 'salaryMaxMinor': _minor(_salaryTo),
    };

    try {
      await ref.read(restaurantJobsRepositoryProvider).create(body, publish: publish);
      ref.invalidate(restaurantJobsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(publish ? l10n.jobPublishedMsg : l10n.jobSavedDraft)),
      );
      context.pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.postJob)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          AppTextField(label: l10n.jobTitleLabel, controller: _title, maxLength: 120),
          AppTextField(label: l10n.jobDescriptionLabel, controller: _description),
          AppTextField(label: l10n.requirementsLabel, controller: _requirements, helperText: l10n.jobRequirements),
          AppTextField(label: l10n.workLocationLabel, controller: _workLocation),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: DropdownButtonFormField<String>(
              initialValue: _cityId,
              decoration: InputDecoration(labelText: l10n.city),
              items: [
                for (final (id, name) in _cities) DropdownMenuItem(value: id, child: Text(name)),
              ],
              onChanged: (value) => setState(() => _cityId = value ?? _cityId),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: InputDecoration(labelText: l10n.allCategories),
              items: [
                for (final (id, name) in _categories) DropdownMenuItem(value: id, child: Text(name)),
              ],
              onChanged: (value) => setState(() => _categoryId = value ?? _categoryId),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: DropdownButtonFormField<String>(
              initialValue: _workType,
              decoration: InputDecoration(labelText: l10n.workTypeLabel),
              items: [
                DropdownMenuItem(value: 'FULL_TIME', child: Text(l10n.fullTime)),
                DropdownMenuItem(value: 'PART_TIME', child: Text(l10n.partTime)),
                DropdownMenuItem(value: 'SHIFT_BASED', child: Text(l10n.shiftWork)),
              ],
              onChanged: (value) => setState(() => _workType = value ?? _workType),
            ),
          ),
          if (_workType == 'SHIFT_BASED')
            AppTextField(label: l10n.shiftDetailsLabel, controller: _shiftDetails),
          AppTextField(label: l10n.workingHoursLabel, controller: _workingHours),
          AppTextField(
            label: l10n.minExperienceLabel,
            controller: _minExperience,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
          ),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: l10n.minAgeLabel,
                  controller: _minAge,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: AppTextField(label: l10n.maxAgeLabel, controller: _maxAge, keyboardType: TextInputType.number)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: DropdownButtonFormField<String>(
              initialValue: _salaryType,
              decoration: InputDecoration(labelText: l10n.salaryTypeLabel),
              items: [
                DropdownMenuItem(value: 'FIXED', child: Text(l10n.salaryFixed)),
                DropdownMenuItem(value: 'NEGOTIABLE', child: Text(l10n.salaryNegotiable)),
                DropdownMenuItem(value: 'BASED_ON_EXPERIENCE', child: Text(l10n.salaryExperience)),
              ],
              onChanged: (value) => setState(() => _salaryType = value ?? _salaryType),
            ),
          ),
          if (_salaryType == 'FIXED')
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: l10n.salaryFrom,
                    controller: _salaryFrom,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: AppTextField(label: l10n.salaryTo, controller: _salaryTo, keyboardType: TextInputType.number)),
              ],
            ),
          AppTextField(
            label: l10n.vacanciesLabel,
            controller: _vacancies,
            keyboardType: TextInputType.number,
          ),
          AppTextField(label: l10n.contactNumberLabel, controller: _contactNumber, keyboardType: TextInputType.phone),
          AppTextField(
            label: l10n.skillsLabel,
            controller: _skills,
            helperText: '${l10n.skills} (${l10n.add})',
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_error!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.danger)),
          ],
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: l10n.publishNow, loading: _saving, onPressed: () => _submit(publish: true)),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: _saving ? null : () => _submit(publish: false),
            child: Text(l10n.saveDraft),
          ),
        ],
      ),
    );
  }
}
