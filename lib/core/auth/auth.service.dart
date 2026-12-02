import 'package:auth0_flutter/auth0_flutter.dart'
    show Auth0, CredentialsManagerException;
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/auth/auth0.config.dart';

/// Name and email from the Google account, to prefill profile completion.
typedef ProfileHint = ({String? name, String? email});

/// Google login through Auth0's Universal Login.
///
/// [ApiClient] asks it for [authHeaders] on every request. Whether the login
/// is also registered on the backend, and so which screen to show, is
/// [AccountService]'s job.
///
/// The credentials manager stores the tokens in secure storage and renews the
/// access token with the refresh token when it is about to expire, so
/// [authHeaders] always returns a fresh one. Login uses an ephemeral browser
/// session: nothing stays signed in in the browser, so [signOut] only has to
/// clear the stored tokens, and the next login shows Google's account picker.
class AuthService {
  final _auth0 = Auth0(Auth0Config.domain, Auth0Config.clientId);

  ProfileHint? _profileHint;

  /// Name and email from the last login, if known.
  ProfileHint? get profileHint => _profileHint;

  /// Whether a saved session exists. Doesn't check it with the backend.
  Future<bool> restore() => _auth0.credentialsManager.hasValidCredentials();

  /// Opens the Google login. Throws `WebAuthenticationException` if it fails
  /// or the user closes it (`isUserCancelledException`).
  Future<void> login() async {
    final credentials = await _auth0
        .webAuthentication(scheme: Auth0Config.scheme)
        .login(
          audience: Auth0Config.audience,
          scopes: const {'openid', 'profile', 'email', 'offline_access'},
          parameters: const {'connection': Auth0Config.connection},
          useEphemeralSession: true,
        );
    _profileHint = (name: credentials.user.name, email: credentials.user.email);
  }

  /// `Authorization: Bearer <access token>`. Throws [ApiException] if there
  /// is no usable session (401) or it can't be renewed right now (network).
  Future<Map<String, String>> authHeaders() async {
    try {
      final credentials = await _auth0.credentialsManager.credentials();
      _profileHint ??= (
        name: credentials.user.name,
        email: credentials.user.email,
      );
      return {'Authorization': 'Bearer ${credentials.accessToken}'};
    } on CredentialsManagerException catch (e) {
      if (e.isRetryable) {
        // Renewal failed for a temporary reason (usually no network): keep
        // the session and let the caller retry.
        throw ApiException(
          code: ApiException.networkError,
          message: "Can't reach the sign-in server. Check your connection",
        );
      }
      // No tokens, or the refresh token expired or was revoked.
      throw ApiException(
        status: 401,
        code: 'UNAUTHORIZED',
        message: 'Your session expired. Sign in again',
      );
    }
  }

  /// Forgets the session on this device.
  Future<void> signOut() async {
    _profileHint = null;
    await _auth0.credentialsManager.clearCredentials();
  }
}
