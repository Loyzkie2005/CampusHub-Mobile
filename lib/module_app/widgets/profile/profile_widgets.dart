import 'package:campushub/module_app/theme/app_typography.dart';
import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/profile_photo_service.dart';
import '../home/home_preview_cards.dart';

abstract final class ProfileStyle {
  static const navy = HomeAppColors.navy;
  static const gold = HomeAppColors.gold;
  static const background = Colors.white;
  static const border = HomeAppColors.border;
  static const secondary = HomeAppColors.secondaryText;
  static TextStyle text(double size, {int weight = 400, Color color = navy}) =>
      TextStyle(
        fontFamily: AppTypography.family,
        fontSize: size,
        color: color,
        height: 1.45,
        fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      );
  static TextStyle identityText(
    double size, {
    int weight = 400,
    Color color = navy,
  }) => TextStyle(
    fontFamily: 'Montserrat',
    fontSize: size,
    color: color,
    height: 1.45,
    fontWeight: FontWeight.values[(weight ~/ 100) - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
  );
}

class ProfileTheme extends StatelessWidget {
  const ProfileTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Theme(
    data: AppTypography.theme(
      ThemeData.light(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: ProfileStyle.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ProfileStyle.navy,
          brightness: Brightness.light,
          surface: Colors.white,
          primary: ProfileStyle.navy,
          secondary: ProfileStyle.gold,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: AppTypography.family,
          bodyColor: ProfileStyle.navy,
          displayColor: ProfileStyle.navy,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,
          foregroundColor: ProfileStyle.navy,
          iconTheme: const IconThemeData(color: ProfileStyle.navy),
          titleTextStyle: ProfileStyle.text(18, weight: 700),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: ProfileStyle.navy,
            minimumSize: const Size(48, 48),
            side: const BorderSide(color: ProfileStyle.navy),
            textStyle: ProfileStyle.text(13, weight: 600),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    ),
    child: child,
  );
}

Future<bool?> showLogoutConfirmation(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (dialogContext) => ProfileTheme(
    child: AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Log Out', style: ProfileStyle.text(20, weight: 700)),
      content: Text(
        'Are you sure you want to log out?',
        style: ProfileStyle.text(14, weight: 400, color: ProfileStyle.secondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          style: TextButton.styleFrom(foregroundColor: ProfileStyle.navy),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: ProfileStyle.navy,
            foregroundColor: Colors.white,
          ),
          child: const Text('Log Out'),
        ),
      ],
    ),
  ),
);

class ProfileSection extends StatelessWidget {
  const ProfileSection({
    super.key,
    required this.title,
    required this.children,
  });
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: ProfileStyle.text(
                12,
                weight: 700,
              ).copyWith(letterSpacing: .7),
            ),
          ),
        ),
        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: ProfileStyle.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: 52,
                    color: ProfileStyle.border,
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class ProfileNavRow extends StatelessWidget {
  const ProfileNavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.count = 0,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 60,
    minVerticalPadding: 12,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    leading: ExcludeSemantics(
      child: Icon(icon, size: 22, color: ProfileStyle.navy),
    ),
    title: Text(title, style: ProfileStyle.text(14, weight: 600)),
    subtitle: subtitle == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              subtitle!,
              style: ProfileStyle.text(12, color: ProfileStyle.secondary),
            ),
          ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (count > 0) ...[
          Semantics(
            label: '$count unread',
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: ProfileStyle.gold,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: ProfileStyle.text(11, weight: 700),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        const ExcludeSemantics(
          child: Icon(
            Icons.chevron_right_rounded,
            color: ProfileStyle.navy,
            size: 20,
          ),
        ),
      ],
    ),
    onTap: onTap,
  );
}

String profileAccountType(AuthUser user) => switch (user.userType) {
  'student' => 'Student',
  'faculty' => 'Faculty / Employee',
  'guest' => 'Guest / External',
  'admin' => 'Administrator',
  _ => 'User',
};

