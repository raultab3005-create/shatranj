import 'package:flutter/material.dart';

/// Preset avatars — an emoji on a colored circle. No image assets to manage,
/// renders identically across platforms.
class Avatar {
  final int id;
  final String emoji;
  final Color color;
  const Avatar(this.id, this.emoji, this.color);
}

class Avatars {
  static const List<Avatar> list = [
    Avatar(0, '♟', Color(0xFF81B64C)), // pawn
    Avatar(1, '\u{1F451}', Color(0xFFE7B53B)), // crown
    Avatar(2, '\u{1F40E}', Color(0xFF6FA8DC)), // knight/horse
    Avatar(3, '\u{1F981}', Color(0xFFCC8A55)), // lion
    Avatar(4, '\u{1F42F}', Color(0xFFE07A5F)), // tiger
    Avatar(5, '\u{1F98A}', Color(0xFFE8853A)), // fox
    Avatar(6, '\u{1F680}', Color(0xFF7C6FDC)), // rocket
    Avatar(7, '⭐', Color(0xFFE7B53B)), // star
    Avatar(8, '\u{1F409}', Color(0xFF4CAF7D)), // dragon
    Avatar(9, '\u{1F985}', Color(0xFF8A8F98)), // eagle
    Avatar(10, '\u{1F525}', Color(0xFFE0533D)), // fire
    Avatar(11, '\u{1F9E0}', Color(0xFFD46A9F)), // brain
  ];

  static Avatar byId(int id) =>
      list.firstWhere((a) => a.id == id, orElse: () => list.first);
}

/// Renders an avatar by id. Used in the profile, home, and player bars.
class AvatarView extends StatelessWidget {
  final int avatarId;
  final double radius;
  const AvatarView({super.key, required this.avatarId, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final a = Avatars.byId(avatarId);
    return CircleAvatar(
      radius: radius,
      backgroundColor: a.color,
      child: Text(a.emoji, style: TextStyle(fontSize: radius * 1.0)),
    );
  }
}
