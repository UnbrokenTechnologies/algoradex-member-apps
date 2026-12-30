import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/router.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/utils/route_sanitizer.dart';
import 'package:algoradex_member_mobile/data/repositories/reown_wallet_gateway.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/member/providers/member_providers.dart';

class AlgoradexApp extends ConsumerStatefulWidget {
  const AlgoradexApp({super.key, this.enableDeepLinks = true});

  final bool enableDeepLinks;

  @override
  ConsumerState<AlgoradexApp> createState() => _AlgoradexAppState();
}

class _AlgoradexAppState extends ConsumerState<AlgoradexApp>
    with WidgetsBindingObserver {
  StreamSubscription<Uri>? _linkSub;
  AppLinks? _appLinks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enableDeepLinks) {
      _initDeepLinks();
    }
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();
    try {
      final initial = await _appLinks!.getInitialLink();
      if (initial != null) {
        await _handleIncomingUri(initial);
      }
    } catch (_) {}

    _linkSub = _appLinks!.uriLinkStream.listen((uri) {
      _handleIncomingUri(uri);
    });
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    final wallet = ref.read(walletGatewayProvider);
    if (wallet is ReownWalletGateway && uri.scheme == 'wc') {
      await wallet.dispatchDeepLink(uri.toString());
      return;
    }

    final refCode = RouteSanitizer.extractReferralCode(uri);
    if (refCode != null) {
      ref.read(authControllerProvider.notifier).setPendingReferralCode(refCode);
      if (ref.read(authControllerProvider).status ==
          AuthAccessStatus.unauthenticated) {
        ref.read(appRouterProvider).go('/register?ref=$refCode');
      }
    }

    if (RouteSanitizer.isRecoveryUri(uri) ||
        uri.queryParameters.containsKey('code') ||
        uri.fragment.contains('access_token')) {
      final handled = await ref
          .read(authGatewayProvider)
          .handleAuthDeepLink(uri);
      if (handled && RouteSanitizer.isRecoveryUri(uri)) {
        ref.read(authControllerProvider.notifier).enterRecoveryMode();
      }
      return;
    }

    final safePath = RouteSanitizer.sanitizeMemberRoute(uri.path);
    if (safePath != null &&
        ref.read(authControllerProvider).status ==
            AuthAccessStatus.authenticated) {
      ref.read(appRouterProvider).push(safePath);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final authState = ref.read(authControllerProvider);
      if (authState.isSignedIn) {
        ref.read(authControllerProvider.notifier).refreshAccessCheck();
        ref.invalidate(notificationsProvider);
        ref.invalidate(walletProvider);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Algoradex',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
