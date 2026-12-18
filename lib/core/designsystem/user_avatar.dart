import 'package:material_ui/material_ui.dart';

/// Deterministic avatar palette matching `@ebichu-cc/auth` `AVATAR_PALETTE`.
const List<int> avatarPalette = <int>[
  0xFFFCA5A5,
  0xFFFDBA74,
  0xFFFCD34D,
  0xFFBEF264,
  0xFF86EFAC,
  0xFF6EE7B7,
  0xFF67E8F9,
  0xFF93C5FD,
  0xFFC4B5FD,
  0xFFF0ABFC,
];

class DefaultAvatar {
  const DefaultAvatar({required this.bgColor, required this.initial});

  final Color bgColor;
  final String initial;
}

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

String _normalizeEmail(String email) => email.trim().toLowerCase();

/// 32-bit FNV-1a hash, matching JavaScript `Math.imul` behavior.
int _fnv1a32(String value) {
  var result = 0x811C9DC5;
  for (final unit in value.codeUnits) {
    result ^= unit;
    result = (result * 0x01000193) & 0xFFFFFFFF;
  }
  return result;
}

/// Background color for an e-mail address, stable for the same address.
///
/// Mirrors `avatarBgColor` from `@ebichu-cc/auth`.
Color avatarBgColor(String email) {
  final index = _fnv1a32(_normalizeEmail(email)) % avatarPalette.length;
  return Color(avatarPalette[index]);
}

/// First letter or digit of the address, uppercased, skipping punctuation.
///
/// Mirrors `avatarInitial` from `@ebichu-cc/auth`.
String avatarInitial(String email) {
  final match = _letterOrDigit.firstMatch(email.trim());
  if (match == null) {
    return '?';
  }
  return match.group(0)!.toUpperCase();
}

/// Deterministic default avatar for an e-mail address.
///
/// Mirrors `avatarFor` from `@ebichu-cc/auth`.
DefaultAvatar avatarFor(String email) {
  return DefaultAvatar(
    bgColor: avatarBgColor(email),
    initial: avatarInitial(email),
  );
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.email,
    this.size = 34,
    this.semanticLabel = '用户头像',
  });

  final String email;
  final double size;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final avatar = avatarFor(email);
    return Semantics(
      label: '$semanticLabel ${avatar.initial}',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: avatar.bgColor,
          shape: BoxShape.circle,
        ),
        child: Text(
          avatar.initial,
          style: TextStyle(
            color: const Color(0xFF000000),
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
