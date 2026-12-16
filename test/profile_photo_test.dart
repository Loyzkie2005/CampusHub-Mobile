import 'dart:async';
import 'dart:convert';

import 'package:campushub/module_app/config/api_config.dart';
import 'package:campushub/module_app/screens/profile_page.dart';
import 'package:campushub/module_app/services/auth_service.dart';
import 'package:campushub/module_app/services/profile_photo_service.dart';
import 'package:campushub/module_app/session/session_service.dart';
import 'package:campushub/module_app/widgets/profile/profile_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_page_test.dart' show user;

class TestPhotoPicker extends ImagePickerPlatform {
  XFile? file;
  PlatformException? error;
  int picks = 0;
  double? lastMaxWidth;
  LostDataResponse? recovered;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    picks++;
    expect(source, ImageSource.gallery);
    lastMaxWidth = options.maxWidth;
    expect(options.requestFullMetadata, isFalse);
    if (error != null) throw error!;
    return file;
  }

  @override
  Future<LostDataResponse> getLostData() async =>
      recovered ?? LostDataResponse.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ImagePickerPlatform previous;
  late TestPhotoPicker picker;
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAkAAAAGCAIAAACepSOSAAAAGklEQVR4nGP8s1mUAQnIpdrA2UzIEmiA3nIAmzECjxCEg6wAAAAASUVORK5CYII=',
  );
  const photoUrl = '/media/profile-photos/1/test.jpg';
  const coverUrl = '/media/profile-covers/1/test.jpg';

  setUp(() {
    previous = ImagePickerPlatform.instance;
    picker = TestPhotoPicker();
    ImagePickerPlatform.instance = picker;
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode(user),
      'campushub_chat_token': 'test-token',
    });
    ApiConfig.recordWorkingBaseUrl('http://localhost:8000');
  });
  tearDown(() => ImagePickerPlatform.instance = previous);

  http.Response getResponse(http.Request request) => http.Response(
    jsonEncode(
      request.url.path.endsWith('/profile/photo/')
          ? {'user': user}
          : {'status': 'none', 'is_approved_seller': false},
    ),
    200,
  );

  Future<void> open(
    WidgetTester tester, {
    ValueChanged<AuthUser>? onUserChanged,
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(onUserChanged: onUserChanged)),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  final preview = find.byKey(const ValueKey('profile-photo-crop-preview'));

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var attempt = 0; attempt < 50 && !ready(); attempt++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
    }
    expect(ready(), isTrue);
  }

  Future<void> change(
    WidgetTester tester, {
    bool crop = false,
    bool cover = false,
  }) async {
    await tester.tap(
      find.byTooltip(cover ? 'Change cover photo' : 'Change profile picture'),
    );
    if (crop) {
      await waitFor(tester, () => preview.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
    } else {
      await tester.pumpAndSettle();
    }
  }

  Future<void> apply(WidgetTester tester, {bool settle = true}) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await waitFor(tester, () => preview.evaluate().isEmpty);
    if (settle) await tester.pumpAndSettle();
  }

  Size uploadedSize(http.Request request) {
    final start = latin1
        .decode(request.bodyBytes)
        .indexOf(latin1.decode(png.take(8).toList()));
    expect(start, isNonNegative);
    final header = ByteData.sublistView(request.bodyBytes, start);
    return Size(
      header.getUint32(16).toDouble(),
      header.getUint32(20).toDouble(),
    );
  }

  testWidgets('cancel leaves account and photo unchanged without a POST', (
    tester,
  ) async {
    var posts = 0;
    await http.runWithClient(
      () async {
        await open(tester);
        expect(find.text('Edit Profile'), findsNothing);
        expect(
          tester.getSize(find.byKey(const ValueKey('profile-change-photo'))),
          const Size(48, 48),
        );
        await change(tester);
        expect(picker.picks, 1);
        expect(posts, 0);
        expect((await SessionService.loadUser())!.profilePhotoUrl, isEmpty);
        expect(await SessionService.loadChatToken(), 'test-token');
        expect(find.byTooltip('Change profile picture'), findsOneWidget);
      },
      () => MockClient((request) async {
        if (request.method == 'POST') posts++;
        return getResponse(request);
      }),
    );
  });

  testWidgets(
    'selected photo sends one owner-authenticated multipart upload and persists returned URL',
    (tester) async {
      picker.file = XFile.fromData(png, name: 'test.png');
      var posts = 0;
      AuthUser? headerUser;
      await http.runWithClient(
        () async {
          await open(tester, onUserChanged: (updated) => headerUser = updated);
          await change(tester, crop: true);
          expect(posts, 0);
          await apply(tester);
          expect(posts, 1);
          expect(headerUser?.profilePhotoUrl, photoUrl);
          expect(find.text('Profile picture updated.'), findsOneWidget);
          final saved = (await SessionService.loadUser())!;
          expect(saved.profilePhotoUrl, photoUrl);
          expect(
            saved.resolvedProfilePhotoUrl,
            '${ApiConfig.effectiveBaseUrl}$photoUrl',
          );
          expect(await SessionService.loadChatToken(), 'test-token');
          expect(
            tester
                .widget<ProfileIdentityHeader>(
                  find.byType(ProfileIdentityHeader),
                )
                .user
                .profilePhotoUrl,
            photoUrl,
          );
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method != 'POST') return getResponse(request);
          posts++;
          expect(request.url.path, '/api/mobile/profile/photo/');
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data;'),
          );
          expect(latin1.decode(request.bodyBytes), contains('name="photo"'));
          expect(uploadedSize(request), const Size(512, 512));
          return http.Response(
            jsonEncode({
              'user': {...user, 'profile_photo_url': photoUrl},
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets('cover crop uses its own endpoint and preserves the avatar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'campushub_logged_user': jsonEncode({
        ...user,
        'profile_photo_url': photoUrl,
      }),
      'campushub_chat_token': 'test-token',
    });
    picker.file = XFile.fromData(png, name: 'cover.png');
    var posts = 0;
    await http.runWithClient(
      () async {
        await open(tester);
        await change(tester, crop: true, cover: true);
        expect(picker.lastMaxWidth, 1600);
        expect(find.text('Adjust cover photo'), findsOneWidget);
        final frame = tester.getSize(preview);
        expect(frame.width / frame.height, closeTo(3, .001));
        await tester.tap(find.widgetWithText(OutlinedButton, 'Rotate'));
        await tester.tap(find.widgetWithText(TextButton, 'Reset'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(posts, 0);

        await change(tester, crop: true, cover: true);
        final slider = find.byType(Slider);
        await tester.drag(slider, const Offset(100, 0));
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, greaterThan(1));
        await tester.drag(preview, const Offset(35, 0));
        await tester.pumpAndSettle();
        await apply(tester);
        expect(posts, 1);
        final saved = (await SessionService.loadUser())!;
        expect(saved.coverPhotoUrl, coverUrl);
        expect(saved.profilePhotoUrl, photoUrl);
        expect(find.text('Cover photo updated.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        final withAvatar = {...user, 'profile_photo_url': photoUrl};
        if (request.method != 'POST') {
          return request.url.path.endsWith('/profile/photo/')
              ? http.Response(jsonEncode({'user': withAvatar}), 200)
              : getResponse(request);
        }
        posts++;
        expect(request.url.path, '/api/mobile/profile/cover-photo/');
        expect(request.headers['Authorization'], 'Bearer test-token');
        expect(uploadedSize(request), const Size(1200, 400));
        return http.Response(
          jsonEncode({
            'user': {...withAvatar, 'cover_photo_url': coverUrl},
          }),
          200,
        );
      }),
    );
  });

  testWidgets(
    'server rejection and picker permission failure leave saved identity intact and allow retry',
    (tester) async {
      picker.file = XFile.fromData(png, name: 'test.png');
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester);
          await change(tester, crop: true);
          await apply(tester);
          expect(posts, 1);
          expect(
            find.text('Choose a JPEG, PNG, or WebP picture.'),
            findsOneWidget,
          );
          expect((await SessionService.loadUser())!.profilePhotoUrl, isEmpty);
          picker.error = PlatformException(code: 'photo_access_denied');
          await change(tester);
          expect(posts, 1);
          expect(find.byTooltip('Change profile picture'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          if (request.method != 'POST') return getResponse(request);
          posts++;
          return http.Response(
            jsonEncode({'error': 'Choose a JPEG, PNG, or WebP picture.'}),
            400,
          );
        }),
      );
    },
  );

  testWidgets('oversize photo is rejected before any upload', (tester) async {
    picker.file = XFile.fromData(Uint8List(ProfilePhotoService.maxBytes + 1));
    var posts = 0;
    await http.runWithClient(
      () async {
        await open(tester);
        await change(tester);
        expect(posts, 0);
        expect(
          find.text('Choose a picture smaller than 5 MB.'),
          findsOneWidget,
        );
      },
      () => MockClient((request) async {
        if (request.method == 'POST') posts++;
        return getResponse(request);
      }),
    );
  });

  testWidgets(
    'in-flight upload disables repeated taps and persists returned photo',
    (tester) async {
      picker.file = XFile.fromData(png, name: 'test.png');
      final response = Completer<http.Response>();
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester);
          await change(tester, crop: true);
          await apply(tester, settle: false);
          await waitFor(tester, () => posts == 1);
          expect(find.byTooltip('Updating profile picture'), findsOneWidget);
          expect(
            tester
                .widget<IconButton>(
                  find.widgetWithIcon(IconButton, Icons.photo_camera_outlined),
                )
                .onPressed,
            isNull,
          );
          response.complete(
            http.Response(
              jsonEncode({
                'user': {...user, 'profile_photo_url': photoUrl},
              }),
              200,
            ),
          );
          await tester.pumpAndSettle();
          expect(posts, 1);
          expect((await SessionService.loadUser())!.profilePhotoUrl, photoUrl);
        },
        () => MockClient((request) async {
          if (request.method != 'POST') return getResponse(request);
          posts++;
          return response.future;
        }),
      );
    },
  );

  testWidgets(
    'Android restores a pending picker result only for the original account',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('campushub_pending_profile_photo_owner', 1);
      picker.recovered = LostDataResponse(
        files: [XFile.fromData(png, name: 'restored.png')],
        type: RetrieveType.image,
      );
      var posts = 0;
      await http.runWithClient(
        () async {
          await open(tester, settle: false);
          await waitFor(tester, () => preview.evaluate().isNotEmpty);
          await tester.pumpAndSettle();
          expect(posts, 0);
          await apply(tester);
          expect(posts, 1);
          expect((await SessionService.loadUser())!.profilePhotoUrl, photoUrl);
          expect(prefs.getInt('campushub_pending_profile_photo_owner'), isNull);
        },
        () => MockClient((request) async {
          if (request.method != 'POST') return getResponse(request);
          posts++;
          return http.Response(
            jsonEncode({
              'user': {...user, 'profile_photo_url': photoUrl},
            }),
            200,
          );
        }),
      );
    },
  );

  testWidgets('Android discards a pending photo from a different account', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('campushub_pending_profile_photo_owner', 99);
    picker.recovered = LostDataResponse(
      files: [XFile.fromData(png, name: 'other-account.png')],
      type: RetrieveType.image,
    );
    var posts = 0;
    await http.runWithClient(
      () async {
        await open(tester);
        expect(posts, 0);
        expect(prefs.getInt('campushub_pending_profile_photo_owner'), isNull);
      },
      () => MockClient((request) async {
        if (request.method == 'POST') posts++;
        return getResponse(request);
      }),
    );
  });

  test('legacy sessions have no invented photo', () {
    expect(AuthUser.fromJson(user).profilePhotoUrl, isEmpty);
    expect(AuthUser.fromJson(user).coverPhotoUrl, isEmpty);
  });
}
