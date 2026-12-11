import 'package:edubadges/features/login/data/datasources/auto_login_suppression_storage.dart';
import 'package:edubadges/features/login/data/datasources/login_return_location_storage.dart';
import 'package:edubadges/features/login/domain/web_auto_login.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether a logged-out visitor is sent straight to eduID.
///
/// Web only: the mobile app keeps its landing page.
final autoLoginSupportedProvider = Provider<bool>((ref) => kIsWeb);

/// Whether a logged-out visitor of a public badge page is sent to the login
/// first, and back to the badge afterwards (SURF-692).
///
/// Web only: the mobile app opens shared badge links without asking to log in
/// (SURF-675).
final publicBadgesNeedLoginProvider = Provider<bool>((ref) => kIsWeb);

/// Remembers where to go after logging in while the browser is at eduID.
final loginReturnLocationStorageProvider = Provider<LoginReturnLocationStorage>(
  (ref) {
    return LoginReturnLocationStorage();
  },
);

final autoLoginSuppressionStorageProvider =
    Provider<AutoLoginSuppressionStorage>((ref) {
      return AutoLoginSuppressionStorage();
    });

final autoLoginSuppressionProvider =
    NotifierProvider<AutoLoginSuppressionNotifier, AutoLoginSuppression?>(
      AutoLoginSuppressionNotifier.new,
    );

class AutoLoginSuppressionNotifier extends Notifier<AutoLoginSuppression?> {
  @override
  AutoLoginSuppression? build() {
    return ref.watch(autoLoginSuppressionStorageProvider).read();
  }

  void suppress(AutoLoginSuppression reason) {
    ref.read(autoLoginSuppressionStorageProvider).write(reason);
    state = reason;
  }

  void clear() {
    ref.read(autoLoginSuppressionStorageProvider).clear();
    state = null;
  }

  /// Records how the browser's return from eduID ended.
  ///
  /// A cancelled or failed login lands on the landing page instead of starting
  /// a new attempt straight away, which would loop.
  void recordLoginRedirect({required bool succeeded}) {
    if (succeeded) {
      clear();
    } else {
      suppress(AutoLoginSuppression.loginFailed);
    }
  }
}
