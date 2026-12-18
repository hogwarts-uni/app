import 'package:asfaloth/core/designsystem/user_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('avatarFor matches @ebichu-cc/auth', () {
    const fixtures = <String, ({int color, String initial})>{
      'demo@ebichu.cc': (color: 0xFFC4B5FD, initial: 'D'),
      '.foo@example.com': (color: 0xFFFCD34D, initial: 'F'),
      '+tag@example.com': (color: 0xFFBEF264, initial: 'T'),
      'LinYi@Example.COM': (color: 0xFFBEF264, initial: 'L'),
      '123@example.com': (color: 0xFF86EFAC, initial: '1'),
      '用户@example.com': (color: 0xFFF0ABFC, initial: '用'),
      '  linyi@asfaloth.app  ': (color: 0xFFF0ABFC, initial: 'L'),
    };

    fixtures.forEach((email, expected) {
      test(email, () {
        final avatar = avatarFor(email);
        expect(avatar.bgColor, Color(expected.color));
        expect(avatar.initial, expected.initial);
      });
    });

    test('falls back to ? when no letter or digit exists', () {
      expect(avatarInitial('...'), '?');
      expect(avatarInitial(''), '?');
    });

    test('skips emoji and punctuation before the first letter', () {
      expect(avatarInitial('😀.foo'), 'F');
    });
  });
}
