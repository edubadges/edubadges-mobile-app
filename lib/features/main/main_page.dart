import 'dart:async';

import 'package:edubadges/core/constants/assets.dart';
import 'package:edubadges/core/constants/layout_constants.dart';
import 'package:edubadges/core/utils/logger.dart';
import 'package:edubadges/core/utils/platform_info.dart';
import 'package:edubadges/core/widgets/page_area_semantics.dart';
import 'package:edubadges/features/account/presentation/providers/account_providers.dart';
import 'package:edubadges/features/badges_overview/domain/entities/badges_overview_state.dart';
import 'package:edubadges/features/badges_overview/presentation/providers/badges_overview_providers.dart';
import 'package:edubadges/l10n/app_localizations.dart';
import 'package:edubadges/shared/presentation/providers/app_badge_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

class _NavigationDestinationData {
  const _NavigationDestinationData({
    required this.iconPath,
    required this.label,
  });

  final String iconPath;
  final String label;
}

class MainPage extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainPage({super.key, required this.navigationShell});

  @override
  ConsumerState<MainPage> createState() => _MainPageState();
}

class _MainPageState extends ConsumerState<MainPage>
    with WidgetsBindingObserver {
  bool _isRefreshingOnReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _refreshAndSyncBadgeCount(
          targetIndex: widget.navigationShell.currentIndex,
        ),
      );
    }
  }

  void _onTap(int index) {
    final previousIndex = widget.navigationShell.currentIndex;
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == previousIndex,
    );

    final returningToOverview = previousIndex != 0 && index == 0;
    if (returningToOverview) {
      unawaited(
        _refreshAndSyncBadgeCount(
          targetIndex: index,
          onlyWhenOverviewTab: true,
        ),
      );
    }
  }

  Future<void> _refreshAndSyncBadgeCount({
    required int targetIndex,
    bool onlyWhenOverviewTab = false,
  }) async {
    if (_isRefreshingOnReturn) return;
    if (onlyWhenOverviewTab && targetIndex != 0) return;

    _isRefreshingOnReturn = true;
    try {
      final badgesAsync = ref.read(badgesOverviewProvider);
      if (badgesAsync.hasValue) {
        await ref.read(badgesOverviewProvider.notifier).refresh();
      }
      // The page can close while the badges load, for example when the
      // session expires on resume and the app returns to the login screen.
      // `ref` throws once the page is gone.
      if (!mounted) return;

      final BadgesOverviewState badgesState;
      try {
        badgesState = await ref.read(badgesOverviewProvider.future);
      } catch (error, stackTrace) {
        // The overview shows the failure itself and keeps the badges it had.
        // The app icon keeps its count until the badges load again.
        logger.w(
          'Failed to load badges to sync the app badge',
          error: error,
          stackTrace: stackTrace,
        );
        return;
      }
      if (!mounted) return;

      await ref
          .read(appBadgeServiceProvider)
          .syncUnclaimedCount(badgesState.unclaimedCount);
    } finally {
      _isRefreshingOnReturn = false;
    }
  }

  List<_NavigationDestinationData> _navigationDestinations(
    AppLocalizations l10n,
  ) {
    return <_NavigationDestinationData>[
      _NavigationDestinationData(
        iconPath: Assets.iconBackpack,
        label: l10n.tabBadges,
      ),
      _NavigationDestinationData(
        iconPath: Assets.iconCollections,
        label: l10n.tabCollections,
      ),
      _NavigationDestinationData(
        iconPath: Assets.iconCatalog,
        label: l10n.tabCatalog,
      ),
      _NavigationDestinationData(
        iconPath: Assets.iconAccount,
        label: l10n.tabAccount,
      ),
    ];
  }

  Widget _buildNavIcon({
    required String iconPath,
    required bool isSelected,
    required ColorScheme colorScheme,
  }) {
    return ExcludeSemantics(
      child: SvgPicture.asset(
        iconPath,
        width: 25,
        height: 25,
        colorFilter: ColorFilter.mode(
          isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          BlendMode.srcIn,
        ),
      ),
    );
  }

  NavigationDestination _buildNavigationBarDestination({
    required _NavigationDestinationData destination,
    required ColorScheme colorScheme,
  }) {
    return NavigationDestination(
      label: destination.label,
      tooltip: destination.label,
      icon: _buildNavIcon(
        iconPath: destination.iconPath,
        isSelected: false,
        colorScheme: colorScheme,
      ),
      selectedIcon: _buildNavIcon(
        iconPath: destination.iconPath,
        isSelected: true,
        colorScheme: colorScheme,
      ),
    );
  }

  NavigationDrawerDestination _buildNavigationDrawerDestination({
    required _NavigationDestinationData destination,
    required ColorScheme colorScheme,
  }) {
    return NavigationDrawerDestination(
      icon: _buildNavIcon(
        iconPath: destination.iconPath,
        isSelected: false,
        colorScheme: colorScheme,
      ),
      selectedIcon: _buildNavIcon(
        iconPath: destination.iconPath,
        isSelected: true,
        colorScheme: colorScheme,
      ),
      label: Text(destination.label),
    );
  }

  Widget _buildCompactScaffold({
    required ThemeData theme,
    required ColorScheme colorScheme,
    required Color pillColor,
    required List<_NavigationDestinationData> destinations,
  }) {
    final int currentIndex = widget.navigationShell.currentIndex;
    return Scaffold(
      // Landmarks, so screen reader users can jump between the page and the
      // navigation (WCAG 1.3.1, 2.4.1).
      body: SafeArea(
        child: PageAreaSemantics(
          role: SemanticsRole.main,
          child: widget.navigationShell,
        ),
      ),
      bottomNavigationBar: Semantics(
        container: true,
        role: SemanticsRole.navigation,
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: _onTap,
          backgroundColor: colorScheme.surfaceContainer,
          elevation: 8,
          indicatorColor: pillColor,
          labelTextStyle: WidgetStateProperty.resolveWith((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.selected)) {
              return theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              );
            }
            return theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.normal,
              color: colorScheme.onSurfaceVariant,
            );
          }),
          destinations: List<NavigationDestination>.generate(
            destinations.length,
            (int index) => _buildNavigationBarDestination(
              destination: destinations[index],
              colorScheme: colorScheme,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerHeader({
    required AppLocalizations l10n,
    required ColorScheme colorScheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: SvgPicture.asset(
            Assets.imageLogo,
            width: 131,
            height: 32,
            semanticsLabel: l10n.appName,
          ),
        ),
        Divider(height: 1, thickness: 1, color: colorScheme.outlineVariant),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildExpandedScaffold({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required Color pillColor,
    required List<_NavigationDestinationData> destinations,
  }) {
    final int currentIndex = widget.navigationShell.currentIndex;
    return Scaffold(
      body: Row(
        children: <Widget>[
          Semantics(
            container: true,
            role: SemanticsRole.navigation,
            child: SafeArea(
              bottom: !PlatformInfo.isWeb,
              child: NavigationDrawerTheme(
                data: NavigationDrawerThemeData(
                  labelTextStyle: WidgetStateProperty.resolveWith((
                    Set<WidgetState> states,
                  ) {
                    if (states.contains(WidgetState.selected)) {
                      return theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      );
                    }
                    return theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    );
                  }),
                ),
                child: NavigationDrawer(
                  selectedIndex: currentIndex,
                  onDestinationSelected: _onTap,
                  backgroundColor: colorScheme.surfaceContainer,
                  indicatorColor: pillColor,
                  elevation: 0,
                  header: _buildDrawerHeader(
                    l10n: l10n,
                    colorScheme: colorScheme,
                  ),
                  children: destinations
                      .map(
                        (_NavigationDestinationData destination) =>
                            _buildNavigationDrawerDestination(
                              destination: destination,
                              colorScheme: colorScheme,
                            ),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              // On web there is no system inset; the bottom inset otherwise
              // renders as a background-coloured strip under the side view.
              bottom: !PlatformInfo.isWeb,
              // A semantics boundary of its own: every page route blocks the
              // semantics of what was painted before it in the same container,
              // which without this is the drawer beside it, leaving screen
              // readers without the navigation.
              child: PageAreaSemantics(
                role: SemanticsRole.main,
                child: widget.navigationShell,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Intentionally watch profile resolution so the shell rebuilds once
    // auth-dependent navigation state is available.
    ref.watch(profileProvider.select((asyncValue) => asyncValue.hasValue));
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pillColor = colorScheme.primary.withValues(alpha: .15);
    final destinations = _navigationDestinations(l10n);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool useNavigationDrawer =
            constraints.maxWidth >= LayoutConstants.navigationDrawerMinWidth;
        if (useNavigationDrawer) {
          return _buildExpandedScaffold(
            l10n: l10n,
            theme: theme,
            colorScheme: colorScheme,
            pillColor: pillColor,
            destinations: destinations,
          );
        }
        return _buildCompactScaffold(
          theme: theme,
          colorScheme: colorScheme,
          pillColor: pillColor,
          destinations: destinations,
        );
      },
    );
  }
}
