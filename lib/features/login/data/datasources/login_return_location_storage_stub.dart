/// The mobile app logs in without leaving the app, so there is nothing to
/// carry across a page load.
class LoginReturnLocationStorage {
  String? take() => null;

  void write(String? location) {}
}
