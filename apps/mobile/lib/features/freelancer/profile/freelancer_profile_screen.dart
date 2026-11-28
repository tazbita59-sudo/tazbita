import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session_controller.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../core/platform/document_opener.dart' as document_opener;
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import 'freelancer_profile_repository.dart';

const _allowedExtensions = ['pdf', 'doc', 'docx'];

class _Avatar extends ConsumerWidget {
  const _Avatar({required this.hasAvatar, required this.updatedAt, required this.initial});

  final bool hasAvatar;
  final String? updatedAt;
  final String initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasAvatar) {
      return CircleAvatar(
        radius: 32,
        backgroundColor: context.palette.surfaceSunken,
        child: Icon(Icons.person_outline, size: 30, color: context.palette.textTertiary),
      );
    }
    return _AvatarImage(updatedAt: updatedAt ?? '', initial: initial);
  }
}

/// The photo is decoded once at avatar size — never at the camera's full
/// resolution — which keeps the profile tab responsive on big uploads.
class _AvatarImage extends ConsumerWidget {
  const _AvatarImage({required this.updatedAt, required this.initial});

  final String updatedAt;
  final String initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(avatarBytesProvider(updatedAt));
    return bytes.maybeWhen(
      data: (data) => ClipOval(
        child: Image.memory(
          data,
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          cacheWidth: 160,
          cacheHeight: 160,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _initialAvatar(context),
        ),
      ),
      orElse: () => _initialAvatar(context),
    );
  }

  Widget _initialAvatar(BuildContext context) => CircleAvatar(
        radius: 32,
        backgroundColor: context.palette.surfaceSunken,
        child: Text(initial),
      );
}

String _mimeFor(String extension) => switch (extension.toLowerCase()) {
      'pdf' => 'application/pdf',
      'doc' => 'application/msword',
      _ => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    };

