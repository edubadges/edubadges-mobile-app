import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:edubadges/app/themes.dart';
import 'package:edubadges/core/errors/failures.dart';
import 'package:edubadges/core/network/network_providers.dart';
import 'package:edubadges/core/widgets/page_area_semantics.dart';
import 'package:edubadges/features/account/domain/entities/profile_entity.dart';
import 'package:edubadges/features/account/presentation/providers/account_providers.dart';
import 'package:edubadges/features/badges_overview/domain/entities/badges_overview_state.dart';
import 'package:edubadges/features/badges_overview/domain/repositories/badges_overview_repository.dart';
import 'package:edubadges/features/badges_overview/presentation/providers/badges_overview_providers.dart';
import 'package:edubadges/features/main/main_page.dart';
import 'package:edubadges/l10n/app_localizations.dart';
import 'package:edubadges/shared/data/datasources/oidc_auth_datasource.dart';
import 'package:edubadges/shared/data/services/app_badge_service.dart';
import 'package:edubadges/shared/domain/entities/badge_instance_entity.dart';
import 'package:edubadges/shared/presentation/providers/app_badge_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../collections/collections_test_helpers.dart';

class _FakeProfileNotifier extends ProfileNotifier {
  @override
  Future<ProfileEntity?> build() async => null;
}

class _FakeOidcAuthDataSource implements OidcAuthDataSource {
  @override
  Future<void> refreshTokenIfExpired() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One unclaimed badge, until [failure] is set. Requests wait for [gate]
/// while it is open.
class _FakeBadgesOverviewRepository implements BadgesOverviewRepository {
  Failure? failure;
  Completer<void>? gate;

  @override
  Future<Either<Failure, List<BadgeInstanceEntity>>> getBadgeInstances() async {
    await gate?.future;
    final Failure? failure = this.failure;
    if (failure != null) {
      return Left(failure);
    }
    return const Right(<BadgeInstanceEntity>[]);
  }

  @override
  Future<Either<Failure, List<BadgeInstanceEntity>>> getDirectAwards() async {
    return Right(<BadgeInstanceEntity>[testBadge('unclaimed')]);
  }

