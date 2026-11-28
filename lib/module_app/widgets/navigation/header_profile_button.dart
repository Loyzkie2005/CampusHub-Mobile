import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../home/home_preview_cards.dart';
import '../profile/profile_widgets.dart';

/// A profile shortcut with a real photo or initial, never a drawer action.
class HeaderProfileButton extends StatelessWidget {
  const HeaderProfileButton({
    super.key,
    this.user,
    required this.onPressed,
    this.avatarKey,
  });

  final AuthUser? user;
  final VoidCallback onPressed;
  final Key? avatarKey;

  @override
  Widget build(BuildContext context) {
    final fullName = user?.fullName.trim() ?? '';
    final parts = '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim();
    final name = fullName.isNotEmpty ? fullName : parts;
    final photo = user?.resolvedProfilePhotoUrl ?? '';
    return Tooltip(
      message: 'Open profile',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: name.isEmpty ? 'Open profile' : 'Open profile: $name',
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  key: const ValueKey('header-profile-outline'),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFCB316),
                      width: 2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: CircleAvatar(
                      key: avatarKey,
                      radius: 16,
                      backgroundColor: HomeAppColors.navy,
                      foregroundColor: Colors.white,
                      foregroundImage: photo.isEmpty
                          ? null
                          : NetworkImage(photo),
                      onForegroundImageError: photo.isEmpty ? null : (_, _) {},
                      child: name.isEmpty
                          ? const Icon(Iconsax.user_copy, size: 18)
                          : Text(
                              name.characters.first.toUpperCase(),
                              style: ProfileStyle.identityText(
                                14,
                                weight: 600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
