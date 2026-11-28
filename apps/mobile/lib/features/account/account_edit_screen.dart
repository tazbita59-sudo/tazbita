import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/session_controller.dart';
import '../../core/l10n/l10n.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import 'account_repository.dart';

/// Edit the restaurant / supplier account: business name, contact number,
/// the person's name, profile photo and the cover banner.
class AccountEditScreen extends ConsumerStatefulWidget {
  const AccountEditScreen({super.key});

  @override
  ConsumerState<AccountEditScreen> createState() => _AccountEditScreenState();
}

class _AccountEditScreenState extends ConsumerState<AccountEditScreen> {
  final _name = TextEditingController();
  final _ownerName = TextEditingController();
  final _phone = TextEditingController();

  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  AccountProfile? _profile;

  @override
  void dispose() {
    _name.dispose();
    _ownerName.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _fill(AccountProfile profile) {
    if (_loaded) return;
    _loaded = true;
    _profile = profile;
    _name.text = profile.name;
    _ownerName.text = profile.ownerName;
    _phone.text = profile.ownerPhone;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final languageCode = Localizations.localeOf(context).languageCode;
    final account = ref.watch(accountProfileProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.editAccount)),
      body: account.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StateMessage(
          icon: Icons.wifi_off_outlined,
          title: l10n.errorGeneric,
          body: error is ApiException ? error.messageFor(languageCode) : l10n.errorNetwork,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(accountProfileProvider),
        ),
        data: (profile) {
          _fill(profile);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              _PhotoAndCover(
                profile: profile,
                uploading: _uploading,
                onPickPhoto: () => _pickImage(cover: false),
                onPickCover: () => _pickImage(cover: true),
              ),
              const SizedBox(height: AppSpacing.lg),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.accountDetails, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: l10n.businessNameLabel,
                      controller: _name,
                      maxLength: 120,
                      textInputAction: TextInputAction.next,
                    ),
                    AppTextField(
                      label: l10n.ownerNameLabel,
                      controller: _ownerName,
                      maxLength: 120,
                      textInputAction: TextInputAction.next,
                    ),
                    AppTextField(
                      label: l10n.phone,
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      maxLength: 15,
                      helperText: l10n.phoneHint,
                      textInputAction: TextInputAction.done,
                    ),
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.danger),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    PrimaryButton(
                      label: l10n.save,
                      loading: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final profile = _profile;
    if (profile == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(accountRepositoryProvider);
      final name = _name.text.trim();
      final ownerName = _ownerName.text.trim();
      final phone = _phone.text.trim();

      if (name.isNotEmpty && name != profile.name) await repo.saveBusiness(name: name);
      if (ownerName.isNotEmpty && ownerName != profile.ownerName) {
        await repo.saveUser(fullName: ownerName);
      }
      if (phone.isNotEmpty && phone != profile.ownerPhone) await repo.saveUser(phone: phone);

      ref.invalidate(accountProfileProvider);
      await ref.read(sessionControllerProvider.notifier).refreshSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.saved)));
      Navigator.of(context).maybePop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickImage({required bool cover}) async {
    final l10n = context.l10n;
    final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
    final files = result?.files ?? const <PlatformFile>[];
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = file.bytes;
    if (bytes == null) return;

    final limit = cover ? 4 * 1024 * 1024 : 2 * 1024 * 1024;
    if (bytes.length > limit) {
      setState(() => _error = cover ? l10n.coverTooLarge : l10n.avatarTooLarge);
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
      _uploading = true;
      _error = null;
    });
    try {
      final repo = ref.read(accountRepositoryProvider);
      if (cover) {
        await repo.uploadCover(filename: file.name, mimeType: mimeType, bytes: bytes);
      } else {
        await repo.uploadAvatar(filename: file.name, mimeType: mimeType, bytes: bytes);
      }
      ref.invalidate(accountProfileProvider);
      await ref.read(sessionControllerProvider.notifier).refreshSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(cover ? l10n.coverSaved : l10n.avatarSaved)),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.messageFor(Localizations.localeOf(context).languageCode));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }
}

class _PhotoAndCover extends ConsumerWidget {
  const _PhotoAndCover({
    required this.profile,
    required this.uploading,
    required this.onPickPhoto,
    required this.onPickCover,
  });

  final AccountProfile profile;
  final bool uploading;
  final VoidCallback onPickPhoto;
  final VoidCallback onPickCover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final cover = ref.watch(accountCoverProvider(profile.coverUpdatedAt)).valueOrNull;
    final photo = ref.watch(accountAvatarProvider(profile.avatarUpdatedAt)).valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: SizedBox(
            height: 132,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cover == null)
                  ColoredBox(color: context.palette.surfaceSunken)
                else
                  Image.memory(cover, fit: BoxFit.cover, gaplessPlayback: true),
                if (uploading)
                  const ColoredBox(
                    color: Colors.black38,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: FilledButton.tonalIcon(
                      onPressed: uploading ? null : onPickCover,
                      icon: const Icon(Icons.photo_size_select_actual_outlined, size: 16),
                      label: Text(l10n.changeCover),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: context.palette.surfaceSunken,
                backgroundImage: photo == null ? null : MemoryImage(photo),
                child: photo != null
                    ? null
                    : Text(
                        profile.ownerName.isEmpty ? ' ' : profile.ownerName.substring(0, 1),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  l10n.profilePhoto,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: uploading ? null : onPickPhoto,
                child: Text(l10n.changePhoto),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
