class AuthUser {
  const AuthUser({required this.id, required this.email, required this.createdAt});

  final String id;
  final String email;
  final int createdAt;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final createdAt = json['createdAt'];
    if (id is! String || email is! String || createdAt is! num) {
      throw const FormatException('Invalid user payload');
    }
    return AuthUser(id: id, email: email, createdAt: createdAt.toInt());
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'createdAt': createdAt,
    };
  }
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.token,
    required this.expiresAt,
  });

  final AuthUser user;
  final String token;
  final int expiresAt;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final token = json['token'];
    final expiresAt = json['expiresAt'];
    if (user is! Map<String, dynamic> || token is! String || expiresAt is! num) {
      throw const FormatException('Invalid session payload');
    }
    return AuthSession(
      user: AuthUser.fromJson(user),
      token: token,
      expiresAt: expiresAt.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'user': user.toJson(),
      'token': token,
      'expiresAt': expiresAt,
    };
  }
}