class FreelancerProfileScreen extends ConsumerWidget {
  const FreelancerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profile = ref.watch(freelancerProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myProfile),
        actions: [
          IconButton(
            tooltip: l10n.navProfile,
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () => GoRouter.of(context).go('/freelancer/profile/settings'),
          ),
        ],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException
              ? error.messageFor(Localizations.localeOf(context).languageCode)
              : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(freelancerProfileProvider),
        ),
        data: (data) => _ProfileForm(profile: data),
      ),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.profile});

  final FreelancerProfile profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final TextEditingController _headline;
  late final TextEditingController _bio;
  late final TextEditingController _years;
  late final TextEditingController _salary;
  late final TextEditingController _skill;
  late List<String> _skills;
  late String _availability;
  late List<String> _employmentTypes;
  bool _saving = false;
  bool _uploading = false;
  bool _uploadingAvatar = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _headline = TextEditingController(text: profile.headline);
    _bio = TextEditingController(text: profile.bio);
    _years = TextEditingController(text: profile.experienceYears.toString());
    _salary = TextEditingController(
      text: profile.expectedSalaryMinor == null ? '' : (profile.expectedSalaryMinor! ~/ 100).toString(),
    );
    _skill = TextEditingController();
    _skills = [...profile.skills];
    _availability = profile.availability;
    _employmentTypes = [...profile.employmentTypes];
    if (!profile.hasAvatar) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askForPhoto());
    }
  }

  /// The photo is mandatory, so it is asked for as soon as the profile opens —
  /// before the user spends time filling anything else in.
  Future<void> _askForPhoto() async {
    if (!mounted || widget.profile.hasAvatar) return;
    final l10n = context.l10n;
    final add = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.profilePhoto),
        content: Text(l10n.avatarRequired),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.addPhoto),
          ),
        ],
      ),
    );
    if (add == true) await _pickAvatar();
  }

  @override
  void dispose() {
    _headline.dispose();
    _bio.dispose();
    _years.dispose();
    _salary.dispose();
    _skill.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (!widget.profile.hasAvatar) {
      setState(() => _error = l10n.avatarRequired);
      await _askForPhoto();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(freelancerProfileRepositoryProvider).save({
        'headline': _headline.text.trim(),
        'bio': _bio.text.trim(),
        'skills': _skills,
        'experienceYears': int.tryParse(_years.text.trim()) ?? 0,
        'expectedSalaryMinor': _salary.text.trim().isEmpty
            ? null
            : (int.tryParse(_salary.text.trim()) ?? 0) * 100,
        'availability': _availability,
        'employmentTypes': _employmentTypes,
      });
      ref.invalidate(freelancerProfileProvider);
      await ref.read(sessionControllerProvider.notifier).refreshSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.saved)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAvatar() async {
    final l10n = context.l10n;
    final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
    final files = result?.files ?? const <PlatformFile>[];
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = file.bytes;
    if (bytes == null) return;

    if (bytes.length > 2 * 1024 * 1024) {
      setState(() => _error = l10n.avatarTooLarge);
      return;
    }
    final extension = (file.extension ?? '').toLowerCase();
    final mimeType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => '',
    };
    if (mimeType.isEmpty) {
      setState(() => _error = l10n.avatarWrongType);
      return;
    }

    setState(() {
      _uploadingAvatar = true;
      _error = null;
    });
    try {
      await ref.read(freelancerProfileRepositoryProvider).uploadAvatar(
            filename: file.name,
            mimeType: mimeType,
            bytes: bytes,
          );
      ref.invalidate(freelancerProfileProvider);
      await ref.read(sessionControllerProvider.notifier).refreshSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.avatarSaved)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _pickCv() async {
    final l10n = context.l10n;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: _allowedExtensions,
      withData: true,
    );
    final files = result?.files ?? const <PlatformFile>[];
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = file.bytes;
    if (bytes == null) return;

    if (bytes.length > 5 * 1024 * 1024) {
      setState(() => _error = l10n.cvTooLarge);
      return;
    }
    final extension = file.extension?.toLowerCase() ?? '';
    if (!_allowedExtensions.contains(extension)) {
      setState(() => _error = l10n.cvWrongType);
      return;
    }

    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await ref.read(freelancerProfileRepositoryProvider).uploadCv(
            filename: file.name,
            mimeType: _mimeFor(extension),
            bytes: bytes,
          );
      ref.invalidate(freelancerProfileProvider);
      await ref.read(sessionControllerProvider.notifier).refreshSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.cvUploaded)));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openCv(CvDocument cv) async {
    final l10n = context.l10n;
    final url = cv.viewUrl ?? cv.downloadPath;
    final opened = await document_opener.openDocumentUrl(absoluteApiUrl(url));
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.cvOpenFailed)));
    }
  }

  void _addSkill() {
    final value = _skill.text.trim();
    if (value.isEmpty || _skills.contains(value)) return;
    setState(() {
      _skills = [..._skills, value];
      _skill.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final cv = widget.profile.cv;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      children: [
        // ── photo (required) ────────────────────────────
        SectionCard(
          child: Row(
            children: [
              _Avatar(
                hasAvatar: widget.profile.hasAvatar,
                updatedAt: widget.profile.avatarUpdatedAt,
                initial: widget.profile.fullName.isEmpty ? ' ' : widget.profile.fullName.substring(0, 1),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.profilePhoto, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!widget.profile.hasAvatar) ...const [
                          Padding(
                            padding: EdgeInsets.only(top: 2, left: 2, right: 4),
                            child: Icon(Icons.error_outline, size: 15, color: AppColors.danger),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            widget.profile.hasAvatar ? l10n.avatarSaved : l10n.avatarRequired,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: widget.profile.hasAvatar ? context.palette.textSecondary : AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: _uploadingAvatar ? null : _pickAvatar,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(
                        _uploadingAvatar
                            ? l10n.loading
                            : (widget.profile.hasAvatar ? l10n.changePhoto : l10n.addPhoto),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.profileCompleteness, style: theme.textTheme.titleMedium),
                  ),
                  Text('${widget.profile.completenessPct}%', style: theme.textTheme.titleLarge),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: widget.profile.completenessPct / 100,
                  minHeight: 8,
                  backgroundColor: context.palette.surfaceSunken,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // ── CV ────────────────────────────────────────────────────────────
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.cvSection, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              if (cv == null)
                Text(
                  l10n.cvMissing,
                  style: theme.textTheme.bodyMedium?.copyWith(color: context.palette.textSecondary),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.description_outlined, size: 18, color: AppColors.success),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(cv.filename, style: theme.textTheme.bodyMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${(cv.sizeBytes / 1024).toStringAsFixed(0)} KB · '
                      '${l10n.cvUploadedAt} ${cv.uploadedAt.toLocal().toString().split(' ').first}',
                      style: theme.textTheme.bodySmall?.copyWith(color: context.palette.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () => _openCv(cv),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(l10n.openCv),
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: cv == null ? l10n.uploadCv : l10n.replaceCv,
                loading: _uploading,
                onPressed: _pickCv,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // ── professional details ──────────────────────────────────────────
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.myProfile, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              AppTextField(label: l10n.headline, controller: _headline),
              AppTextField(label: l10n.aboutYou, controller: _bio, maxLength: 1000),
              AppTextField(
                label: l10n.experienceYears,
                controller: _years,
                keyboardType: TextInputType.number,
              ),
              AppTextField(
                label: l10n.expectedSalary,
                controller: _salary,
                keyboardType: TextInputType.number,
              ),
              Text(l10n.availability, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final option in const ['IMMEDIATE', 'TWO_WEEKS', 'ONE_MONTH'])
                    ChoiceChip(
                      label: Text(switch (option) {
                        'TWO_WEEKS' => l10n.availableTwoWeeks,
                        'ONE_MONTH' => l10n.availableMonth,
                        _ => l10n.availableImmediate,
                      }),
                      selected: _availability == option,
                      onSelected: (_) => setState(() => _availability = option),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.employmentType, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final option in const ['FULL_TIME', 'PART_TIME', 'SHIFT'])
                    FilterChip(
                      label: Text(switch (option) {
                        'PART_TIME' => l10n.partTime,
                        'SHIFT' => l10n.shiftWork,
                        _ => l10n.fullTime,
                      }),
                      selected: _employmentTypes.contains(option),
                      onSelected: (selected) => setState(() {
                        _employmentTypes = selected
                            ? [..._employmentTypes, option]
                            : _employmentTypes.where((type) => type != option).toList();
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // ── skills ────────────────────────────────────────────────────────
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.skills, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(label: l10n.skills, controller: _skill, helperText: l10n.skillHint),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    // The theme gives buttons an infinite minimum width so they
                    // stretch in columns; inside a Row that has no width bound
                    // it throws during layout and freezes the tab, so the
                    // button is sized to its label here.
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                      onPressed: _addSkill,
                      child: Text(l10n.add),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final skill in _skills)
                    InputChip(
                      label: Text(skill),
                      onDeleted: () => setState(
                        () => _skills = _skills.where((value) => value != skill).toList(),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(_error!, style: const TextStyle(color: AppColors.danger)),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(label: l10n.save, loading: _saving, onPressed: _save),
        const SizedBox(height: AppSpacing.xl),
        const PoweredBy(),
      ],
    );
  }
}
