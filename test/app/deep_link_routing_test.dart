import 'dart:async';

import 'package:edubadges/app/routes.dart';
import 'package:edubadges/core/network/network_config.dart';
import 'package:edubadges/core/network/network_providers.dart';
import 'package:edubadges/features/login/data/datasources/login_remote_datasource.dart';
import 'package:edubadges/features/login/data/models/login_user_status.dart';
import 'package:edubadges/features/login/presentation/providers/auto_login_providers.dart';
import 'package:edubadges/features/login/presentation/providers/login_providers.dart';
import 'package:edubadges/shared/presentation/providers/auth_providers.dart';
import 'package:edubadges/shared/presentation/providers/permission_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// SURF-675: once Android hands the app a /public/<id> link, a visitor who is
// not logged in must land on the public badge page, not on the login page.

class _LoggedOut extends AuthNotifier {
  @override
  Future<bool> build() async => false;
}

class _LoggedIn extends AuthNotifier {
  @override
  Future<bool> build() async => true;
}

/// Keeps the login status loading, so a logged-in test makes no request.
class _PendingLoginRemote implements LoginRemoteDataSource {
  @override
  Future<LoginUserAuthStatus> login() =>
      Completer<LoginUserAuthStatus>().future;
}

void main() {
  const entityId = 'Kq_WelCoQ62SRMgucb_q4g';

  Future<RouteMatchList> resolve(
    WidgetTester tester,
    String location, {
    bool loggedIn = false,
    bool web = false,
  }) async {
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(loggedIn ? _LoggedIn.new : _LoggedOut.new),
        publicBadgesNeedLoginProvider.overrideWithValue(web),
        loginRemoteDataSourceProvider.overrideWithValue(_PendingLoginRemote()),
        shouldShowNotificationPermissionPromptProvider.overrideWith(
          (ref) async => false,
        ),
        networkConfigProvider.overrideWithValue(
          NetworkConfig(baseUrl: 'https://api.example.test'),
        ),
      ],
    );
    await container.read(authProvider.future);
    final router = container.read(appRouter);

    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    final match = await router.routeInformationParser
        .parseRouteInformationWithDependencies(
          RouteInformation(uri: Uri.parse(location)),
          context,
        );
    // Riverpod schedules a zero-length dispose timer; let it run.
    container.dispose();
    await tester.pump(Duration.zero);
    return match;
  }

  String? lastRouteName(RouteMatchList list) =>
      (list.matches.last.route as GoRoute).name;

  testWidgets('/public/<id> opens the public badge page when logged out', (
    tester,
  ) async {
    final match = await resolve(tester, '/public/$entityId');

    expect(match.uri.path, '/public/$entityId');
    expect(lastRouteName(match), 'badge-details-public');
  });

  testWidgets(
    'the older /public/catalog/<id> link redirects to the public badge page',
    (tester) async {
      final match = await resolve(tester, '/public/catalog/$entityId');

      expect(match.uri.path, '/public/$entityId');
      expect(lastRouteName(match), 'badge-details-public');
    },
  );

  // SURF-692: the API only serves badge classes to a logged-in user, so on
  // web the page would spin forever. The visitor logs in first.
  group('on web', () {
    testWidgets('/public/<id> asks a logged-out visitor to log in first', (
      tester,
    ) async {
      final match = await resolve(tester, '/public/$entityId', web: true);

      expect(match.uri.path, '/login');
      expect(match.uri.queryParameters['returnTo'], '/public/$entityId');
    });

    testWidgets('the older /public/catalog/<id> link logs in to the badge', (
      tester,
    ) async {
      final match = await resolve(
        tester,
        '/public/catalog/$entityId',
        web: true,
      );

      expect(match.uri.path, '/login');
      expect(match.uri.queryParameters['returnTo'], '/public/$entityId');
    });

    testWidgets('quality assurance of a public badge logs in first', (
      tester,
    ) async {
      final match = await resolve(
        tester,
        '/quality-assurance/public/$entityId',
        web: true,
      );

      expect(match.uri.path, '/login');
      expect(
        match.uri.queryParameters['returnTo'],
        '/public/$entityId/quality-assurance',
      );
    });

    testWidgets('/public/<id> opens the badge when logged in', (tester) async {
      final match = await resolve(
        tester,
        '/public/$entityId',
        loggedIn: true,
        web: true,
      );

      expect(lastRouteName(match), 'badge-details-public');
    });
  });

  testWidgets('/direct-awards opens the badges overview when logged in', (
    tester,
  ) async {
    final match = await resolve(tester, '/direct-awards', loggedIn: true);

    expect(match.uri.path, '/');
    expect(match.last.route.name, 'badges');
  });

  testWidgets('/direct-awards asks a logged-out visitor to log in', (
    tester,
  ) async {
    final match = await resolve(tester, '/direct-awards');

    expect(match.uri.path, '/login');
  });
}
