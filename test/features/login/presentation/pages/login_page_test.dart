import 'dart:async';

import 'package:edubadges/app/themes.dart';
import 'package:edubadges/core/widgets/delayed_loader.dart';
import 'package:edubadges/features/login/data/datasources/auto_login_suppression_storage.dart';
import 'package:edubadges/features/login/data/datasources/login_return_location_storage.dart';
import 'package:edubadges/features/login/domain/web_auto_login.dart';
import 'package:edubadges/features/login/presentation/pages/login_page.dart';
import 'package:edubadges/features/login/presentation/providers/auto_login_providers.dart';
import 'package:edubadges/l10n/app_localizations.dart';
import 'package:edubadges/shared/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/heading_levels.dart';

class _FakeSuppressionStorage implements AutoLoginSuppressionStorage {
  _FakeSuppressionStorage(this.stored);

  AutoLoginSuppression? stored;

  @override
  AutoLoginSuppression? read() => stored;

  @override
  void write(AutoLoginSuppression reason) => stored = reason;

  @override
  void clear() => stored = null;
}

class _FakeReturnLocationStorage implements LoginReturnLocationStorage {
  String? stored = '/public/older';
  int writes = 0;

  @override
  String? take() => stored;

  @override
  void write(String? location) {
    writes++;
    stored = location;
  }
}

/// Auth whose login either never returns (the browser left for eduID) or
/// fails before the redirect.
class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier({required this.loggedIn, required this.loginFails});

  /// Null keeps authentication resolving forever.
  final bool? loggedIn;
  final bool loginFails;
  int loginCalls = 0;
  bool? lastReplaceHistory;

  @override
  Future<bool> build() {
    final bool? value = loggedIn;
    return value == null ? Completer<bool>().future : Future.value(value);
  }

  @override
  Future<bool> login({bool replaceHistory = false}) async {
    loginCalls++;
    lastReplaceHistory = replaceHistory;
    state = const AsyncLoading();
    if (loginFails) {
      state = AsyncError(Exception('login failed'), StackTrace.empty);
      return false;
    }
    await Completer<void>().future;
    return true;
  }
}

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

