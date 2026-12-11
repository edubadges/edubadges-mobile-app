import 'package:edubadges/core/constants/route_path.dart';
import 'package:flutter_test/flutter_test.dart';

String? _redirectForAnonymousVisitor(String path) =>
    RoutePath.redirectForAnonymousVisitor(path);

void main() {
  group('isPublicPath', () {
    test('allows canonical anonymous badge routes', () {
      expect(RoutePath.isPublicPath('/public/badge-class-id'), isTrue);
      expect(RoutePath.isPublicPath('/enrollment/badge-class-id'), isTrue);
      expect(
        RoutePath.isPublicPath('/public/badge-class-id/quality-assurance'),
        isTrue,
      );
      expect(
        RoutePath.isPublicPath('/enrollment/badge-class-id/quality-assurance'),
        isTrue,
      );
    });

    test('allows legacy anonymous quality assurance routes', () {
      expect(
        RoutePath.isPublicPath('/quality-assurance/public/badge-class-id'),
        isTrue,
      );
      expect(
        RoutePath.isPublicPath('/quality-assurance/enrollment/badge-class-id'),
        isTrue,
      );
    });

    test('keeps authenticated routes private', () {
      expect(RoutePath.isPublicPath(RoutePath.collections), isFalse);
      expect(RoutePath.isPublicPath('/details/badge-instance-id'), isFalse);
      expect(
        RoutePath.isPublicPath('/quality-assurance/claimed/badge-instance-id'),
        isFalse,
      );
    });
  });

  group('anonymous navigation', () {
    test('legacy quality assurance URLs do not redirect to login', () {
      expect(
        _redirectForAnonymousVisitor('/quality-assurance/public/abc'),
        isNull,
      );
      expect(
        _redirectForAnonymousVisitor('/quality-assurance/enrollment/abc'),
        isNull,
      );
    });

    test('public badge pages and the login route do not redirect', () {
      expect(_redirectForAnonymousVisitor(RoutePath.login), isNull);
      expect(_redirectForAnonymousVisitor('/public/abc'), isNull);
      expect(_redirectForAnonymousVisitor('/enrollment/abc'), isNull);
      expect(
        _redirectForAnonymousVisitor('/public/abc/quality-assurance'),
        isNull,
      );
    });

    test('the backpack itself sends a logged-out visitor to login', () {
      expect(_redirectForAnonymousVisitor(RoutePath.main), RoutePath.login);
      expect(_redirectForAnonymousVisitor('/details/abc'), RoutePath.login);
      expect(_redirectForAnonymousVisitor('/collection/abc'), RoutePath.login);
    });

    test('claimed badge URLs still redirect to login', () {
      expect(
        _redirectForAnonymousVisitor('/quality-assurance/claimed/abc'),
        RoutePath.login,
      );
      expect(
        _redirectForAnonymousVisitor(RoutePath.collections),
        RoutePath.login,
      );
    });
  });

  // SURF-692: the API serves badge classes only to a logged-in user, so on web
  // a logged-out visitor of a public badge page logs in first.
  group('public badge pages that need a login', () {
    String? redirect(String path) => RoutePath.redirectForAnonymousVisitor(
      path,
      publicBadgesNeedLogin: true,
    );

    test('send the visitor to login with the page to return to', () {
      expect(redirect('/public/abc'), '/login?returnTo=%2Fpublic%2Fabc');
      expect(
        redirect('/public/abc/quality-assurance'),
        '/login?returnTo=%2Fpublic%2Fabc%2Fquality-assurance',
      );
    });

    test('leave the legacy catalog link to its own redirect', () {
      expect(redirect('/public/catalog/abc'), isNull);
    });

    test('change nothing for other routes', () {
      expect(redirect(RoutePath.login), isNull);
      expect(redirect('/enrollment/abc'), isNull);
      expect(redirect('/quality-assurance/public/abc'), isNull);
      expect(redirect('/details/abc'), RoutePath.login);
    });
  });

  group('isPublicBadgePage', () {
    test('matches badge class pages and their quality assurance', () {
      expect(RoutePath.isPublicBadgePage('/public/abc'), isTrue);
      expect(
        RoutePath.isPublicBadgePage('/public/abc/quality-assurance'),
        isTrue,
      );
    });

    test('rejects other paths', () {
      expect(RoutePath.isPublicBadgePage('/public'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/catalog'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/catalog/abc'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/..'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/abc/other'), isFalse);
      expect(RoutePath.isPublicBadgePage('/public/abc/'), isFalse);
      expect(RoutePath.isPublicBadgePage('public/abc'), isFalse);
      expect(RoutePath.isPublicBadgePage('/details/abc'), isFalse);
    });
  });

  group('safeReturnLocation', () {
    test('accepts public badge pages in the app', () {
      expect(RoutePath.safeReturnLocation('/public/abc'), '/public/abc');
      expect(
        RoutePath.safeReturnLocation('/public/abc/quality-assurance'),
        '/public/abc/quality-assurance',
      );
    });

    test('drops a query or fragment', () {
      expect(RoutePath.safeReturnLocation('/public/abc?x=1#y'), '/public/abc');
    });

    test('rejects other sites and other pages', () {
      expect(RoutePath.safeReturnLocation(null), isNull);
      expect(RoutePath.safeReturnLocation(''), isNull);
      expect(
        RoutePath.safeReturnLocation('https://evil.test/public/a'),
        isNull,
      );
      expect(RoutePath.safeReturnLocation('//evil.test/public/a'), isNull);
      expect(RoutePath.safeReturnLocation('javascript:alert(1)'), isNull);
      expect(RoutePath.safeReturnLocation('public/abc'), isNull);
      expect(RoutePath.safeReturnLocation('/details/abc'), isNull);
      expect(RoutePath.safeReturnLocation(RoutePath.main), isNull);
    });
  });

  test(
    'loginLocation and generalTermsLocation leave out an unsafe returnTo',
    () {
      expect(RoutePath.loginLocation(), RoutePath.login);
      expect(RoutePath.loginLocation(returnTo: '//evil.test'), RoutePath.login);
      expect(
        RoutePath.generalTermsLocation(returnTo: '/public/abc'),
        '/general-terms?returnTo=%2Fpublic%2Fabc',
      );
    },
  );
}
