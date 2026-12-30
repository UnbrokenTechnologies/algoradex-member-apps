import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/image_compressor.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';
import 'package:algoradex_member_mobile/core/widgets/status_badge.dart';
import 'package:algoradex_member_mobile/data/models/member_extras.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _docNumCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _docType = 'Passport';
  Uint8List? _frontBytes;
  Uint8List? _backBytes;
  String? _signedFrontUrl;
  String? _signedBackUrl;
  String? _loadedKycKey;
  bool _compressingFront = false;
  bool _compressingBack = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _docNumCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSignedPreviews(KycRecord kyc) async {
    final key = '${kyc.docFrontUrl}|${kyc.docBackUrl}';
    if (_loadedKycKey == key) return;
    _loadedKycKey = key;
    final repo = ref.read(memberRepositoryProvider);
    final front = kyc.docFrontUrl != null
        ? await repo.createKycSignedUrl(kyc.docFrontUrl!)
        : null;
    final back = kyc.docBackUrl != null
        ? await repo.createKycSignedUrl(kyc.docBackUrl!)
        : null;
    if (!mounted) return;
    setState(() {
      _signedFrontUrl = front;
      _signedBackUrl = back;
    });
  }

  Future<void> _pickImage(String side, ImageSource source) async {
    setState(() {
      _error = null;
      if (side == 'front') _compressingFront = true;
      if (side == 'back') _compressingBack = true;
    });

    try {
      final picked = await _picker.pickImage(source: source);
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      if (rawBytes.lengthInBytes > KycImageCompressor.maxUploadBytes) {
        setState(() {
          _error =
              'Image is ${KycImageCompressor.formatBytes(rawBytes.lengthInBytes)} — maximum allowed is 5 MB.';
        });
        return;
      }

      final compressed = KycImageCompressor.compressToJpeg(rawBytes);
      if (!mounted) return;
      setState(() {
        if (side == 'front') _frontBytes = compressed;
        if (side == 'back') _backBytes = compressed;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${side == 'front' ? 'Front' : 'Back'} image ready (${KycImageCompressor.formatBytes(compressed.lengthInBytes)})',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e.toString().replaceFirst('ArgumentError: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _compressingFront = false;
          _compressingBack = false;
        });
      }
    }
  }

  Future<void> _chooseSource(String side) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) {
      await _pickImage(side, source);
    }
  }

  Future<void> _submit(KycRecord? existing) async {
    if (_saving || _compressingFront || _compressingBack) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;

    final existingFront = existing?.docFrontUrl;
    final existingBack = existing?.docBackUrl;
    if (_frontBytes == null &&
        (existingFront == null || existingFront.isEmpty)) {
      setState(() => _error = 'Please upload the front side of your document.');
      return;
    }
    if (_backBytes == null && (existingBack == null || existingBack.isEmpty)) {
      setState(() => _error = 'Please upload the back side of your document.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .ensureUnblockedBeforeAction();
      final repo = ref.read(memberRepositoryProvider);
      final frontPath = _frontBytes != null
          ? await repo.uploadKycImage(
              userId: uid,
              side: 'front',
              bytes: _frontBytes!,
            )
          : existingFront!;
      final backPath = _backBytes != null
          ? await repo.uploadKycImage(
              userId: uid,
              side: 'back',
              bytes: _backBytes!,
            )
          : existingBack!;

      await repo.submitKyc(
        userId: uid,
        fullName: _nameCtrl.text.trim(),
        docType: _docType,
        docNumber: _docNumCtrl.text.trim(),
        frontPath: frontPath,
        backPath: backPath,
      );

      _frontBytes = null;
      _backBytes = null;
      _loadedKycKey = null;
      ref.invalidate(kycProvider);
      ref.invalidate(profileProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('KYC submitted for review')));
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final kycAsync = ref.watch(kycProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('KYC Verification')),
      body: SafeArea(
        child: kycAsync.when(
          loading: () => const AsyncStateView(
            kind: ViewStateKind.loading,
            title: 'Loading KYC status…',
          ),
          error: (_, _) => AsyncStateView(
            kind: ViewStateKind.error,
            title: 'KYC details unavailable',
            onRetry: () => ref.invalidate(kycProvider),
          ),
          data: (kyc) {
            if (kyc != null) {
              _loadSignedPreviews(kyc);
              if (_nameCtrl.text.isEmpty && _docNumCtrl.text.isEmpty) {
                _nameCtrl.text = kyc.fullName;
                _docType = KycRecord.supportedDocTypes.contains(kyc.docType)
                    ? kyc.docType
                    : 'Passport';
                _docNumCtrl.text = kyc.docNumber;
              }
            } else if (_nameCtrl.text.isEmpty && profile?.fullName != null) {
              _nameCtrl.text = profile!.fullName!;
            }

            final status = kyc?.status ?? 'not_submitted';
            final rejectCount = kyc?.rejectCount ?? 0;
            final attemptsLeft = kyc?.attemptsLeft ?? 3;
            final locked =
                (kyc?.isLocked ?? false) || (profile?.isBlocked ?? false);

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Identity Verification',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    StatusBadge.fromStatus(status),
                  ],
                ),
                const SizedBox(height: 12),

                if (status == 'pending')
                  const _KycNoticeBanner(
                    tone: BadgeTone.warning,
                    text: 'Your application is under review. Editing and new uploads are locked until review completes.',
                  )
                else if (status == 'approved')
                  const _KycNoticeBanner(
                    tone: BadgeTone.success,
                    text: 'Your KYC is approved and verified.',
                  )
                else if (status == 'rejected' && attemptsLeft > 0)
                  _KycNoticeBanner(
                    tone: BadgeTone.danger,
                    text:
                        'Application rejected ($rejectCount of 3). You have $attemptsLeft attempt${attemptsLeft == 1 ? '' : 's'} remaining before your account is blocked.',
                  )
                else if (attemptsLeft == 0 && status != 'approved')
                  const _KycNoticeBanner(
                    tone: BadgeTone.danger,
                    text: 'Application rejected 3 times. KYC submission is permanently locked; contact support.',
                  ),

                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            enabled: !locked && !_saving,
                            decoration: const InputDecoration(
                              labelText: 'Full Legal Name',
                            ),
                            validator: (v) {
                              if ((v ?? '').trim().isEmpty) {
                                return 'Enter your full legal name';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            value: _docType,
                            decoration: const InputDecoration(
                              labelText: 'Document Type',
                            ),
                            items: KycRecord.supportedDocTypes
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t),
                                  ),
                                )
                                .toList(),
                            onChanged: (locked || _saving)
                                ? null
                                : (val) {
                                    if (val == null) return;
                                    setState(() {
                                      _docType = val;
                                      _docNumCtrl.clear();
                                    });
                                  },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _docNumCtrl,
                            enabled: !locked && !_saving,
                            keyboardType: _docType == 'Aadhaar Card'
                                ? TextInputType.number
                                : TextInputType.text,
                            inputFormatters: _docType == 'Aadhaar Card'
                                ? [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(12),
                                  ]
                                : null,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: _docType == 'Aadhaar Card'
                                  ? 'Aadhaar Number (12 digits)'
                                  : 'Document Number',
                              helperText: _docType == 'Aadhaar Card'
                                  ? '${_docNumCtrl.text.length}/12 digits'
                                  : null,
                            ),
                            validator: (v) {
                              final t = v?.trim() ?? '';
                              if (t.isEmpty) return 'Enter document number';
                              if (_docType == 'Aadhaar Card' &&
                                  !RegExp(r'^\d{12}$').hasMatch(t)) {
                                return 'Aadhaar number must be exactly 12 digits';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),
                          _DocImageBox(
                            label: 'Document Front Side',
                            localBytes: _frontBytes,
                            signedUrl: _signedFrontUrl,
                            busy: _compressingFront,
                            locked: locked,
                            onPick: () => _chooseSource('front'),
                            onClear: () => setState(() => _frontBytes = null),
                          ),
                          const SizedBox(height: 14),
                          _DocImageBox(
                            label: 'Document Back Side',
                            localBytes: _backBytes,
                            signedUrl: _signedBackUrl,
                            busy: _compressingBack,
                            locked: locked,
                            onPick: () => _chooseSource('back'),
                            onClear: () => setState(() => _backBytes = null),
                          ),
                          if (!locked) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Each image up to 5 MB is compressed to ~300 KB JPEG before private upload.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                          if (!locked) ...[
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed:
                                  (_saving ||
                                      _compressingFront ||
                                      _compressingBack)
                                  ? null
                                  : () => _submit(kyc),
                              child: _saving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      status == 'rejected'
                                          ? 'Resubmit for Review'
                                          : 'Submit for Review',
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _KycNoticeBanner extends StatelessWidget {
  const _KycNoticeBanner({required this.tone, required this.text});
  final BadgeTone tone;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (tone) {
      BadgeTone.success => AppColors.successLight,
      BadgeTone.warning => AppColors.warningLight,
      BadgeTone.danger => theme.colorScheme.error,
      _ => theme.colorScheme.primary,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(text, style: theme.textTheme.bodyMedium),
    );
  }
}

class _DocImageBox extends StatelessWidget {
  const _DocImageBox({
    required this.label,
    required this.localBytes,
    required this.signedUrl,
    required this.busy,
    required this.locked,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final Uint8List? localBytes;
  final String? signedUrl;
  final bool busy;
  final bool locked;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Container(
          height: 160,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: busy
              ? const Center(child: CircularProgressIndicator())
              : localBytes != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(localBytes!, fit: BoxFit.contain),
                    if (!locked)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: IconButton.filledTonal(
                          tooltip: 'Remove selected image',
                          onPressed: onClear,
                          icon: const Icon(Icons.close),
                        ),
                      ),
                  ],
                )
              : signedUrl != null
              ? Image.network(
                  signedUrl!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Text('Previously uploaded document')),
                )
              : Center(
                  child: Text(
                    'No image selected',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
        ),
        if (!locked) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onPick,
                  icon: const Icon(Icons.upload_outlined, size: 18),
                  label: Text(
                    localBytes != null || signedUrl != null
                        ? 'Replace Image'
                        : 'Camera / Gallery',
                  ),
                ),
              ),
              if (localBytes != null) ...[
                const SizedBox(width: 10),
                Text(
                  KycImageCompressor.formatBytes(localBytes!.lengthInBytes),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