void main() {
  late _FakeAuthNotifier auth;
  late _FakeSuppressionStorage storage;
  late _FakeReturnLocationStorage returnLocation;

  Future<void> pumpLoginPage(
    WidgetTester tester, {
    required bool web,
    bool? loggedIn = false,
    bool loginFails = false,
    AutoLoginSuppression? suppression,
    Size size = const Size(1280, 1000),
    double textScale = 1,
    String? returnTo,
  }) async {
    // By default tall enough to show the whole landing page without scrolling.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    auth = _FakeAuthNotifier(loggedIn: loggedIn, loginFails: loginFails);
    storage = _FakeSuppressionStorage(suppression);
    returnLocation = _FakeReturnLocationStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(() => auth),
          autoLoginSupportedProvider.overrideWithValue(web),
          autoLoginSuppressionStorageProvider.overrideWithValue(storage),
          loginReturnLocationStorageProvider.overrideWithValue(returnLocation),
        ],
        child: MaterialApp(
          theme: AppThemes.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: LoginPage(returnTo: returnTo),
        ),
      ),
    );
    // Resolve authentication, then run the post-frame auto login, if any.
    await tester.pump();
    await tester.pump();
  }

  final Finder landing = find.text(_l10n.loginCardButton);
  final Finder loader = find.byType(DelayedLoader);
  final Finder error = find.text(_l10n.loginFailedMessage);

  group('web', () {
    testWidgets('a logged-out visitor goes to eduID without the landing page', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: true);

      expect(auth.loginCalls, 1);
      expect(auth.lastReplaceHistory, isTrue);
      expect(loader, findsOneWidget);
      expect(landing, findsNothing);

      await tester.pump(const Duration(seconds: 5));
      expect(auth.loginCalls, 1);
      expect(landing, findsNothing);
    });

    // SURF-692: the browser comes back from eduID without the login page's
    // query, so the page to return to waits in the tab.
    testWidgets('stores the page to return to before going to eduID', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: true, returnTo: '/public/abc');

      expect(auth.loginCalls, 1);
      expect(returnLocation.stored, '/public/abc');
    });

    testWidgets('clears an older page to return to when there is none', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: true);

      expect(auth.loginCalls, 1);
      expect(returnLocation.writes, 1);
      expect(returnLocation.stored, isNull);
    });

    testWidgets('shows only a loader while authentication resolves', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: true, loggedIn: null);

      expect(auth.loginCalls, 0);
      expect(loader, findsOneWidget);
      expect(landing, findsNothing);
    });

    testWidgets('after logout shows the landing page and waits for the user', (
      tester,
    ) async {
      await pumpLoginPage(
        tester,
        web: true,
        suppression: AutoLoginSuppression.loggedOut,
      );

      expect(auth.loginCalls, 0);
      expect(landing, findsOneWidget);
      expect(error, findsNothing);

      await tester.tap(landing);
      await tester.pump();

      expect(auth.loginCalls, 1);
      expect(auth.lastReplaceHistory, isFalse);
      expect(storage.stored, isNull);
    });

    testWidgets('after a failed login shows the error and does not retry', (
      tester,
    ) async {
      await pumpLoginPage(
        tester,
        web: true,
        suppression: AutoLoginSuppression.loginFailed,
      );

      expect(auth.loginCalls, 0);
      expect(landing, findsOneWidget);
      expect(error, findsOneWidget);

      await tester.tap(landing);
      await tester.pump();

      expect(auth.loginCalls, 1);
      expect(storage.stored, isNull);
    });

    testWidgets('a login that fails before the redirect does not loop', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: true, loginFails: true);
      await tester.pump();

      expect(auth.loginCalls, 1);
      expect(landing, findsOneWidget);
      expect(error, findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      expect(auth.loginCalls, 1);
    });
  });

  group('mobile', () {
    testWidgets('keeps the landing page and never logs in by itself', (
      tester,
    ) async {
      await pumpLoginPage(tester, web: false);

      expect(auth.loginCalls, 0);
      expect(landing, findsOneWidget);
      expect(error, findsNothing);

      await tester.tap(landing);
      await tester.pump();

      expect(auth.loginCalls, 1);
    });

    testWidgets(
      'with the largest font size the login button can be scrolled to',
      (tester) async {
        // SURF-686: on a phone at the maximum text size the button fell off
        // the bottom of a page that did not scroll.
        await pumpLoginPage(
          tester,
          web: false,
          size: const Size(390, 844),
          textScale: 3.1,
        );

        expect(tester.takeException(), isNull);

        await tester.scrollUntilVisible(
          landing,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(landing);
        await tester.pump();

        expect(auth.loginCalls, 1);
      },
    );

    testWidgets('ignores a web suppression', (tester) async {
      await pumpLoginPage(
        tester,
        web: false,
        suppression: AutoLoginSuppression.loginFailed,
      );

      expect(landing, findsOneWidget);
      expect(error, findsNothing);
    });
  });

  group('accessibility', () {
    testWidgets('names the logo for screen readers', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpLoginPage(tester, web: false);

      expect(find.bySemanticsLabel(_l10n.appName), findsOneWidget);
      // Named as text: an image node would sit inside the app bar.
      final SemanticsNode logo = tester.getSemantics(
        find.bySemanticsLabel(_l10n.appName),
      );
      expect(logo, isSemantics(isHeader: false, label: _l10n.appName));
      expect(logo.childrenCount, 0);
      semantics.dispose();
    });

    testWidgets('the login title is the only heading, at the page level', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpLoginPage(tester, web: false);

      expect(headingLevels(tester), {_l10n.loginTitle: 1});
      semantics.dispose();
    });

    testWidgets('reads the card text as text, not as a group label', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpLoginPage(tester, web: false);

      // As the card's own label, the text wrapped the login button and
      // reached the browser only as an aria-label of that group.
      final SemanticsNode text = tester.getSemantics(
        find.text(_l10n.loginCardText),
      );
      expect(text.getSemanticsData().label, _l10n.loginCardText);
      expect(text.childrenCount, 0);
      semantics.dispose();
    });
  });
}