  @override
  Future<Either<Failure, List<BadgeInstanceEntity>>> getEnrollments() async {
    return const Right(<BadgeInstanceEntity>[]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAppBadgeService extends AppBadgeService {
  final List<int> counts = <int>[];

  @override
  Future<void> syncUnclaimedCount(int unclaimedCount) async {
    counts.add(unclaimedCount);
  }
}

void _resumeApp(WidgetTester tester) {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

StatefulShellBranch _branch(String path) => StatefulShellBranch(
  routes: <RouteBase>[
    GoRoute(
      path: path,
      builder: (BuildContext context, GoRouterState state) => Scaffold(
        // Pages put actions at the top right, above the first drawer item.
        appBar: AppBar(
          actions: [
            IconButton(
              onPressed: () {},
              tooltip: 'Give feedback',
              icon: const Icon(Icons.feedback),
            ),
          ],
        ),
        body: Center(child: Text('page $path')),
      ),
    ),
  ],
);

Future<GoRouter> _pumpMainPage(
  WidgetTester tester, {
  required Size size,
  List<Override> overrides = const <Override>[],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final GoRouter router = GoRouter(
    initialLocation: '/badges',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) => MainPage(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          _branch('/badges'),
          _branch('/collections'),
          _branch('/catalog'),
          _branch('/account'),
        ],
      ),
      // Outside the shell, like the login screen.
      GoRoute(
        path: '/login',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('login')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileProvider.overrideWith(_FakeProfileNotifier.new),
        ...overrides,
      ],
      child: MaterialApp.router(
        theme: AppThemes.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('screen readers get the navigation drawer beside the pages', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pumpMainPage(tester, size: const Size(1280, 800));

    expect(find.byType(NavigationDrawer), findsOneWidget);
    // The page routes beside the drawer used to drop its semantics, so these
    // labels were missing from the tree although they were on screen.
    for (final String label in <String>[
      'Edubadges',
      'Collections',
      'Catalog',
      'Account',
    ]) {
      expect(
        // Drawer items read as "<label>, Tab n of 4".
        find.bySemanticsLabel(RegExp('^$label\nTab')),
        findsOneWidget,
        reason: label,
      );
    }
    semantics.dispose();
  });

  testWidgets('Shift+Tab from the top of the page reaches the drawer', (
    WidgetTester tester,
  ) async {
    await _pumpMainPage(tester, size: const Size(1280, 800));

    // Focus starts in the page, like a skip link to the content.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<IconButton>(),
      isNotNull,
    );

    // The navigation is one step back, not behind every badge on the page.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<NavigationDrawer>(),
      isNotNull,
    );
  });

  for (final Size size in <Size>[const Size(1280, 800), const Size(390, 800)]) {
    testWidgets(
      'marks the page and the navigation as landmarks at ${size.width.toInt()}px',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await _pumpMainPage(tester, size: size);

        final List<SemanticsRole> roles = <SemanticsRole>[];
        void collect(SemanticsNode node) {
          roles.add(node.getSemanticsData().role);
          node.visitChildren((SemanticsNode child) {
            collect(child);
            return true;
          });
        }

        collect(
          tester
              .binding
              .renderViews
              .first
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!,
        );
        expect(
          roles.where((SemanticsRole role) => role == SemanticsRole.main),
          hasLength(1),
        );
        expect(
          roles.where((SemanticsRole role) => role == SemanticsRole.navigation),
          hasLength(1),
        );
        // So suggestions opening on a page don't move it (and take the
        // browser focus off their text field).
        expect(
          find.byWidgetPredicate(
            (Widget widget) =>
                widget is PageAreaSemantics &&
                widget.role == SemanticsRole.main,
          ),
          findsOneWidget,
        );
        semantics.dispose();
      },
    );
  }

  group('on resume', () {
    late _FakeBadgesOverviewRepository repository;
    late _RecordingAppBadgeService appBadgeService;

    setUp(() {
      repository = _FakeBadgesOverviewRepository();
      appBadgeService = _RecordingAppBadgeService();
    });

    /// Pumps the page with the badges loaded, as the overview tab does.
    Future<(GoRouter, ProviderContainer)> pumpWithBadges(
      WidgetTester tester,
    ) async {
      final GoRouter router = await _pumpMainPage(
        tester,
        size: const Size(390, 800),
        overrides: [
          oidcAuthDataSourceProvider.overrideWithValue(
            _FakeOidcAuthDataSource(),
          ),
          badgesOverviewRepositoryProvider.overrideWithValue(repository),
          appBadgeServiceProvider.overrideWithValue(appBadgeService),
        ],
      );
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(MainPage)),
      );
      final ProviderSubscription<AsyncValue<BadgesOverviewState>> subscription =
          container.listen(
            badgesOverviewProvider,
            (Object? previous, Object? next) {},
          );
      addTearDown(subscription.close);
      await tester.pumpAndSettle();
      expect(container.read(badgesOverviewProvider).hasValue, isTrue);
      return (router, container);
    }

    testWidgets('syncs the app icon with the unclaimed badges', (
      WidgetTester tester,
    ) async {
      await pumpWithBadges(tester);

      _resumeApp(tester);
      await tester.pumpAndSettle();

      expect(appBadgeService.counts, <int>[1]);
    });

    testWidgets('leaves a failed refresh to the overview', (
      WidgetTester tester,
    ) async {
      final (_, ProviderContainer container) = await pumpWithBadges(tester);

      repository.failure = const ServerFailure('Server error', 500);
      _resumeApp(tester);
      await tester.pumpAndSettle();

      // The failure used to escape as an uncaught error, which Crashlytics
      // records as fatal.
      final AsyncValue<BadgesOverviewState> badges = container.read(
        badgesOverviewProvider,
      );
      expect(badges.hasError, isTrue);
      expect(badges.value?.unclaimedCount, 1);
      expect(appBadgeService.counts, isEmpty);
    });

    testWidgets('stops when the page closes while the badges load', (
      WidgetTester tester,
    ) async {
      final (GoRouter router, _) = await pumpWithBadges(tester);

      final Completer<void> gate = repository.gate = Completer<void>();
      _resumeApp(tester);
      await tester.pump();

      // Like a session that expired on resume, which returns to the login
      // screen.
      router.go('/login');
      await tester.pumpAndSettle();
      expect(find.byType(MainPage), findsNothing);

      // Reading a provider from the closed page used to throw.
      gate.complete();
      await tester.pumpAndSettle();

      expect(appBadgeService.counts, isEmpty);
    });
  });
}
