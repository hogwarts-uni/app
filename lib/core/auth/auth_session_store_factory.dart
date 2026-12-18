import 'auth_session_store.dart';
import 'auth_session_store_io.dart'
    if (dart.library.js_interop) 'auth_session_store_web.dart'
    as platform;

/// Picks Keychain/Keystore storage on native platforms and browser storage on
/// web/widget-preview.
AuthSessionStore createPlatformAuthSessionStore() =>
    platform.createPlatformAuthSessionStore();
