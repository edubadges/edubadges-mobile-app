import 'package:edubadges/core/utils/logger.dart';
import 'package:web/web.dart' as web;

/// Keeps where to go after logging in in `sessionStorage` while the browser is
/// at eduID.
///
/// SURFconext only returns to the registered redirect URI, the app origin, so
/// the page the user asked for cannot travel along in the URL. The value lives
/// in this tab only and is read once, when the browser comes back.
class LoginReturnLocationStorage {
  static const String _key = 'edubadges.loginReturnLocation';

  /// Returns the stored location and removes it.
  String? take() {
    try {
      final String? value = web.window.sessionStorage.getItem(_key);
      web.window.sessionStorage.removeItem(_key);
      return value;
    } catch (e) {
      logger.w('Auth(web): could not read the login return location', error: e);
      return null;
    }
  }

  /// Stores [location], or clears what was stored when it is null.
  void write(String? location) {
    try {
      if (location == null) {
        web.window.sessionStorage.removeItem(_key);
      } else {
        web.window.sessionStorage.setItem(_key, location);
      }
    } catch (e) {
      logger.w(
        'Auth(web): could not store the login return location',
        error: e,
      );
    }
  }
}
