import 'dart:async';
import 'dart:math' as math;

import 'package:edubadges/core/constants/assets.dart';
import 'package:edubadges/core/constants/heading_level.dart';
import 'package:edubadges/core/widgets/delayed_loader.dart';
import 'package:edubadges/core/widgets/loading_spinner.dart';
import 'package:edubadges/core/widgets/max_width_wrapper.dart';
import 'package:edubadges/features/login/domain/web_auto_login.dart';
import 'package:edubadges/features/login/presentation/providers/auto_login_providers.dart';
import 'package:edubadges/features/login/presentation/providers/login_providers.dart';
import 'package:edubadges/features/login/presentation/widgets/login_status_message.dart';
import 'package:edubadges/l10n/app_localizations.dart';
import 'package:edubadges/shared/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

class LoginPage extends ConsumerStatefulWidget {
  /// The page to open after logging in, such as the public badge a logged-out
  /// visitor asked for (SURF-692). Null opens the main page.
  final String? returnTo;

  const LoginPage({super.key, this.returnTo});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static const double _pagePadding = 24;

  final PageController _pageController = PageController(
    viewportFraction: 0.333,
    initialPage: 0,
  );
  Timer? _timer;
  int _currentPage = 0;

  /// Set once this page has asked for a login, by itself or through the
  /// button, so the automatic login on web fires at most once.
  bool _loginRequested = false;
  late final List<String> _extendedImages;

  final List<String> _badgeImages = [
    Assets.imageBadge0,
    Assets.imageBadge1,
    Assets.imageBadge2,
    Assets.imageBadge3,
    Assets.imageBadge4,
    Assets.imageBadge5,
    Assets.imageBadge6,
    Assets.imageBadge7,
    Assets.imageBadge8,
  ];

  @override
  void initState() {
    super.initState();

    // Enough copies so that when we reset we never see the seam
    _extendedImages = [..._badgeImages, ..._badgeImages, ..._badgeImages];

    _currentPage = 0;

    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      // The carousel is not on screen while the page only shows a loader.
      if (!mounted || !_pageController.hasClients) return;

      final nextPage = _currentPage + 1;

      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
      );

      _currentPage = nextPage;

      // Reset when we're approaching the end of the first full cycle
      // (do it early so the jump happens during/after animation)
      if (_currentPage >= _badgeImages.length * 2 - 3) {
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (!mounted || !_pageController.hasClients) return;
          _pageController.jumpToPage(_badgeImages.length);
          _currentPage = _badgeImages.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _login({bool replaceHistory = false}) async {
    _loginRequested = true;
    ref.read(autoLoginSuppressionProvider.notifier).clear();
    // On web the browser leaves for eduID and comes back without this page's
    // query, so the destination waits in the tab (or is cleared when there is
    // none, so an older one is not used).
    ref.read(loginReturnLocationStorageProvider).write(widget.returnTo);
    await ref.read(authProvider.notifier).login(replaceHistory: replaceHistory);
  }

  void _startAutoLogin() {
    if (_loginRequested) return;
    _loginRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // This page only shows a loader, so keep it out of the history: Back
      // from eduID should not reload it and redirect straight back.
      unawaited(_login(replaceHistory: true));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final authAsync = ref.watch(authProvider);
    final bool signedIn = authAsync.asData?.value ?? false;
    // Signed in, but the API could not say where to go next (SURF-687).
    // Riverpod retries the request by itself; the error stays shown while it
    // does, with a button to try again right away.
    final bool loginStatusFailed =
        signedIn &&
        ref.watch(loginStatusProvider.select((status) => status.hasError));
    final LoginEntryMode mode = resolveLoginEntryMode(
      autoLoginSupported: ref.watch(autoLoginSupportedProvider),
      auth: authAsync,
      suppression: ref.watch(autoLoginSuppressionProvider),
      loginStatusFailed: loginStatusFailed,
    );

    switch (mode) {
      case LoginEntryMode.startLogin:
        _startAutoLogin();
        return const _LoginLoadingView();
      case LoginEntryMode.loading:
        return const _LoginLoadingView();
      case LoginEntryMode.landing:
      case LoginEntryMode.landingWithError:
        break;
    }

    return Scaffold(
      appBar: AppBar(
        // The login title below is the page heading, so the logo is not one;
        // screen readers read it as the app name.
        excludeHeaderSemantics: true,
        title: Semantics(
          label: l10n.appName,
          child: ExcludeSemantics(child: SvgPicture.asset(Assets.imageLogo)),
        ),
        centerTitle: true,
      ),
      body: MaxWidthWrapper(
        // Scrolls once the content no longer fits, e.g. with a large font
        // size, so the login button can always be reached (SURF-686).
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            primary: true,
            padding: const EdgeInsets.all(_pagePadding),
            child: ConstrainedBox(
              // Keeps the content centred on screens where it does fit.
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight - 2 * _pagePadding,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: HeadingLevel.page,
                    child: Text(
                      l10n.loginTitle,
                      style: textTheme.titleLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Semantics(
                    child: Text(
                      l10n.loginSubtitle,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  const SizedBox(height: 40),

                  Card(
                    // Not one merged node: the card's paragraphs are read as
                    // text in their own right, also by the browser's "speak".
                    semanticContainer: false,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    color: colorScheme.surfaceContainer,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 80,
                            child: PageView.builder(
                              controller: _pageController,
                              physics: const NeverScrollableScrollPhysics(),
                              padEnds: false,
                              itemCount: _extendedImages.length,
                              itemBuilder: (context, index) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(
                                        _extendedImages[index],
                                        fit: BoxFit.contain,
                                        width: 80,
                                        height: 80,
                                        excludeFromSemantics: true,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 24),

                          Text(
                            l10n.loginCardText,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 24),

                          if (mode == LoginEntryMode.landingWithError) ...[
                            SizedBox(
                              width: double.infinity,
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  l10n.loginFailedMessage,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.error,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: authAsync.isLoading
                                  ? null
                                  // Signing in again would not help: ask for
                                  // the status again.
                                  : loginStatusFailed
                                  ? () => ref.invalidate(loginStatusProvider)
                                  : _login,
                              style: ElevatedButton.styleFrom(
                                // A minimum, not a fixed height: the label
                                // grows with the font size.
                                minimumSize: const Size.fromHeight(54),
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                elevation: 0,
                              ),
                              child: authAsync.isLoading
                                  ? LoadingSpinner(
                                      // The button is disabled, so pale, while
                                      // it loads.
                                      color: colorScheme.primary,
                                    )
                                  : Text(
                                      l10n.loginCardButton,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: colorScheme.onPrimary,
                                      ),
                                    ),
                            ),
                          ),

                          const LoginStatusMessage(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the landing page while authentication resolves or the
/// browser is on its way to eduID, so the landing page does not flash first.
class _LoginLoadingView extends StatelessWidget {
  const _LoginLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: DelayedLoader()));
  }
}
