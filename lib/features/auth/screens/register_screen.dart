import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/config/app_config.dart';
import 'package:algoradex_member_mobile/core/constants/countries.dart';
import 'package:algoradex_member_mobile/core/widgets/algoradex_logo.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.initialReferralCode});

  final String? initialReferralCode;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _sponsorCtrl = TextEditingController();

  String _countryCode = 'IN';
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  bool _busy = false;
  bool _confirmationSent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final pendingRef =
        widget.initialReferralCode ??
        ref.read(authControllerProvider).pendingReferralCode;
    if (pendingRef != null && pendingRef.isNotEmpty) {
      _sponsorCtrl.text = pendingRef.toUpperCase();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _mobileCtrl.dispose();
    _passwordCtrl.dispose();
    _sponsorCtrl.dispose();
    super.dispose();
  }

  CountryPhoneRule get _selectedCountry =>
      findCountryByCode(_countryCode) ?? kCountries.first;

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_acceptedTerms) {
      setState(
        () =>
            _error = 'Please accept the Terms & Conditions and Privacy Policy.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final country = _selectedCountry;
      final mobileDigits = _mobileCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
      final sponsor = _sponsorCtrl.text.trim().toUpperCase();

      final outcome = await ref
          .read(authGatewayProvider)
          .signUp(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
            fullName: _nameCtrl.text.trim(),
            countryName: country.name,
            phone: '${country.dial} $mobileDigits',
            sponsorCode: sponsor.isEmpty ? null : sponsor,
            redirectTo: AppConfig.mobileRedirectUri,
          );

      if (outcome.requiresEmailConfirmation && !outcome.hasActiveSession) {
        setState(() {
          _confirmationSent = true;
        });
      } else {
        await ref.read(authControllerProvider.notifier).refreshAccessCheck();
      }
    } catch (e) {
      setState(() {
        _error = e
            .toString()
            .replaceFirst('AuthException: ', '')
            .replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final country = _selectedCountry;
    final mobileHint = country.min == country.max
        ? '${country.name}: ${country.min} digits after ${country.dial}'
        : '${country.name}: ${country.min}-${country.max} digits after ${country.dial}';

    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _confirmationSent
                  ? Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(child: AlgoradexFullLogo(width: 140)),
                            const SizedBox(height: 20),
                            Icon(
                              Icons.mark_email_read_outlined,
                              size: 44,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Confirm your email',
                              style: theme.textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'We sent a confirmation link to ${_emailCtrl.text.trim()}. Open the link from your inbox to activate your account, then return to sign in.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: () => context.go('/login'),
                              child: const Text('Back to Sign In'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Create your member account',
                                style: theme.textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Join the Algoradex member network.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (_error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.error.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: theme.colorScheme.error.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              TextFormField(
                                controller: _nameCtrl,
                                enabled: !_busy,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  hintText: 'Enter your full name',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (v) {
                                  final t = v?.trim() ?? '';
                                  if (t.length < 2 || t.length > 80) {
                                    return 'Enter your full name (2-80 characters)';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _emailCtrl,
                                enabled: !_busy,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Email Address',
                                  hintText: 'name@example.com',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: (v) {
                                  final t = v?.trim() ?? '';
                                  if (t.isEmpty || t.length > 255) {
                                    return 'Enter a valid email address';
                                  }
                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(t)) {
                                    return 'Enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                value: _countryCode,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Country',
                                  prefixIcon: Icon(Icons.public_outlined),
                                ),
                                items: kCountries
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c.code,
                                        child: Text(
                                          '${c.flag}  ${c.name} (${c.dial})',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _busy
                                    ? null
                                    : (val) {
                                        if (val == null) return;
                                        setState(() {
                                          _countryCode = val;
                                          _mobileCtrl.clear();
                                        });
                                      },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 52,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: theme
                                          .colorScheme
                                          .surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radius,
                                      ),
                                      border: Border.all(
                                        color: theme.colorScheme.outline,
                                      ),
                                    ),
                                    child: Text(
                                      country.dial,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _mobileCtrl,
                                      enabled: !_busy,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(
                                          country.max,
                                        ),
                                      ],
                                      decoration: InputDecoration(
                                        labelText: 'Mobile Number',
                                        hintText: 'Digits only',
                                        helperText: mobileHint,
                                        helperMaxLines: 2,
                                        prefixIcon: const Icon(
                                          Icons.phone_outlined,
                                        ),
                                      ),
                                      validator: (v) =>
                                          validateMobileForCountry(
                                            _countryCode,
                                            v ?? '',
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordCtrl,
                                enabled: !_busy,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  hintText: '8-72 characters',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (v) {
                                  final s = v ?? '';
                                  if (s.length < 8) {
                                    return 'Password must be at least 8 characters';
                                  }
                                  if (s.length > 72) {
                                    return 'Password must be 72 characters or fewer';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _sponsorCtrl,
                                enabled: !_busy,
                                textCapitalization:
                                    TextCapitalization.characters,
                                inputFormatters: [
                                  LengthLimitingTextInputFormatter(16),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Sponsor Code (Optional)',
                                  hintText: 'Optional referral code',
                                  prefixIcon: Icon(Icons.group_add_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              CheckboxListTile(
                                value: _acceptedTerms,
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(
                                        () => _acceptedTerms = v ?? false,
                                      ),
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(
                                  'I agree to the Algoradex Terms & Conditions and Privacy Policy.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Create Account'),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Already have an account?',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => context.go('/login'),
                                    child: const Text('Sign In'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
