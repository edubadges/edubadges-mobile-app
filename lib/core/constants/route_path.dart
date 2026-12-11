import 'package:edubadges/features/badge_details/domain/enums/badge_details_scope.dart';

class RoutePath {
  static const String main = '/';
  static const String login = '/login';
  static const String generalTerms = '/general-terms';
  static const String start = '/';
  static const String collections = '/collections';
  static const String collection = '/collection/:id';
  static const String editCollection = '/collection/:id/edit';
  static const String newCollection = '/new-collection';

  /// Claimed badge (instance id). Carousel on by default; use `?gallery=false` for single-badge layout.
  static const String badgeDetailsClaimed = '/details/:id';

  /// Requested / enrollment (badge class id).
  static const String badgeEnrollment = '/enrollment/:id';

  /// Catalog / shared class (badge class id).
  static const String badgePublic = '/public/:id';

  /// Quality assurance details nested under badge detail routes.
  static const String badgeQualityAssuranceClaimed =
      '/details/:id/quality-assurance';
  static const String badgeQualityAssuranceEnrollment =
      '/enrollment/:id/quality-assurance';
  static const String badgeQualityAssurancePublic =
      '/public/:id/quality-assurance';

  /// Legacy quality assurance path; redirects to the nested canonical routes.
  static const String badgeQualityAssuranceLegacy =
      '/quality-assurance/:scope/:id';
  static const String catalog = '/catalog';

  /// Website page that lists the badges awarded directly to the user. The app
  /// shows those on the badges overview, so the link redirects there.
  static const String directAwards = '/direct-awards';
  static const String account = '/account';
  static const String notificationPermission = '/notification-permission';
  static const String agreementDetails = '/agreement/:id';
  static const String badgeClaim = '/badge-claim/:id';
  static const String badgePrivacy = '/badge-privacy/:id';
  static const String badgeEnrollmentTerms = '/badge-enrollment-terms/:id';
  static const String badgeClaimSuccess = '/badge-claim-success';

  /// List of all main navigation routes
  static const List<String> mainRoutes = [main, collections, catalog, account];

  /// List of routes that don't require authentication
  static const List<String> publicRoutes = [login];

  /// Returns true when [path] can be accessed without logging in.
  static bool isPublicPath(String path) {
    if (publicRoutes.contains(path)) {
      return true;
    }
    if (path.startsWith('/public/')) {
      return true;
    }
    if (path.startsWith('/enrollment/')) {
      return true;
    }
    // Legacy quality assurance URLs redirect to the canonical routes, so their
    // anonymous scopes must stay reachable without logging in.
    if (path.startsWith('/quality-assurance/public/') ||
        path.startsWith('/quality-assurance/enrollment/')) {
      return true;
    }
    return false;
  }

  /// Where a logged-out visitor of [path] is sent, or null when [path] is
  /// public.
  ///
  /// Every protected location goes to [login]. On web the login page then
  /// starts the eduID login right away.
  ///
  /// With [publicBadgesNeedLogin] a public badge class page
  /// ([isPublicBadgePage]) goes to the login as well, with the page as its
  /// `returnTo`, so the visitor gets back to the badge after logging in. The
  /// API only serves badge classes to a logged-in user, so without a login
  /// that page cannot load (SURF-692).
  static String? redirectForAnonymousVisitor(
    String path, {
    bool publicBadgesNeedLogin = false,
  }) {
    if (publicBadgesNeedLogin && isPublicBadgePage(path)) {
      return loginLocation(returnTo: path);
    }
    return isPublicPath(path) ? null : login;
  }

  /// Name of the query parameter that holds where to go after logging in.
  static const String returnToParameter = 'returnTo';

  /// The login route, which opens [returnTo] once the user has logged in.
  static String loginLocation({String? returnTo}) {
    return _withReturnTo(login, returnTo);
  }

  /// The general terms route, which opens [returnTo] once the terms are
  /// accepted.
  static String generalTermsLocation({String? returnTo}) {
    return _withReturnTo(generalTerms, returnTo);
  }

  static String _withReturnTo(String path, String? returnTo) {
    final String? location = safeReturnLocation(returnTo);
    if (location == null) {
      return path;
    }
    return Uri(
      path: path,
      queryParameters: {returnToParameter: location},
    ).toString();
  }

