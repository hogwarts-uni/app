String _requireString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Missing or invalid string: $key');
  }
  return value;
}

int _requireInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw FormatException('Missing or invalid int: $key');
  }
  return value.toInt();
}

Map<String, dynamic> _requireObject(Object? value, String label) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Missing or invalid object: $label');
  }
  return value;
}

class TeamAvatar {
  const TeamAvatar({required this.initial, required this.bgColor});

  final String initial;
  final String bgColor;

  factory TeamAvatar.fromJson(Map<String, dynamic> json) {
    return TeamAvatar(
      initial: _requireString(json, 'initial'),
      bgColor: _requireString(json, 'bgColor'),
    );
  }
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.displayName,
    required this.avatar,
  });

  final String id;
  final String? displayName;
  final TeamAvatar avatar;

  factory TeamMember.fromJson(Map<String, dynamic> json) {
    final displayName = json['displayName'];
    return TeamMember(
      id: _requireString(json, 'id'),
      displayName: displayName is String ? displayName : null,
      avatar: TeamAvatar.fromJson(_requireObject(json['avatar'], 'avatar')),
    );
  }
}

class Team {
  const Team({
    required this.id,
    required this.name,
    required this.founderId,
    required this.isFounder,
    required this.inviteCode,
    required this.createdAt,
    required this.members,
  });

  final String id;
  final String name;
  final String founderId;
  final bool isFounder;
  final String inviteCode;
  final int createdAt;
  final List<TeamMember> members;

  factory Team.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'];
    if (rawMembers is! List) {
      throw const FormatException('Missing or invalid list: members');
    }
    final members = rawMembers
        .map((item) => TeamMember.fromJson(_requireObject(item, 'members[]')))
        .toList();
    return Team(
      id: _requireString(json, 'id'),
      name: _requireString(json, 'name'),
      founderId: _requireString(json, 'founderId'),
      isFounder: json['isFounder'] == true,
      inviteCode: _requireString(json, 'inviteCode'),
      createdAt: _requireInt(json, 'createdAt'),
      members: members,
    );
  }
}
