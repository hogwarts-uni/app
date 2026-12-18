import 'auth_models.dart';

/// Persistence adapter for the current auth session.
abstract interface class AuthSessionStore {
  Future<AuthSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

/// Deterministic in-memory adapter for tests and seeded widget previews.
class InMemoryAuthSessionStore implements AuthSessionStore {
  InMemoryAuthSessionStore({AuthSession? initialSession})
      : _session = initialSession;

  AuthSession? _session;

  @override
  Future<AuthSession?> read() async => _session;

  @override
  Future<void> write(AuthSession session) async {
    _session = session;
  }

  @override
  Future<void> clear() async {
    _session = null;
  }
}