  /// Whether [path] is a public badge class page or its quality assurance
  /// page: `/public/<id>` or `/public/<id>/quality-assurance`.
  ///
  /// The legacy `/public/catalog/<id>` link is not: it redirects to
  /// `/public/<id>`, which is.
  static bool isPublicBadgePage(String path) {
    final List<String> segments = path.split('/');
    // A leading slash gives an empty first segment.
    if (segments.length < 3 || segments[0].isNotEmpty) {
      return false;
    }
    if (segments[1] != 'public') {
      return false;
    }
    final String id = segments[2];
    if (id.isEmpty || id == 'catalog' || id == '.' || id == '..') {
      return false;
    }
    return segments.length == 3 ||
        (segments.length == 4 && segments[3] == 'quality-assurance');
  }

  /// [location] when it is a page the app may open after logging in, else
  /// null.
  ///
  /// The value comes from the address bar, so only a path inside the app that
  /// is a public badge page is accepted: no scheme, host or other page.
  static String? safeReturnLocation(String? location) {
    if (location == null || location.isEmpty || !location.startsWith('/')) {
      return null;
    }
    // Two slashes would make the rest a host.
    if (location.startsWith('//')) {
      return null;
    }
    final Uri? uri = Uri.tryParse(location);
    if (uri == null || uri.hasScheme || uri.hasAuthority) {
      return null;
    }
    if (!isPublicBadgePage(uri.path)) {
      return null;
    }
    return uri.path;
  }

  /// List of routes that should redirect logged-in users to their home page.
  static const List<String> redirectRoutesForLoggedInUsers = [login];

  /// Builds a location for [BadgeDetailsPage] matching website routes.
  ///
  /// For [BadgeDetailsScope.claimed], [gallery] defaults to true (carousel). Pass false for `?gallery=false`.
  static String badgeDetailsLocation({
    required BadgeDetailsScope scope,
    required String id,
    bool gallery = true,
  }) {
    final encoded = Uri.encodeComponent(id);
    switch (scope) {
      case BadgeDetailsScope.claimed:
        if (!gallery) {
          return Uri(
            path: '/details/$encoded',
            queryParameters: {'gallery': 'false'},
          ).toString();
        }
        return '/details/$encoded';
      case BadgeDetailsScope.enrollment:
        return '/enrollment/$encoded';
      case BadgeDetailsScope.public:
        return '/public/$encoded';
    }
  }

  static String badgeQualityAssurancePath({
    required BadgeDetailsScope scope,
    required String id,
  }) {
    final encoded = Uri.encodeComponent(id);
    switch (scope) {
      case BadgeDetailsScope.claimed:
        return '/details/$encoded/quality-assurance';
      case BadgeDetailsScope.enrollment:
        return '/enrollment/$encoded/quality-assurance';
      case BadgeDetailsScope.public:
        return '/public/$encoded/quality-assurance';
    }
  }

  static String collectionPath({
    required String id,
    required String title,
    String? description,
  }) {
    return Uri(
      path: '/collection/${Uri.encodeComponent(id)}',
      queryParameters: {
        'title': title,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    ).toString();
  }

  static String editCollectionPath({required String id}) {
    return '/collection/${Uri.encodeComponent(id)}/edit';
  }

  static String agreementDetailsPath({
    required String agreementId,
    required String titleLong,
    required String textUrlLong,
    String? titleShort,
    String? textUrlShort,
  }) {
    return Uri(
      path: '/agreement/${Uri.encodeComponent(agreementId)}',
      queryParameters: {
        'titleLong': titleLong,
        'textUrlLong': textUrlLong,
        'titleShort': ?titleShort,
        'textUrlShort': ?textUrlShort,
      },
    ).toString();
  }

  static String badgeClaimPath({
    required String id,
    required int remainingCount,
  }) {
    return Uri(
      path: '/badge-claim/${Uri.encodeComponent(id)}',
      queryParameters: {'remainingCount': remainingCount.toString()},
    ).toString();
  }

  static String badgePrivacyPath({required String id}) {
    return Uri(path: '/badge-privacy/${Uri.encodeComponent(id)}').toString();
  }

  static String badgeEnrollmentTermsPath({required String id}) {
    return Uri(
      path: '/badge-enrollment-terms/${Uri.encodeComponent(id)}',
    ).toString();
  }

  static String badgeClaimSuccessPath({required String id}) {
    return Uri(path: badgeClaimSuccess, queryParameters: {'id': id}).toString();
  }
}
