/// Auth0 settings. None of these are secrets: they ship inside the app.
///
/// Each can be overridden at build time, e.g.
/// `--dart-define=AUTH0_DOMAIN=other-tenant.eu.auth0.com`. When changing the
/// domain or scheme, change the `manifestPlaceholders` in
/// `android/app/build.gradle.kts` too, and the callback URLs in the Auth0
/// application.
class Auth0Config {
  /// The Auth0 tenant (Applications > your app > Settings > Domain).
  static const domain = String.fromEnvironment(
    'AUTH0_DOMAIN',
    defaultValue: 'dev-viu4nlvs6ldrae3n.us.auth0.com',
  );

  /// The Native application's Client ID.
  static const clientId = String.fromEnvironment(
    'AUTH0_CLIENT_ID',
    defaultValue: 'ARwOZe4FvwxXKSEmwIzPgcogV1PJsOTQ',
  );

  /// The API identifier. Access tokens carry it as `aud`, and the backend's
  /// AUTH0_AUDIENCE must equal it. It's a name, not a URL that gets called.
  static const audience = String.fromEnvironment(
    'AUTH0_AUDIENCE',
    defaultValue: 'https://api.performancetracker.app',
  );

  /// The custom URL scheme Auth0 redirects back to (the app ID; it can't
  /// contain `_`).
  static const scheme = String.fromEnvironment(
    'AUTH0_SCHEME',
    defaultValue: 'com.agentsj.performancetracker',
  );

  /// The only login method: Google, through Auth0.
  static const connection = 'google-oauth2';
}