class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({
    super.key,
    required this.user,
    required this.onChangePhoto,
    required this.onChangeCover,
    this.changingPhoto,
  });
  final AuthUser user;
  final VoidCallback onChangePhoto;
  final VoidCallback onChangeCover;
  final ProfilePhotoKind? changingPhoto;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: ProfilePhotoKind.cover.aspectRatio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: ProfileStyle.navy),
                      Positioned(
                        top: 16,
                        left: 16,
                        right: 64,
                        child: Text.rich(
                          const TextSpan(
                            text: 'Campus',
                            children: [
                              TextSpan(
                                text: 'Hub',
                                style: TextStyle(color: ProfileStyle.gold),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ProfileStyle.identityText(
                            17,
                            weight: 700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (user.coverPhotoUrl.isNotEmpty)
                        Image.network(
                          user.resolvedCoverPhotoUrl,
                          semanticLabel: 'Cover photo',
                          fit: BoxFit.cover,
                          cacheWidth: ProfilePhotoKind.cover.width,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _PhotoEditButton(
                          key: const ValueKey('profile-change-cover'),
                          kind: ProfilePhotoKind.cover,
                          changing: changingPhoto,
                          onPressed: onChangeCover,
                          icon: Icons.photo_camera_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 112,
              height: 96,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Semantics(
                    label: user.profilePhotoUrl.isEmpty
                        ? 'Default profile photo'
                        : 'Profile photo',
                    image: true,
                    child: Container(
                      width: 96,
                      height: 96,
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: ClipOval(
                        child: user.profilePhotoUrl.isEmpty
                            ? const _DefaultProfilePhoto()
                            : Image.network(
                                user.resolvedProfilePhotoUrl,
                                fit: BoxFit.cover,
                                cacheWidth: 256,
                                errorBuilder: (_, _, _) =>
                                    const _DefaultProfilePhoto(),
                              ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: _PhotoEditButton(
                      key: const ValueKey('profile-change-photo'),
                      kind: ProfilePhotoKind.avatar,
                      changing: changingPhoto,
                      onPressed: onChangePhoto,
                      icon: Icons.edit_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          user.fullName.trim().isEmpty ? user.studentId : user.fullName,
          textAlign: TextAlign.center,
          style: ProfileStyle.identityText(21, weight: 700),
        ),
        const SizedBox(height: 4),
        Text(
          profileAccountType(user),
          key: const ValueKey('profile-account-type'),
          textAlign: TextAlign.center,
          style: ProfileStyle.text(
            13,
            weight: 500,
            color: ProfileStyle.secondary,
          ),
        ),
        if (user.program.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            user.program,
            key: const ValueKey('profile-program'),
            textAlign: TextAlign.center,
            style: ProfileStyle.identityText(
              13,
              weight: 600,
              color: ProfileStyle.secondary,
            ),
          ),
        ],
        if (user.userType == 'student' && user.yearSection.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Year / Section: ${user.yearSection}',
            key: const ValueKey('profile-year-section'),
            textAlign: TextAlign.center,
            style: ProfileStyle.identityText(12, color: ProfileStyle.secondary),
          ),
        ],
        if (user.email.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            user.email,
            textAlign: TextAlign.center,
            style: ProfileStyle.text(12, color: ProfileStyle.secondary),
          ),
        ],
      ],
    );
  }
}

class _PhotoEditButton extends StatelessWidget {
  const _PhotoEditButton({
    super.key,
    required this.kind,
    required this.changing,
    required this.onPressed,
    required this.icon,
  });

  final ProfilePhotoKind kind;
  final ProfilePhotoKind? changing;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final busy = kind == changing;
    return IconButton(
      tooltip: busy ? 'Updating ${kind.label}' : 'Change ${kind.label}',
      onPressed: changing == null ? onPressed : null,
      style: IconButton.styleFrom(
        backgroundColor: ProfileStyle.gold,
        disabledBackgroundColor: ProfileStyle.gold,
        foregroundColor: ProfileStyle.navy,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: Colors.white, width: 3),
      ),
      icon: busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ProfileStyle.navy,
              ),
            )
          : Icon(icon, size: 20),
    );
  }
}

class _DefaultProfilePhoto extends StatelessWidget {
  const _DefaultProfilePhoto();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: ProfileStyle.background,
    child: Icon(
      Icons.person_outline_rounded,
      size: 44,
      color: ProfileStyle.navy,
    ),
  );
}

class ProfileDetailScaffold extends StatelessWidget {
  const ProfileDetailScaffold({
    super.key,
    required this.title,
    required this.child,
    this.embedded = false,
  });
  final String title;
  final Widget child;
  final bool embedded;
  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: child,
        ),
      ),
    );
    return ProfileTheme(
      child: embedded
          ? body
          : Scaffold(
              appBar: AppBar(title: Text(title)),
              body: body,
            ),
    );
  }
}
